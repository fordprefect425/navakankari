// report-solo-result/index.ts — Record the result of a solo-vs-AI match
//
// Solo games are played entirely client-side; the server only records the
// final outcome for stats purposes (not ranked — no rating change).

import { authenticate, errorResponse, jsonResponse, AuthError } from "../shared/auth.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, content-type" } });

  let ctx;
  try { ctx = await authenticate(req); }
  catch (e) { return errorResponse("Auth failed", 401); }

  const body = await req.json().catch(() => ({}));
  const { game_type = "navakankari", won, game_duration_ms = 0 } = body;

  const service = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  const { data: stats } = await service
    .from("player_stats")
    .select("*")
    .eq("player_id", ctx.userId)
    .eq("game_type", game_type)
    .maybeSingle();

  const existing = stats || { games_played: 0, games_won: 0, current_win_streak: 0, longest_win_streak: 0, total_play_seconds: 0 };
  const streak = won ? existing.current_win_streak + 1 : 0;

  await service.from("player_stats").upsert({
    player_id: ctx.userId,
    game_type,
    games_played: existing.games_played + 1,
    games_won: existing.games_won + (won ? 1 : 0),
    current_win_streak: streak,
    longest_win_streak: Math.max(existing.longest_win_streak, streak),
    total_play_seconds: existing.total_play_seconds + Math.round(game_duration_ms / 1000),
    last_played_at: new Date().toISOString(),
  });

  return jsonResponse({ recorded: true });
});
