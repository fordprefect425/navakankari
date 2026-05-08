// navakankari.ts — Server-side Navakankari move validator
// TypeScript port of godot/core/ logic (board.gd, mills.gd, legal.gd, rules.gd).
// This must stay in sync with the GDScript implementation.

// ── Board topology ─────────────────────────────────────────────────────────

export const POINT_COUNT = 24;

export const ADJACENCY: readonly (readonly number[])[] = [
  [1, 9],          // 0
  [0, 2, 4],       // 1
  [1, 14],         // 2
  [4, 10],         // 3
  [1, 3, 5, 7],    // 4
  [4, 13],         // 5
  [7, 11],         // 6
  [4, 6, 8],       // 7
  [7, 12],         // 8
  [0, 10, 21],     // 9
  [3, 9, 11, 18],  // 10
  [6, 10, 15],     // 11
  [8, 13, 17],     // 12
  [5, 12, 14, 20], // 13
  [2, 13, 23],     // 14
  [11, 16],        // 15
  [15, 17, 19],    // 16
  [12, 16],        // 17
  [10, 19],        // 18
  [16, 18, 20, 22],// 19
  [13, 19],        // 20
  [9, 22],         // 21
  [19, 21, 23],    // 22
  [14, 22],        // 23
];

export const MILLS: readonly (readonly number[])[] = [
  [0, 1, 2],   [21, 22, 23], [0, 9, 21],  [2, 14, 23],  // outer
  [3, 4, 5],   [18, 19, 20], [3, 10, 18], [5, 13, 20],  // middle
  [6, 7, 8],   [15, 16, 17], [6, 11, 15], [8, 12, 17],  // inner
  [1, 4, 7],   [16, 19, 22], [9, 10, 11], [12, 13, 14], // cross
];

// ── State types ────────────────────────────────────────────────────────────

export const EMPTY = 0, WHITE = 1, BLACK = 2;

export type Player = 1 | 2;
export type Phase = "placement" | "movement" | "flying" | "game_over";

export interface GameState {
  board: number[];         // length 24
  phase: Phase;
  to_move: Player;
  pieces_in_hand: { white: number; black: number };
  pieces_on_board: { white: number; black: number };
  must_capture: boolean;
  plies_without_progress: number;
}

export interface MoveData {
  type: "place" | "move" | "fly" | "capture";
  from?: number;
  to?: number;
  capture?: number;
  player: Player;
}

export interface ApplyResult {
  new_state: GameState;
  mill_formed: boolean;
  awaiting_capture: boolean;
  game_ended: boolean;
  winner: 0 | Player;
  error?: string;
}

// ── Initial state factory ─────────────────────────────────────────────────

export function newGame(): GameState {
  return {
    board: Array(POINT_COUNT).fill(EMPTY),
    phase: "placement",
    to_move: WHITE as Player,
    pieces_in_hand: { white: 9, black: 9 },
    pieces_on_board: { white: 0, black: 0 },
    must_capture: false,
    plies_without_progress: 0,
  };
}

export function cloneState(s: GameState): GameState {
  return {
    board: [...s.board],
    phase: s.phase,
    to_move: s.to_move,
    pieces_in_hand: { ...s.pieces_in_hand },
    pieces_on_board: { ...s.pieces_on_board },
    must_capture: s.must_capture,
    plies_without_progress: s.plies_without_progress,
  };
}

// ── Mill helpers ───────────────────────────────────────────────────────────

function millsContainingPoint(point: number): number[] {
  return MILLS.map((_, i) => i).filter(i => MILLS[i].includes(point));
}

function isInMill(state: GameState, point: number, player: Player): boolean {
  if (state.board[point] !== player) return false;
  return millsContainingPoint(point).some(mi => {
    const line = MILLS[mi];
    return line.every(p => state.board[p] === player);
  });
}

