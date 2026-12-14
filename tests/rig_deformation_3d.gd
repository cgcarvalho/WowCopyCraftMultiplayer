extends Node

var failures = 0

func check(value: bool, title: String) -> void:
	if value:print("PASS: " + title)
	else:
		failures += 1
		push_error("FAIL: " + title)

func _ready() -> void:
	for hero in HeroCatalog3D.ORDER:
		for skin in SkinCatalog3D.choices(hero):
			var model = HeroCatalog3D.instantiate_model(hero,skin)
			add_child(model)
			var label = hero + "/" + skin
			var skeletons = model.find_children("*","Skeleton3D",true,false)
			check(skeletons.size() == 1, label + " has one skeleton")
			var rig = skeletons[0] as Skeleton3D
			check(HeroCatalog3D.has_deformation_rig(rig), label + " has the complete neck, clavicle, twist and palm hierarchy")
			check(rig.get_bone_count() == (31 if hero in ["Aurora","Lulu"] else 27), label + " uses the expected body profile")
			if hero == "SirGura":check(rig.find_bone("HairRoot") < 0, "Sir Gura remains bald without hair deformation")
			var player = model.find_children("*","AnimationPlayer",true,false)[0] as AnimationPlayer
			check(player.has_animation("attack") and player.has_animation("run") and player.has_animation("death"), label + " retains combat, locomotion and death clips")
			var meshes = model.find_children("*","MeshInstance3D",true,false)
			var finite = true
			var normalized = true
			var bound = true
			var neck_vertices = 0
			for mesh in meshes:
				if mesh.skin == null:continue
				var neck_bind = -1
				for bind in mesh.skin.get_bind_count():
					var bone = rig.find_bone(mesh.skin.get_bind_name(bind))
					if bone < 0:bone = mesh.skin.get_bind_bone(bind)
					if bone < 0 or bone >= rig.get_bone_count():bound = false
					elif rig.get_bone_name(bone) == "Neck":neck_bind = bind
				for surface in mesh.mesh.get_surface_count():
					var arrays = mesh.mesh.surface_get_arrays(surface)
					var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
					var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
					for vertex in weights.size() / 4:
						var sum = 0.0
						for slot in 4:
							var index = vertex * 4 + slot
							if not is_finite(weights[index]) or weights[index] < 0:finite = false
							if bones[index] < 0 or bones[index] >= mesh.skin.get_bind_count():bound = false
							sum += weights[index]
							if bones[index] == neck_bind and weights[index] > 0.01:neck_vertices += 1
						if absf(sum - 1) > 0.001:normalized = false
			check(finite and normalized and bound, label + " has finite normalized weights and valid skin binds")
			check(neck_vertices > 0, label + " neck control really deforms the mesh")
			for clip in ["idle","run","attack"]:
				player.play(clip)
				player.seek(minf(0.30,player.get_animation(clip).length * 0.4),true)
				player.pause()
				var head = rig.get_bone_global_pose(rig.find_bone("Head"))
				var foot = rig.get_bone_global_pose(rig.find_bone("LeftFoot"))
				check(head.origin.is_finite() and foot.origin.is_finite() and head.basis.determinant() > 0.5, label + " stable head and feet in " + clip)
			remove_child(model)
			model.queue_free()
	print("Rig deformation 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
