## tutorial.gd — 4-screen interactive tutorial for Navakankari
##
## Screens:
##   0. Placement — place pebbles on the board
##   1. Mills     — form three-in-a-row to capture
##   2. Movement  — slide pieces to adjacent points
##   3. Flying    — fly freely when down to 3 pebbles
##
## The first actual match vs. Easy AI is hand-rigged: the AI follows a script
## that lets the player form their first mill in the placement phase.

extends CanvasLayer

class_name Tutorial

signal tutorial_completed

## ── Scene references (set in editor) ─────────────────────────────────────

@onready var step_label: Label = $Panel/StepLabel
@onready var body_label: Label = $Panel/BodyLabel
@onready var next_button: Button = $Panel/NextButton
@onready var skip_button: Button = $Panel/SkipButton
@onready var progress_bar: ProgressBar = $Panel/ProgressBar

## ── Tutorial steps ────────────────────────────────────────────────────────

const STEPS: Array = [
	{
		"title":    "Place Your Pebbles",
		"body":     "Tap any empty point to place a pebble.\nEach player places 9 pebbles — one per turn.",
		"hint_pts": [0, 1, 2, 9, 10, 11],
	},
	{
		"title":    "Form a Mill",
		"body":     "Three of your pebbles in a row along any line = a Mill!\nTap an opponent pebble to capture it.",
		"hint_pts": [0, 1, 2],
	},
	{
		"title":    "Move Your Pebbles",
		"body":     "Once all 9 are placed, tap one of your pebbles,\nthen tap an adjacent empty point to slide it.",
		"hint_pts": [4, 7],
	},
	{
		"title":    "Flying Phase",
		"body":     "When you are down to 3 pebbles you can fly:\ntap your pebble, then tap any empty point on the board.",
		"hint_pts": [6, 8, 15],
	},
]

## AI move script for the hand-rigged first match.
## White (human) is guided to place at 0, 1, 2 to form mill [0,1,2].
## Black (scripted AI) plays poorly to allow this.
static var AI_SCRIPT: PackedInt32Array = PackedInt32Array([
	21, 22, 23,  ## Black places at outer-bottom corners (far from white's mill)
	18, 19, 20,
	15, 16, 17,
])

## ── State ─────────────────────────────────────────────────────────────────

var _current_step: int = 0
var _scripted_ai_index: int = 0

## ── Lifecycle ─────────────────────────────────────────────────────────────

func _ready() -> void:
	skip_button.pressed.connect(_on_skip)
	next_button.pressed.connect(_on_next)
	_show_step(_current_step)

func _show_step(index: int) -> void:
	if index >= STEPS.size():
		_complete()
		return
	var step: Dictionary = STEPS[index]
	step_label.text = step["title"]
	body_label.text = step["body"]
	progress_bar.value = float(index) / float(STEPS.size())

func _on_next() -> void:
	_current_step += 1
	_show_step(_current_step)

func _on_skip() -> void:
	_complete()

func _complete() -> void:
	queue_free()
	tutorial_completed.emit()

## ── Scripted AI helper ────────────────────────────────────────────────────

## Returns the next scripted AI placement point, or -1 if script exhausted.
func next_scripted_ai_placement() -> int:
	if _scripted_ai_index >= AI_SCRIPT.size():
		return -1
	var pt := AI_SCRIPT[_scripted_ai_index]
	_scripted_ai_index += 1
	return pt