function formsNewMill(before: GameState, after: GameState, movedPoint: number): boolean {
  const player = after.board[movedPoint] as Player;
  if (!player) return false;
  for (const mi of millsContainingPoint(movedPoint)) {
    const line = MILLS[mi];
    const completeAfter = line.every(p => after.board[p] === player);
    const completeBefore = line.every(p => before.board[p] === player);
    if (completeAfter && !completeBefore) return true;
  }
  return false;
}

function allOpponentPiecesInMills(state: GameState, capturingPlayer: Player): boolean {
  const opponent = capturingPlayer === WHITE ? BLACK : WHITE;
  for (let p = 0; p < POINT_COUNT; p++) {
    if (state.board[p] === opponent && !isInMill(state, p, opponent as Player)) return false;
  }
  return true;
}

function isCapturable(state: GameState, point: number, capturingPlayer: Player): boolean {
  const opponent = capturingPlayer === WHITE ? BLACK : WHITE;
  if (state.board[point] !== opponent) return false;
  if (!isInMill(state, point, opponent as Player)) return true;
  return allOpponentPiecesInMills(state, capturingPlayer);
}

// ── Legal move validation ──────────────────────────────────────────────────

function areAdjacent(a: number, b: number): boolean {
  return ADJACENCY[a].includes(b);
}

// ── Main apply function ────────────────────────────────────────────────────

export function applyMove(state: GameState, move: MoveData): ApplyResult {
  if (state.phase === "game_over") return err("game is already over");
  if (move.player !== state.to_move && move.type !== "capture") return err("wrong player");
  if (state.must_capture && move.type !== "capture") return err("must capture first");

  switch (move.type) {
    case "place":   return applyPlace(state, move);
    case "move":    return applySlide(state, move);
    case "fly":     return applyFly(state, move);
    case "capture": return applyCapture(state, move);
    default:        return err("unknown move type");
  }
}

function applyPlace(state: GameState, move: MoveData): ApplyResult {
  if (state.phase !== "placement") return err("not in placement phase");
  if (move.to == null || move.to < 0 || move.to >= POINT_COUNT) return err("invalid destination");
  if (state.board[move.to!] !== EMPTY) return err("destination occupied");
  if (state.pieces_in_hand[state.to_move === WHITE ? "white" : "black"] === 0) return err("no pieces in hand");

  const s = cloneState(state);
  s.board[move.to!] = s.to_move;
  if (s.to_move === WHITE) { s.pieces_on_board.white++; s.pieces_in_hand.white--; }
  else                     { s.pieces_on_board.black++; s.pieces_in_hand.black--; }

  const mill = formsNewMill(state, s, move.to!);
  if (mill && move.capture == null) {
    s.must_capture = true;
    return ok(s, true, true, false, 0);
  }
  if (mill && move.capture != null) {
    const capErr = doCapture(s, move.capture);
    if (capErr) return err(capErr);
    s.must_capture = false;
  }
  advanceTurn(s);
  updatePhase(s);
  return checkGameOver(s, mill);
}

function applySlide(state: GameState, move: MoveData): ApplyResult {
  if (state.phase !== "movement") return err("not in movement phase");
  if (move.from == null || move.to == null) return err("from/to required");
  if (state.board[move.from] !== state.to_move) return err("no own piece at source");
  if (state.board[move.to] !== EMPTY) return err("destination occupied");
  if (!areAdjacent(move.from, move.to)) return err("destination not adjacent");

  const s = cloneState(state);
  s.board[move.from] = EMPTY;
  s.board[move.to] = s.to_move;

  const mill = formsNewMill(state, s, move.to);
  if (mill && move.capture == null) {
    s.must_capture = true;
    return ok(s, true, true, false, 0);
  }
  if (mill && move.capture != null) {
    const capErr = doCapture(s, move.capture);
    if (capErr) return err(capErr);
    s.must_capture = false;
  }
  s.plies_without_progress++;
  advanceTurn(s);
  updatePhase(s);
  return checkGameOver(s, mill);
}

