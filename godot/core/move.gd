## move.gd — Move value type for Navakankari
##
## No Godot engine imports — plain GDScript.
## JSON round-trip must match the backend's move_data JSONB column.
##
## Move variants:
##   Place  — place a piece from hand onto an empty point (placement phase)
##   Move   — slide a piece to an adjacent empty point (movement phase)
##   Fly    — move a piece to *any* empty point (flying phase, player at 3 pieces)
##
## An optional .capture field (point index >= 0) means "after forming a mill,
## remove the opponent piece at this point."

class_name Move

## ── Variant enum ──────────────────────────────────────────────────────────

enum Type {
	PLACE,   ## place from hand: .to is the destination
	MOVE,    ## slide: .from -> .to (adjacent)
	FLY,     ## fly: .from -> .to (any empty)
	CAPTURE, ## standalone capture step (submitted separately in backend async flow)
}

## ── Fields ────────────────────────────────────────────────────────────────

var type: Type
var from: int  ## Source point index (-1 for PLACE)
var to: int    ## Destination point index
var capture: int  ## Point of captured piece (-1 if no capture)
var player: int   ## GameState.WHITE or BLACK (set when created by rules engine)

## ── Constructors ──────────────────────────────────────────────────────────

static func place(point: int, p_player: int = 0, p_capture: int = -1) -> Move:
	var m := Move.new()
	m.type = Type.PLACE
	m.from = -1
	m.to = point
	m.capture = p_capture
	m.player = p_player
	return m

static func slide(from_pt: int, to_pt: int, p_player: int = 0, p_capture: int = -1) -> Move:
	var m := Move.new()
	m.type = Type.MOVE
	m.from = from_pt
	m.to = to_pt
	m.capture = p_capture
	m.player = p_player
	return m

static func fly(from_pt: int, to_pt: int, p_player: int = 0, p_capture: int = -1) -> Move:
	var m := Move.new()
	m.type = Type.FLY
	m.from = from_pt
	m.to = to_pt
	m.capture = p_capture
	m.player = p_player
	return m

static func capture_only(point: int, p_player: int = 0) -> Move:
	var m := Move.new()
	m.type = Type.CAPTURE
	m.from = -1
	m.to = -1
	m.capture = point
	m.player = p_player
	return m

## ── JSON serialization ────────────────────────────────────────────────────
## Must match the TypeScript validator in supabase/functions/make-move/validators/navakankari.ts

func to_json() -> Dictionary:
	var d: Dictionary = {
		"type": Type.keys()[type].to_lower(),
		"to": to,
		"player": player,
	}
	if from >= 0:
		d["from"] = from
	if capture >= 0:
		d["capture"] = capture
	return d

static func from_json(d: Dictionary) -> Move:
	var m := Move.new()
	var type_str: String = d.get("type", "place").to_upper()
	m.type = Type[type_str] if Type.has(type_str) else Type.PLACE
	m.from = d.get("from", -1)
	m.to = d.get("to", -1)
	m.capture = d.get("capture", -1)
	m.player = d.get("player", 0)
	return m

## ── Equality ──────────────────────────────────────────────────────────────

func equals(other: Move) -> bool:
	return type == other.type \
		and from == other.from \
		and to == other.to \
		and capture == other.capture

## ── Debug ─────────────────────────────────────────────────────────────────

func to_string_debug() -> String:
	match type:
		Type.PLACE:
			return "Place(%d%s)" % [to, " cap%d" % capture if capture >= 0 else ""]
		Type.MOVE:
			return "Move(%d->%d%s)" % [from, to, " cap%d" % capture if capture >= 0 else ""]
		Type.FLY:
			return "Fly(%d->%d%s)" % [from, to, " cap%d" % capture if capture >= 0 else ""]
		Type.CAPTURE:
			return "Capture(%d)" % capture
	return "UnknownMove"
