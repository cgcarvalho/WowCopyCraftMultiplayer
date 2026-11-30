extends MeshInstance3D

var arena: Node3D
var target_id = 0
var source_id = 0
var color = Color.WHITE
var remaining = 3.0

func _ready() -> void:
	var sphere = SphereMesh.new()
	sphere.radius = 0.08
	sphere.height = 0.16
	mesh = sphere
	var material = StandardMaterial3D.new()
	material.albedo_color = color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.emission_enabled = true
	material.emission = color
	material_override = material

func _process(delta: float) -> void:
	remaining -= delta
	var target = arena.actors.get(target_id)
	if target == null or not target.alive() or remaining <= 0 or arena.phase != "active" or not arena.actors.has(source_id) or not arena.actors[source_id].alive():
		queue_free()
		return
	var destination = target.position + Vector3.UP * target.effect_height()
	position = position.move_toward(destination, delta * 8.5)
	if position.distance_to(destination) < 0.12:
		queue_free()
