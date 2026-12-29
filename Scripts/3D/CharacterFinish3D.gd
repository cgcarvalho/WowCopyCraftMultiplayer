extends RefCounted
## Sampling and finish are shared; approved texture content and mesh data stay intact.
static func finish(material: BaseMaterial3D) -> void:
	material.rim_enabled = true
	material.rim = .12
	material.rim_tint = .3
	if material.metallic>.4:
		material.roughness = clampf(material.roughness,.28,.7)
	else:
		material.roughness = clampf(material.roughness,.56,.95)
		material.metallic_specular = minf(material.metallic_specular,.42)

static func shadow(actor) -> void:
	var node = MeshInstance3D.new(); node.name = "SoftContactShadow"
	var plane = PlaneMesh.new(); plane.size = Vector2(.86,.62)*(HeroCatalog3D.model_height(actor.model_key())/1.8)
	node.mesh = plane; node.position.y = .018; node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material = ShaderMaterial.new(); material.shader = preload("res://Art3D/Spells/ContactShadow.gdshader"); node.material_override = material
	actor.add_child(node)
