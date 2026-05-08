// find-match/index.ts — Greedy matchmaker Edge Function
//
// When a player joins the queue:
//   1. Check for any waiting player with overlapping rating band.
//   2. If found: pair them, create a match, remove both from queue, notify.
//   3. If not: add caller to queue (or update existing entry).
//
// Clients poll this endpoint every 5 seconds while waiting.
// A separate cron widens rating bands for long-waiting players.

import { authenticate, errorResponse, jsonResponse, AuthError } from "../shared/auth.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";
import { sendTurnNotification } from "../shared/push.ts";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: corsHeaders() });

  let ctx;
  try {
    ctx = await authenticate(req);
  } catch (e) {
    if (e instanceof AuthError) return errorResponse(e.message, e.statusCode);
    return errorResponse("Auth failed", 401);
  }

  const body = await req.json().catch(() => ({}));
  const gameType = body.game_type ?? "navakankari";
  const timeControl = body.time_control_ms ?? 86_400_000; // 24h default

  const service = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  // ── Get caller's current rating ────────────────────────────────────────
  const { data: myRating } = await service
    .from("ratings")
    .select("rating")
    .eq("player_id", ctx.userId)
    .eq("game_type", gameType)
    .maybeSingle();
  const callerRating = myRating?.rating ?? 1500;

  // ── Look for a match in the queue ──────────────────────────────────────
  const { data: candidates } = await service
    .from("match_queue")
    .select("*")
    .eq("game_type", gameType)
    .neq("player_id", ctx.userId)
    .gte("rating", callerRating - 200)
    .lte("rating", callerRating + 200)
    .order("joined_at", { ascending: true })
    .limit(1);

  const opponent = candidates?.[0];

  if (opponent) {
    // ── Pair found: create match ───────────────────────────────────────
    const matchState = {
      board: Array(24).fill(0),
      phase: "placement",
      to_move: 1,
      pieces_in_hand: { white: 9, black: 9 },
      pieces_on_board: { white: 0, black: 0 },
      must_capture: false,
      plies_without_progress: 0,
    };

    const { data: match, error: matchErr } = await service
      .from("matches")
      .insert({
        game_type: gameType,
        status: "active",
        state: matchState,
        is_ranked: true,
        time_control_ms: timeControl,
        last_move_at: new Date().toISOString(),
      })
      .select()
      .single();

    if (matchErr || !match) return errorResponse("Failed to create match: " + matchErr?.message, 500);

    // White = caller (joined just now), Black = opponent (was waiting).
    // Coin-flip seat assignment for fairness.
    const flip = Math.random() < 0.5;
    const white_player = flip ? ctx.userId : opponent.player_id;
    const black_player = flip ? opponent.player_id : ctx.userId;

    await service.from("match_players").insert([
      { match_id: match.id, player_id: white_player, seat_index: 0, clock_remaining_ms: timeControl, rating_before: flip ? callerRating : opponent.rating },
      { match_id: match.id, player_id: black_player, seat_index: 1, clock_remaining_ms: timeControl, rating_before: flip ? opponent.rating : callerRating },
    ]);

    // Remove both from queue.
    await service.from("match_queue").delete().in("player_id", [ctx.userId, opponent.player_id]);

    // Notify the opponent (they're now White or Black and it's White's turn).
    if (white_player === opponent.player_id) {
      await sendTurnNotification(service, opponent.player_id, match.id).catch(console.error);
    }

    return jsonResponse({ status: "matched", match_id: match.id, your_color: flip ? "white" : "black" });
  }

  // ── No match: join or update queue ────────────────────────────────────
  await service.from("match_queue").upsert({
    player_id: ctx.userId,
    game_type: gameType,
    rating: callerRating,
    rating_band: 100,
    settings: { time_control_ms: timeControl },
    joined_at: new Date().toISOString(),
  }, { onConflict: "player_id" });

  return jsonResponse({ status: "waiting" });
});

function corsHeaders() {
  return { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type" };
}
