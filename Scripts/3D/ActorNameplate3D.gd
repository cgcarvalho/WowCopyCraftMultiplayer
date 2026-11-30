extends Node3D

var actor: Node3D
var card: Control
var display_name = ""

func _ready() -> void:
	card = preload("res://Scripts/3D/HealthBar3D.gd").new()
	card.name = "Health_"+str(actor.actor_id)
	actor.arena.actor_bars.add_child(card)
	card.hide()
	visibility_changed.connect(func():
		if is_instance_valid(card) and not is_visible_in_tree():card.hide())

func _exit_tree() -> void:
	if is_instance_valid(card):
		card.hide()
		card.queue_free()