function applyFly(state: GameState, move: MoveData): ApplyResult {
  if (state.phase !== "flying") return err("not in flying phase");
  if (move.from == null || move.to == null) return err("from/to required");
  if (state.board[move.from] !== state.to_move) return err("no own piece at source");
  if (state.board[move.to] !== EMPTY) return err("destination occupied");
  if (move.from === move.to) return err("must move to a different point");

  const s = cloneState(state);
  s.board[move.from] = EMPTY;
  s.board[move.to] = s.to_move;

  const mill = formsNewMill(state, s, move.to);
  if (mill && move.capture == null) {
    s.must_capture = true;
    return ok(s, true, true, false, 0);
  }
  if (mill && move.capture != null) {
    const capErr = doCapture(s, move.capture);
    if (capErr) return err(capErr);
    s.must_capture = false;
  }
  s.plies_without_progress++;
  advanceTurn(s);
  updatePhase(s);
  return checkGameOver(s, mill);
}

function applyCapture(state: GameState, move: MoveData): ApplyResult {
  if (!state.must_capture) return err("no mill pending — capture not expected");
  if (move.capture == null) return err("capture point required");
  if (!isCapturable(state, move.capture, state.to_move as Player)) return err("that piece is not a legal capture target");

  const s = cloneState(state);
  const capErr = doCapture(s, move.capture);
  if (capErr) return err(capErr);
  s.must_capture = false;
  s.plies_without_progress = 0;
  advanceTurn(s);
  updatePhase(s);
  return checkGameOver(s, false);
}

// ── Helpers ───────────────────────────────────────────────────────────────

function doCapture(s: GameState, point: number): string | null {
  if (s.board[point] === EMPTY) return "capture target is empty";
  if (s.board[point] === s.to_move) return "cannot capture own piece";
  const opp = s.board[point];
  s.board[point] = EMPTY;
  if (opp === WHITE) s.pieces_on_board.white--;
  else               s.pieces_on_board.black--;
  return null;
}

function advanceTurn(s: GameState): void {
  s.to_move = s.to_move === WHITE ? BLACK as Player : WHITE as Player;
}

function updatePhase(s: GameState): void {
  if (s.phase === "placement" && s.pieces_in_hand.white === 0 && s.pieces_in_hand.black === 0) {
    s.phase = "movement";
  }
  if (s.phase === "movement") {
    const wFly = s.pieces_on_board.white === 3 && s.pieces_in_hand.white === 0;
    const bFly = s.pieces_on_board.black === 3 && s.pieces_in_hand.black === 0;
    if (wFly || bFly) s.phase = "flying";
  }
}

function checkGameOver(s: GameState, mill: boolean): ApplyResult {
  if (s.pieces_in_hand.white === 0 && s.pieces_in_hand.black === 0) {
    if (s.pieces_on_board.white < 3) return ok(s, mill, false, true, BLACK);
    if (s.pieces_on_board.black < 3) return ok(s, mill, false, true, WHITE);
  }
  if (s.phase === "movement") {
    const legal = legalMovesExist(s);
    if (!legal) {
      const winner = s.to_move === WHITE ? BLACK : WHITE;
      return ok(s, mill, false, true, winner);
    }
  }
  if (s.plies_without_progress >= 50) return ok(s, mill, false, true, 0);
  return ok(s, mill, false, false, 0);
}

function legalMovesExist(s: GameState): boolean {
  for (let p = 0; p < POINT_COUNT; p++) {
    if (s.board[p] !== s.to_move) continue;
    for (const nb of ADJACENCY[p]) {
      if (s.board[nb] === EMPTY) return true;
    }
  }
  return false;
}

function ok(s: GameState, mill: boolean, awaiting: boolean, ended: boolean, winner: 0 | Player): ApplyResult {
  if (ended) s.phase = "game_over";
  return { new_state: s, mill_formed: mill, awaiting_capture: awaiting, game_ended: ended, winner };
}

function err(msg: string): ApplyResult {
  return { new_state: null as any, mill_formed: false, awaiting_capture: false, game_ended: false, winner: 0, error: msg };
}
