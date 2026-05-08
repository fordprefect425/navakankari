// cron-expire-stale/index.ts — Expire timed-out matches
//
// Runs every 15 minutes via Supabase pg_cron or external cron.
// Finds matches where now() - last_move_at > time_control_ms,
// marks them abandoned, awards win to the waiting player,
// updates ratings, and sends a push notification.

import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { updateGlicko2, RatingRecord } from "../shared/glicko2.ts";
import { sendGameOverNotification } from "../shared/push.ts";

Deno.serve(async (_req: Request) => {
  const service = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  // Find expired active matches.
  const { data: expired, error } = await service.rpc("find_expired_matches");
  // SQL function (add to a migration):
  // create or replace function find_expired_matches() returns setof matches as $$
  //   select * from matches
  //   where status = 'active'
  //     and (now() - last_move_at) > make_interval(secs => time_control_ms / 1000.0);
  // $$ language sql;

  if (error) {
    console.error("find_expired_matches error:", error);
    return new Response("error", { status: 500 });
  }

  let processed = 0;
  for (const match of (expired ?? [])) {
    try {
      await _expireMatch(service, match);
      processed++;
    } catch (e) {
      console.error("Error expiring match", match.id, e);
    }
  }

  return new Response(JSON.stringify({ expired: processed }), {
    headers: { "Content-Type": "application/json" },
  });
});

async function _expireMatch(service: any, match: any) {
  const { data: players } = await service
    .from("match_players")
    .select("*")
    .eq("match_id", match.id)
    .order("seat_index");

  if (!players || players.length < 2) return;

  // Current to_move (WHITE=1 means seat 0) = the timed-out player.
  const timedOutSeat = match.state.to_move === 1 ? 0 : 1;
  const winningSeat = 1 - timedOutSeat;
  const winner = players[winningSeat];
  const loser = players[timedOutSeat];

  // Update match.
  await service.from("matches").update({
    status: "abandoned",
    winner_id: winner.player_id,
    completed_at: new Date().toISOString(),
  }).eq("id", match.id);

  // Update match_players.
  await service.from("match_players").update({ result: "won"  }).eq("match_id", match.id).eq("player_id", winner.player_id);
  await service.from("match_players").update({ result: "lost" }).eq("match_id", match.id).eq("player_id", loser.player_id);

  // Update ratings.
  if (match.is_ranked) {
    const { data: ratings } = await service.from("ratings").select("*").eq("game_type", match.game_type).in("player_id", [winner.player_id, loser.player_id]);
    const rW = ratings?.find((r: any) => r.player_id === winner.player_id) as RatingRecord;
    const rL = ratings?.find((r: any) => r.player_id === loser.player_id) as RatingRecord;
    if (rW && rL) {
      const [newW, newL] = updateGlicko2(rW, rL, 1, 0);
      await Promise.all([
        service.from("ratings").upsert(newW),
        service.from("ratings").upsert(newL),
      ]);
    }
  }

  // Notify winner.
  await sendGameOverNotification(service, winner.player_id, match.id, true).catch(console.error);
  await sendGameOverNotification(service, loser.player_id,  match.id, false).catch(console.error);
}
