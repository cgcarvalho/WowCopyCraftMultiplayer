extends Node3D

const Geometry=preload("res://Scripts/3D/FXGeometry3D.gd")
const FLASH_LIMITS={"low":6,"balanced":10,"high":14}
static var active_flash_lights:=0

var lifetime = 0.65
var age = 0.0
var pool_key = ""
var parts: Array[Dictionary] = []
var native_vfx: Node3D
var flash_light: OmniLight3D
var flash_claimed:=false

func reset() -> void:
	age=0
	transform=Transform3D.IDENTITY
	show()
	release_flash()
	if native_vfx != null:native_vfx.restart.call_deferred()
	for item in parts:
		item.node.transform=item.rest
		item.node.set_instance_shader_parameter("part_alpha",item.alpha)

func part(mesh: Mesh, position_: Vector3, color: Color, mode: String, alpha: float = 0.7, velocity_: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var node = MeshInstance3D.new()
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.material_override = Geometry.material()
	node.set_instance_shader_parameter("part_tint", color)
	node.set_instance_shader_parameter("part_alpha", alpha)
	node.position = position_
	add_child(node)
	parts.append({"node": node, "origin": position_, "mode": mode, "alpha": alpha, "velocity": velocity_})
	return node

func ring(radius: float, y: float, color: Color, mode: String = "pulse") -> MeshInstance3D:
	return part(Geometry.torus(radius), Vector3(0, y, 0), color, mode, 0.6)

func sparks(color: Color, count: int = 10, y: float = 0.6) -> void:
	for index in count:
		var angle = TAU * index / count
		var mesh = Geometry.sphere(0.025, 0.05)
		part(mesh, Vector3(0, y, 0), color, "spark", 0.8, Vector3(cos(angle) * 1.6, 0.5 + float(index % 3) * 0.3, sin(angle) * 1.6))

func stop_presentation() -> void:
	if native_vfx != null:native_vfx.stop()
	release_flash()

func _exit_tree() -> void:
	release_flash()

func release_flash() -> void:
	if is_instance_valid(flash_light):flash_light.light_energy=0
	if flash_claimed:active_flash_lights=maxi(0,active_flash_lights-1);flash_claimed=false

func build(kind: String, color: Color = Color("ffe5b3"), profile: String = "") -> void:
	if kind.begins_with("raider_") or kind.begins_with("jarl_"):
		var defensive=kind.begins_with("jarl_")
		var tint=Color("e7b974") if defensive else Color("d57654")
		lifetime=.65
		for index in 3:
			var arc=ring(.22+index*.17,.05+index*.07,tint)
			arc.rotation.x=PI*.5 if kind in ["jarl_block","raider_slash","raider_cut"] else 0.0
		if kind in ["raider_cry","jarl_challenge","jarl_oath","jarl_palisade","raider_banner"]:
			ring(1.7,.04,tint);sparks(tint,12,.1)
			for index in 8:
				var angle=TAU*index/8
				var rune=part(Geometry.prism(Vector3(.08,.25,.05)),Vector3(sin(angle)*1.3,.15,cos(angle)*1.3),tint,"rise",.8)
				rune.rotation.y=angle
	elif kind.begins_with("virt_") or kind.begins_with("maestro_"):
		var healing=kind.begins_with("maestro_")
		var tint=Color("69d9bb") if healing else Color("e7c07b")
		lifetime=.75
		for index in 3:
			var wave=ring(.25+index*.18,index*.10,tint)
			wave.rotation.x=PI*.5
		if kind in ["virt_crescendo","virt_encore","virt_solo_pulse","maestro_hope","maestro_stage","maestro_refrain"]:
			ring(2.0,.04,tint);ring(1.4,.08,Color("ecd49e"));sparks(tint,14,.2)
		for index in 5:
			var strand=part(Geometry.box(Vector3(.018,.15+index*.05,.018)),Vector3((index-2)*.10,.28,0),tint,"rise",.85)
			strand.rotation.z=(index-2)*.12
	elif kind in ["chaos_impact","shadow_trance"]:
		lifetime=0.65 if kind=="chaos_impact" else 0.45
		ring(1.6 if kind=="chaos_impact" else 0.45,0.04,Color("7938bb"))
		ring(0.7 if kind=="chaos_impact" else 0.3,0.08,Color("b48be4"))
		sparks(Color("8b4bc4"),16 if kind=="chaos_impact" else 7)
	elif kind in ["storm_tempest","lightning_impact"]:
		lifetime=0.65 if kind=="storm_tempest" else 0.35
		ring(2.3 if kind=="storm_tempest" else 0.3,0.04,color)
		for index in 10:
			var angle=TAU*index/10
			var beam=Geometry.box(Vector3(0.025,0.45 if kind=="storm_tempest" else 0.15,0.025))
			var radius=1.5 if kind=="storm_tempest" else 0.20
			var segment=part(beam,Vector3(cos(angle)*radius,0.4,sin(angle)*radius),Color("c6f6ff"),"beam",0.85)
			segment.rotation.z=sin(angle)*0.6
	elif kind in ["ice_shatter", "ice_critical", "frost_lance"]:
		lifetime = 0.55 if kind == "ice_shatter" else 0.3
		var flash = ring(0.30 if kind == "ice_shatter" else 0.16, 0, Color("c5f5ff"))
		flash.rotation.x = PI * 0.5
		var count = 14 if kind == "ice_shatter" else 7
		for index in count:
			var angle = TAU * index / count
			var crystal = Geometry.prism(Vector3(0.045, 0.18, 0.055))
			var velocity = Vector3(cos(angle), 0.1 + (index % 3) * 0.35, sin(angle)) * 1.5
			var shard = part(crystal, Vector3.ZERO, color, "spark", 0.9, velocity)
			shard.rotation = Vector3(angle * 0.6, angle, angle * 1.3)
	elif kind == "glacial_armor":
		lifetime = 5.0
		ring(0.5, 0.06, color, "spin")
		for index in 6:
			var angle = TAU * index / 6
			var plate = Geometry.prism(Vector3(0.22, 0.40, 0.07))
			var shard = part(plate, Vector3(cos(angle) * 0.43, 0.9, sin(angle) * 0.43), color, "armor", 0.45)
			shard.rotation.y = -angle
	elif kind == "blizzard":
		lifetime = 0.75
		ring(2.2, 0.045, color)
		ring(1.5, 0.07, Color("c5f5ff"))
		for index in 18:
			var angle = TAU * index / 18
			var shard = Geometry.prism(Vector3(0.06, 0.27, 0.06))
			part(shard, Vector3(cos(angle) * 1.7, 0.1, sin(angle) * 1.7), color, "rise", 0.65)
	elif kind == "jefferson_rupture":
		lifetime = 0.7
		ring(1.15, 0.06, color)
		sparks(color, 16, 0.12)
		for index in 8:
			var angle = TAU * index / 8
			var shard = Geometry.prism(Vector3(0.12, 0.65, 0.12))
			part(shard, Vector3(cos(angle) * 0.6, 0.2, sin(angle) * 0.6), color, "rise", 0.65)
	elif kind == "jefferson_lance":
		lifetime = 0.38
		var beam = Geometry.box(Vector3(0.12, 0.12, 7))
		part(beam, Vector3(0, 0.7, -3.5), color, "beam", 0.7)
		for index in 12:
			var segment = Geometry.box(Vector3(0.035, 0.035, 0.7))
			var node = part(segment, Vector3(sin(index * 2.4) * 0.16, 0.7, -0.3 - index * 0.56), color, "beam", 0.85)
			node.rotation.y = sin(index * 2.4) * 0.45
	elif kind == "jefferson_channel":
		lifetime = 0.95
		ring(2.7, 0.08, color)
		ring(1.7, 0.12, color)
		sparks(color, 24, 0.45)
	elif kind == "jefferson_interrupted":
		lifetime = 0.55
		ring(0.65, 1.3, color, "collapse")
		sparks(color, 10, 1.5)
	elif kind == "impact":
		lifetime = 0.24
		sparks(color, 7, 0)
		var flash = ring(0.12, 0, color)
		flash.rotation.x = PI * 0.5
	elif kind in ["holy_light", "second_wind", "divine_dawn"]:
		lifetime = 0.85
		ring(2.4 if kind == "divine_dawn" else 0.55, 0.05, color)
		ring(0.40, 0.4, color, "rise")
		for index in 8:
			var angle = TAU * index / 8
			var light = Geometry.sphere(0.025, 0.05)
			part(light, Vector3(cos(angle) * 0.45, 0.2 + index * 0.07, sin(angle) * 0.45), color, "rise", 0.65)
	elif kind in ["corruption", "curse_of_death", "soul_reap"]:
		lifetime = 0.8
		ring(1.3 if kind == "soul_reap" else 0.45, 0.045, color)
		for index in 8:
			var angle = TAU * index / 8
			var mesh = Geometry.sphere(0.045 if kind == "soul_reap" else 0.025, (0.045 if kind == "soul_reap" else 0.025) * 2)
			part(mesh, Vector3(cos(angle) * 0.4, 0.2 + index * 0.07, sin(angle) * 0.4), color, "orbit", 0.65)
	elif kind in ["field_beacon", "valve_burst", "overload", "consecration", "arrow_rain"]:
		lifetime = 0.7
		ring(1.25 if kind == "valve_burst" else 0.6, 0.045, color)
		sparks(color, 12, 0.1)
		if kind in ["valve_burst", "overload"]:
			for index in 6:
				var mesh = Geometry.sphere(0.12, 0.24)
				var angle = TAU * index / 6
				part(mesh, Vector3(cos(angle) * 0.2, 0.1, sin(angle) * 0.2), color, "smoke", 0.13, Vector3(cos(angle), 0.7, sin(angle)))
	elif kind in ["blade_guard", "steel_step", "charge"]:
		ring(0.65, 0.08, color)
		ring(0.38, 0.55, color, "rise")
	elif kind in ["blade_dance", "bladestorm"]:
		lifetime = 4.0 if kind == "blade_dance" else 6.0
		ring(1.35, 0.06, color, "spin")
	else:
		lifetime = 0.25
		var flash = ring(0.12, 0.0, color)
		flash.rotation.x = PI * 0.5
		sparks(color, 5, 0)
	var asset = profile if not profile.is_empty() else EffekseerVFX3D.event_asset(kind)
	native_vfx = EffekseerVFX3D.attach(self,asset,lifetime>1.5,1.0,true)
	if native_vfx!=null:
		var minimum=1.6 if asset=="overheat" else 1.0 if asset in ["explosion","chaos_hit","shadow_hit","nature_hit","boss_rupture","boss_channel","epidemic"] else .7
		lifetime=maxf(lifetime,minimum)
	if native_vfx != null and kind != "jefferson_lance" and not (kind.begins_with("raider_") or kind.begins_with("jarl_") or kind.begins_with("virt_") or kind.begins_with("maestro_")):
		for item in parts:item.node.hide()
	if native_vfx!=null and asset in ["explosion","chaos_hit","frost_critical","storm_hit","holy_burst","boss_rupture","boss_channel"]:
		flash_light=OmniLight3D.new()
		flash_light.light_color=Color("9b54d5") if asset.begins_with("shadow") or asset in ["chaos_hit","boss_rupture","boss_channel"] else Color("7acfff") if asset in ["frost_critical","storm_hit"] else Color("ffcd76")
		flash_light.omni_range=2.8
		flash_light.light_energy=0
		flash_light.light_specular=.3
		flash_light.shadow_enabled=false
		flash_light.position.y=.35
		add_child(flash_light)

func advance(delta: float) -> void:
	age += delta
	if flash_light!=null:
		if age<.22:
			if not flash_claimed and active_flash_lights<int(FLASH_LIMITS[preload("res://Scripts/3D/RenderQuality3D.gd").current]):
				flash_claimed=true;active_flash_lights+=1
			if flash_claimed:flash_light.light_energy=2.1*pow(1-age/.22,2)
		else:release_flash()
	var progress = clampf(age / lifetime, 0, 1)
	var fade = 1 - progress
	for item in parts:
		var node: MeshInstance3D = item.node
		match item.mode:
			"collapse":
				node.scale = Vector3.ONE * maxf(0.01, 1 - progress)
			"pulse":
				node.scale = Vector3.ONE * (0.6 + progress * 0.8)
			"rise":
				node.position = item.origin + Vector3.UP * progress * 0.6
			"spark":
				node.position += item.velocity * delta
				node.scale = Vector3.ONE * maxf(0.05, fade)
			"beam":
				node.scale = Vector3(0.7 + progress * 0.6, 1, 0.7 + progress * 0.6)
			"orbit":
				var a = age * 8 + item.origin.y * 8
				node.position = Vector3(cos(a) * (0.4 + progress * 0.3), item.origin.y + progress * 0.5, sin(a) * (0.4 + progress * 0.3))
			"armor":
				var a = atan2(item.origin.z, item.origin.x) + age * 0.6
				node.position = Vector3(cos(a) * 0.43, item.origin.y + sin(age * 3 + a) * 0.035, sin(a) * 0.43)
				node.rotation.y = -a
				fade = minf(1, (lifetime - age) * 2)
			"smoke":
				node.position += item.velocity * delta
				node.scale = Vector3.ONE * (1 + progress * 2)
			"spin":
				node.scale = Vector3.ONE * (0.96 + sin(age * 12) * 0.04)
				fade = minf(1, (lifetime - age) * 3)
		node.set_instance_shader_parameter("part_alpha", item.alpha * fade)
