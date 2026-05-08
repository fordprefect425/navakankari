## match_subscription.gd — Supabase Realtime websocket subscription
##
## Subscribes to changes on public.matches for a given match_id.
## When the opponent makes a move, the backend updates matches.state;
## this node receives the UPDATE event and applies it to the UI.
##
## Signal: state_updated(new_state: GameState)
##
## Usage:
##   var sub := MatchSubscription.new()
##   add_child(sub)
##   sub.state_updated.connect(_on_opponent_moved)
##   sub.subscribe(match_id)

extends Node

class_name MatchSubscription

signal state_updated(new_state: GameState)
signal connection_error(reason: String)

## ── Config ────────────────────────────────────────────────────────────────

const REALTIME_URL := "wss://lljdcgjwrhwxlhrmizij.supabase.co/realtime/v1/websocket"

## ── State ─────────────────────────────────────────────────────────────────

var _ws := WebSocketPeer.new()
var _match_id: String = ""
var _connected: bool = false
var _heartbeat_timer: float = 0.0
const HEARTBEAT_INTERVAL := 25.0  ## seconds

## ── Public API ────────────────────────────────────────────────────────────

func subscribe(match_id: String) -> void:
	_match_id = match_id
	## JWT is passed as a query param; Supabase Realtime accepts it that way.
	var token := Supabase._jwt if Supabase._jwt != "" else Supabase.SUPABASE_ANON_KEY
	var url := "%s?apikey=%s&vsn=1.0.0&token=%s" % [REALTIME_URL, Supabase.SUPABASE_ANON_KEY, token]
	var err := _ws.connect_to_url(url)
	if err != OK:
		connection_error.emit("WebSocket connect failed: %d" % err)

func unsubscribe() -> void:
	if _connected:
		_ws.close()
	_connected = false

## ── Godot process loop ────────────────────────────────────────────────────

func _process(delta: float) -> void:
	_ws.poll()
	match _ws.get_ready_state():
		WebSocketPeer.STATE_OPEN:
			if not _connected:
				_connected = true
				_send_join()
			_heartbeat_timer += delta
			if _heartbeat_timer >= HEARTBEAT_INTERVAL:
				_heartbeat_timer = 0.0
				_send_heartbeat()
			while _ws.get_available_packet_count() > 0:
				_handle_packet(_ws.get_packet())
		WebSocketPeer.STATE_CLOSING, WebSocketPeer.STATE_CLOSED:
			if _connected:
				_connected = false
				connection_error.emit("WebSocket closed")

## ── Protocol ──────────────────────────────────────────────────────────────

func _send_join() -> void:
	var msg := JSON.stringify({
		"topic": "realtime:public:matches:id=eq.%s" % _match_id,
		"event": "phx_join",
		"payload": {"config": {"broadcast": {"self": false}, "presence": {}, "postgres_changes": [
			{"event": "UPDATE", "schema": "public", "table": "matches", "filter": "id=eq.%s" % _match_id}
		]}},
		"ref": "1"
	})
	_ws.send_text(msg)

func _send_heartbeat() -> void:
	var msg := JSON.stringify({"topic": "phoenix", "event": "heartbeat", "payload": {}, "ref": "hb"})
	_ws.send_text(msg)

func _handle_packet(packet: PackedByteArray) -> void:
	var text := packet.get_string_from_utf8()
	var parsed: Dictionary = JSON.parse_string(text) if text else {}
	if parsed.is_empty():
		return
	var event: String = parsed.get("event", "")
	var payload: Dictionary = parsed.get("payload", {})
	if event == "postgres_changes":
		var record: Dictionary = payload.get("data", {}).get("record", {})
		if record.is_empty():
			return
		var raw_state: Dictionary = record.get("state", {})
		var new_game_state := _deserialize_state(raw_state)
		if new_game_state != null:
			state_updated.emit(new_game_state)

## ── State deserialization ─────────────────────────────────────────────────

## Convert the JSONB match state from the backend to a GameState.
## Backend stores state as the match.state JSONB column (see 04_supabase_schema.md).
static func _deserialize_state(raw: Dictionary) -> GameState:
	if raw.is_empty():
		return null
	var s := GameState.new_game()
	# Board.
	var board_arr: Array = raw.get("board", [])
	for i in range(mini(board_arr.size(), Board.POINT_COUNT)):
		s.board[i] = int(board_arr[i])
	# Phase.
	var phase_str: String = raw.get("phase", "placement")
	match phase_str:
		"placement": s.phase = GameState.Phase.PLACEMENT
		"movement":  s.phase = GameState.Phase.MOVEMENT
		"flying":    s.phase = GameState.Phase.FLYING
		"game_over": s.phase = GameState.Phase.GAME_OVER
	# Turn.
	s.to_move = int(raw.get("to_move", GameState.WHITE))
	# Hands.
	var hand: Dictionary = raw.get("pieces_in_hand", {})
	s.pieces_in_hand = Vector2i(int(hand.get("white", 0)), int(hand.get("black", 0)))
	# On board.
	var onb: Dictionary = raw.get("pieces_on_board", {})
	s.pieces_on_board = Vector2i(int(onb.get("white", 0)), int(onb.get("black", 0)))
	s.must_capture = bool(raw.get("must_capture", false))
	return s

func _exit_tree() -> void:
	unsubscribe()
