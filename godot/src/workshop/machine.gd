class_name Machine
extends StaticBody3D
## A fixed thing you can look at and click: the punch clock, the paper roll.

signal used

const LAYER := 32

var prompt := ""


func _init(prompt_key := "", size := Vector3.ONE) -> void:
	prompt = prompt_key
	collision_layer = LAYER | Part.WORLD
	collision_mask = 0
	add_to_group(&"machines")
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = size
	cs.shape = b
	add_child(cs)
