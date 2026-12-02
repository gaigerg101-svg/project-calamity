extends Node2D
## Run 58 lane Y: a stand-in for T's trainer nodes in the art preview and the lane's tests (only the fields the art reads).

signal struck

var lit: bool = false
var done: bool = false
var down: bool = false
var tell: bool = false
var bands: int = 3
var angle: float = 0.0
var arm_angle: float = 0.0
