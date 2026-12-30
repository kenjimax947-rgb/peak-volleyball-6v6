extends Node
## One court voice, independent of the random stream used by the match.
## The caller owns sound settings, changes of possession and re-call timing.
const LINES := [
    [preload("res://assets/calls/flat_a.wav"), preload("res://assets/calls/flat_b.wav")],
    [preload("res://assets/calls/quick_a.wav"), preload("res://assets/calls/quick_b.wav")],
    [preload("res://assets/calls/back_a.wav"), preload("res://assets/calls/back_b.wav")],
    [preload("res://assets/calls/high_a.wav"), preload("res://assets/calls/high_b.wav")],
    [preload("res://assets/calls/pipe_a.wav"), preload("res://assets/calls/pipe_b.wav")],
]
var _voice := AudioStreamPlayer.new()
var _next := [0, 0, 0, 0, 0]

func _ready() -> void:
    _voice.volume_db = -6.0
    add_child(_voice)

func call_route(route: int) -> void:
    if route < 1 or route > LINES.size(): return
    var index := route - 1
    _voice.stop()
    _voice.stream = LINES[index][_next[index]]
    _next[index] = 1 - _next[index]
    _voice.play()

func silence() -> void:
    _voice.stop()
