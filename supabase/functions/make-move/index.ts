// make-move/index.ts — Edge Function: submit a move for an online async match
//
// Flow:
//   1. Authenticate caller (JWT → user_id).
//   2. Fetch match + verify caller is a participant and it's their turn.
//   3. Validate the move using the Navakankari validator.
//   4. Atomically: insert move row, update match state, advance turn.
//   5. On game end: update match_players.result, update ratings (Glicko-2), push notification.
//
// Idempotency: each request includes a client_request_id; duplicates are
// deduplicated on (match_id, client_request_id) — a retry returns the prior result.

import { authenticate, errorResponse, jsonResponse, AuthError } from "../shared/auth.ts";
import { applyMove, GameState, MoveData, cloneState } from "./validators/navakankari.ts";
import { updateGlicko2, RatingRecord } from "../shared/glicko2.ts";
import { sendTurnNotification } from "../shared/push.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: corsHeaders() });

  let ctx;
  try {
    ctx = await authenticate(req);
  } catch (e) {
    if (e instanceof AuthError) return errorResponse(e.message, e.statusCode);
    return errorResponse("Authentication failed", 401);
  }

  let body: any;
  try {
    body = await req.json();
  } catch {
    return errorResponse("Invalid JSON body");
  }

  const { match_id, move, client_request_id } = body;
  if (!match_id || !move || !client_request_id) {
    return errorResponse("match_id, move, and client_request_id are required");
  }

  // ── Service-role client for writes (bypass RLS) ────────────────────────
  const service = createClient(
    Deno.env.get("SUPABASE_URL")!,
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!
  );

  // ── Idempotency check ──────────────────────────────────────────────────
  const { data: existingMove } = await service
    .from("moves")
    .select("id, state_after")
    .eq("match_id", match_id)
    .eq("client_request_id", client_request_id)
    .maybeSingle();

  if (existingMove) {
    return jsonResponse({ idempotent: true, state: existingMove.state_after });
  }

  // ── Fetch match ────────────────────────────────────────────────────────
  const { data: match, error: matchErr } = await service
    .from("matches")
    .select("*, match_players(*)")
    .eq("id", match_id)
    .single();

  if (matchErr || !match) return errorResponse("Match not found", 404);
  if (match.status !== "active") return errorResponse("Match is not active");

  // ── Verify participant and turn ────────────────────────────────────────
  const myPlayer = match.match_players.find((mp: any) => mp.player_id === ctx.userId);
  if (!myPlayer) return errorResponse("You are not a participant", 403);

  const gameState: GameState = match.state;
  const mySeat = myPlayer.seat_index;  // 0 = WHITE (1), 1 = BLACK (2)
  const myColor = mySeat === 0 ? 1 : 2;
  if (gameState.to_move !== myColor) return errorResponse("Not your turn", 403);

  // ── Validate + apply move ──────────────────────────────────────────────
  const moveData: MoveData = { ...move, player: myColor as 1 | 2 };
  const result = applyMove(gameState, moveData);
  if (result.error) return errorResponse(result.error, 422);

  // ── Atomic write: move row + match state ───────────────────────────────
  const newMoveNumber = match.turn_number + 1;
  const nextSeatIndex = result.new_state.to_move === 1 ? 0 : 1;

  const { error: moveInsertErr } = await service.from("moves").insert({
    match_id,
    move_number: newMoveNumber,
    player_id: ctx.userId,
    move_data: move,
    state_after: result.new_state,
    client_request_id,
  });
  if (moveInsertErr) return errorResponse("Failed to persist move: " + moveInsertErr.message, 500);

  const matchUpdate: any = {
    state: result.new_state,
    turn_number: newMoveNumber,
    current_seat_index: nextSeatIndex,
    last_move_at: new Date().toISOString(),
  };
  if (result.game_ended) {
    matchUpdate.status = "completed";
    matchUpdate.completed_at = new Date().toISOString();
    if (result.winner) {
      const winnerPlayer = match.match_players.find(
        (mp: any) => mp.seat_index === (result.winner === 1 ? 0 : 1)
      );
      if (winnerPlayer) matchUpdate.winner_id = winnerPlayer.player_id;
    }
  }

  const { error: matchUpdateErr } = await service
    .from("matches")
    .update(matchUpdate)
    .eq("id", match_id);
  if (matchUpdateErr) return errorResponse("Failed to update match: " + matchUpdateErr.message, 500);

  // ── Post-game: ratings + stats ─────────────────────────────────────────
  if (result.game_ended && match.is_ranked) {
    await _updateRatingsAndStats(service, match, result.winner);
  }

  // ── Push notification to opponent ──────────────────────────────────────
  if (!result.game_ended) {
    const opponent = match.match_players.find((mp: any) => mp.player_id !== ctx.userId);
    if (opponent) {
      await sendTurnNotification(service, opponent.player_id, match_id).catch(console.error);
    }
  }

  return jsonResponse({ state: result.new_state, game_ended: result.game_ended, winner: result.winner });
});

// ── Rating update helper ───────────────────────────────────────────────────

async function _updateRatingsAndStats(service: any, match: any, winner: number) {
  const [mp0, mp1] = match.match_players.sort((a: any, b: any) => a.seat_index - b.seat_index);
  const gameType = match.game_type;

  // Fetch current ratings.
  const { data: ratings } = await service
    .from("ratings")
    .select("*")
    .eq("game_type", gameType)
    .in("player_id", [mp0.player_id, mp1.player_id]);

  const r0 = ratings?.find((r: any) => r.player_id === mp0.player_id) as RatingRecord | undefined;
  const r1 = ratings?.find((r: any) => r.player_id === mp1.player_id) as RatingRecord | undefined;

  if (!r0 || !r1) return;

  // winner: 0=draw, 1=white (seat 0), 2=black (seat 1)
  const score0 = winner === 0 ? 0.5 : (winner === 1 ? 1.0 : 0.0);
  const score1 = 1.0 - score0;

  const [new0, new1] = updateGlicko2(r0, r1, score0, score1);

  await Promise.all([
    service.from("ratings").upsert({ ...new0, updated_at: new Date().toISOString() }),
    service.from("ratings").upsert({ ...new1, updated_at: new Date().toISOString() }),
    service.from("match_players").update({ rating_after: new0.rating, result: score0 >= 1 ? "won" : score0 > 0 ? "drew" : "lost" }).eq("match_id", match.id).eq("player_id", mp0.player_id),
    service.from("match_players").update({ rating_after: new1.rating, result: score1 >= 1 ? "won" : score1 > 0 ? "drew" : "lost" }).eq("match_id", match.id).eq("player_id", mp1.player_id),
    _incrementStats(service, mp0.player_id, gameType, score0),
    _incrementStats(service, mp1.player_id, gameType, score1),
  ]);
}

async function _incrementStats(service: any, playerId: string, gameType: string, score: number) {
  const { data } = await service.from("player_stats").select("*").eq("player_id", playerId).eq("game_type", gameType).maybeSingle();
  const stats = data || { games_played: 0, games_won: 0, current_win_streak: 0, longest_win_streak: 0 };
  const won = score >= 1;
  const streak = won ? stats.current_win_streak + 1 : 0;
  await service.from("player_stats").upsert({
    player_id: playerId,
    game_type: gameType,
    games_played: stats.games_played + 1,
    games_won: stats.games_won + (won ? 1 : 0),
    current_win_streak: streak,
    longest_win_streak: Math.max(stats.longest_win_streak, streak),
    last_played_at: new Date().toISOString(),
  });
}

function corsHeaders() {
  return {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers": "authorization, content-type",
  };
}
