extends Node3D

var actor
var root: Node3D
var wolf: Node3D
var wolf_player: AnimationPlayer
var turret: Node3D
var drone: Node3D
var beacon_light: Node3D
var second_farol: Node3D
var revenge_marks: Array[MeshInstance3D] = []
var debt_mark: Node3D
var aurora_aura: Node3D
var aurora_charges: Array[Node3D] = []
var current = ""
var age = 0.0
var previous_pet = Vector3.ZERO
var wolf_action_serial = -1
var aim_marks: Array[MeshInstance3D] = []
var prey_marks: Dictionary = {}
var turret_heat: Node3D

func _ready() -> void:
	actor=get_parent()
	if DisplayServer.get_name()=="headless":set_process(false);return
	set_as_top_level(true);global_transform=Transform3D.IDENTITY

func material(color: String,metallic: float = 0.0) -> StandardMaterial3D:
	var result=StandardMaterial3D.new();result.albedo_color=Color(color);result.metallic=metallic;result.roughness=0.55
	return result

func piece(parent: Node3D,mesh: Mesh,point: Vector3,mat: Material) -> MeshInstance3D:
	var node=MeshInstance3D.new();node.mesh=mesh;node.position=point;node.material_override=mat;parent.add_child(node)
	return node

func machine(flying: bool) -> Node3D:
	var model=Node3D.new();root.add_child(model)
	var brass=material("b78445",0.6);var steel=material("384e58",0.7)
	var base=CylinderMesh.new();base.top_radius=0.18;base.bottom_radius=0.26;base.height=0.14
	piece(model,base,Vector3(0,0.12,0),brass)
	for index in 4:
		var angle=index*TAU/4
		var leg=BoxMesh.new();leg.size=Vector3(0.10,0.12,0.4 if flying else 0.32)
		var node=piece(model,leg,Vector3(sin(angle)*0.2,0.10,cos(angle)*0.2),steel);node.rotation.y=angle
		if flying:
			var rotor=CylinderMesh.new();rotor.top_radius=0.11;rotor.bottom_radius=0.11;rotor.height=0.015
			piece(model,rotor,Vector3(sin(angle)*0.32,0.18,cos(angle)*0.32),brass)
	var mast=CylinderMesh.new();mast.top_radius=0.065;mast.bottom_radius=0.075;mast.height=0.35
	piece(model,mast,Vector3(0,0.32,0),steel)
	var head=SphereMesh.new();head.radius=0.18;head.height=0.27
	piece(model,head,Vector3(0,0.56,0),brass)
	for sign_ in [-1,1]:
		var barrel=CylinderMesh.new();barrel.top_radius=0.035;barrel.bottom_radius=0.045;barrel.height=0.4
		piece(model,barrel,Vector3(sign_*0.08,0.56,-0.19),steel).rotation.x=PI*.5
	var lens=SphereMesh.new();lens.radius=0.045;lens.height=0.09
	var glow=material("7ee8df");glow.emission_enabled=true;glow.emission=Color("7ee8df")
	piece(model,lens,Vector3(0,0.56,-0.17),glow)
	return model

func rebuild(spec: String) -> void:
	if root!=null:remove_child(root);root.queue_free()
	root=Node3D.new();add_child(root);wolf=null;wolf_player=null;turret=null;drone=null;beacon_light=null
	aurora_aura=null;aurora_charges.clear()
	second_farol=null;revenge_marks.clear();debt_mark=null
	aim_marks.clear();prey_marks.clear();wolf_action_serial=-1
	current=spec
	if spec=="precision":
		var glow=material("b7e4a2");glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		for index in 3:
			var mesh=PrismMesh.new();mesh.size=Vector3(.035,.12,.035)
			aim_marks.append(piece(root,mesh,Vector3.ZERO,glow))
	if spec in ["affliction","destruction"]:
		aurora_aura=Tiagolas3D.torus(0.43,Color("8a52bb"));root.add_child(aurora_aura)
		var glow=material("8c55b8");glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.emission_enabled=true;glow.emission=Color("793ab0")
		for index in (6 if spec=="affliction" else 3):
			var mesh=SphereMesh.new();mesh.radius=0.035;mesh.height=0.07
			aurora_charges.append(piece(root,mesh,Vector3.ZERO,glow))
	if spec=="pack":
		wolf=HeroCatalog3D.instantiate_model("PackWolf");root.add_child(wolf)
		wolf.global_position=actor.kit.pet_position;previous_pet=actor.kit.pet_position
		var players=wolf.find_children("*","AnimationPlayer",true,false)
		if not players.is_empty():
			wolf_player=players[0]
			for clip in ["idle","run"]:wolf_player.get_animation(clip).loop_mode=Animation.LOOP_LINEAR
	if spec=="mechanist":
		turret=machine(false);drone=machine(true)
		turret_heat=EffekseerVFX3D.attach(turret,"overheat",true,.5)
		EffekseerVFX3D.attach(drone,"device",true,.25)
	if spec=="holy":
		beacon_light=Node3D.new();root.add_child(beacon_light)
		beacon_light.add_child(Tiagolas3D.torus(0.45,Color("ffe9a4")))
		var glow=material("ffe9a4");glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;glow.emission_enabled=true;glow.emission=Color("ffe9a4")
		for index in 2:
			var cross=BoxMesh.new();cross.size=Vector3(0.07,0.28,0.035) if index==0 else Vector3(0.23,0.07,0.035)
			piece(beacon_light,cross,Vector3(0,0.35,0),glow)
		second_farol=beacon_light.duplicate();root.add_child(second_farol)
		EffekseerVFX3D.attach(beacon_light,"holy_ground",true,.45)
		EffekseerVFX3D.attach(second_farol,"holy_ground",true,.45)
	if spec=="vengeance":
		var glow=material("eead51");glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;glow.emission_enabled=true;glow.emission=Color("da8a31")
		for index in 6:
			var shard=PrismMesh.new();shard.size=Vector3(0.06,0.16,0.05)
			revenge_marks.append(piece(root,shard,Vector3.ZERO,glow))
		debt_mark=Tiagolas3D.torus(0.5,Color("f4be63"));root.add_child(debt_mark)

func _process(delta: float) -> void:
	var spec=actor.build.get("spec","")
	if spec!=current:rebuild(spec)
	if root==null:return
	root.visible=actor.alive() and actor.arena.phase=="active"
	if not root.visible:return
	age+=delta
	if aurora_aura!=null:
		aurora_aura.global_position=actor.position+Vector3.UP*0.04
		aurora_aura.visible=actor.kit.buffs.has("epidemic") or actor.kit.buffs.has("void_walk") or actor.kit.buffs.has("haunt_proc")
		aurora_aura.scale=Vector3.ONE*(1.0+sin(age*5)*0.06)
		var charge_count=actor.kit.count("torment" if spec=="affliction" else "ruin")
		for index in aurora_charges.size():
			var charge=aurora_charges[index];charge.visible=index<charge_count
			var angle=age*1.2+index*TAU/aurora_charges.size()
			charge.global_position=actor.position+Vector3(cos(angle)*0.48,float(HeroCatalog3D.MODEL_HEIGHTS[actor.hero_id])*0.7+sin(age*2+index)*0.05,sin(angle)*0.48)
	if beacon_light!=null:
		var ids: Array=actor.kit.farols.keys()
		for index in 2:
			var node=beacon_light if index==0 else second_farol
			var recipient=actor.arena.actors.get(ids[index]) if index<ids.size() else null
			node.visible=recipient!=null and recipient.alive()
			if node.visible:node.global_position=recipient.position+Vector3.UP*0.04;node.rotation.y=age
	if current=="vengeance":
		var amount=actor.kit.revenge()
		for index in revenge_marks.size():
			var shard=revenge_marks[index];shard.visible=amount>index*actor.kit.revenge_cap()/6.0
			var angle=age*0.8+index*TAU/6
			shard.global_position=actor.weapon_position()+Vector3(cos(angle)*0.18,sin(angle)*0.18,0)
		var target=actor.arena.actors.get(actor.kit.debt_target)
		debt_mark.visible=actor.kit.debt_time>0 and target!=null and target.alive()
		if debt_mark.visible:debt_mark.global_position=target.position+Vector3.UP*target.effect_height();debt_mark.rotation.x=PI*0.5;debt_mark.rotation.y=age
	if wolf!=null:
		for id in prey_marks.keys():
			if not actor.kit.marks.has(id):prey_marks[id].queue_free();prey_marks.erase(id)
		for id in actor.kit.marks:
			var prey=actor.arena.actors.get(id)
			if prey==null or not prey.alive():continue
			if not prey_marks.has(id):
				prey_marks[id]=Tiagolas3D.torus(.45,Color("a5dbae"));root.add_child(prey_marks[id])
				EffekseerVFX3D.attach(prey_marks[id],"prey_mark",true,.7)
			prey_marks[id].global_position=prey.position+Vector3.UP*.06
		var destination: Vector3=actor.kit.pet_position
		wolf.global_position=destination if wolf.global_position.distance_to(destination)>4 else wolf.global_position.lerp(destination,minf(1,delta*16))
		var speed=destination.distance_to(previous_pet)/maxf(0.001,delta)
		var target=actor.arena.actors.get(actor.kit.pet_action_target) if actor.kit.pet_action_time>0 else actor.kit.active_pet_target()
		var biting=actor.kit.pet_action_time>0 and target!=null and target.enemy and target.alive() and actor.kit.pet_recall<=0
		var direction: Vector3=(target.global_position-wolf.global_position) if biting else destination-previous_pet
		if direction.length_squared()>0.00001:wolf.rotation.y=lerp_angle(wolf.rotation.y,atan2(-direction.x,-direction.z),minf(1,delta*12))
		if wolf_player!=null:
			var clip="attack" if biting else ("run" if speed>0.2 else "idle")
			if wolf_player.current_animation!=clip or not wolf_player.is_playing() or (biting and wolf_action_serial!=actor.kit.pet_action_serial):wolf_player.play(clip,0.1)
			wolf_action_serial=actor.kit.pet_action_serial
			wolf_player.speed_scale=clampf(speed/2.0,0.8,2.2) if clip=="run" else (1.3 if actor.kit.buffs.has("hunt") and clip=="attack" else 1.0)
		previous_pet=destination
	for index in aim_marks.size():
		aim_marks[index].visible=index<actor.kit.count("aim")
		aim_marks[index].global_position=actor.weapon_position()+Vector3((index-1)*.07,.16,0)
	if turret!=null:
		if is_instance_valid(turret_heat):turret_heat.visible=actor.kit.buffs.has("overdrive")
		turret.visible=actor.kit.device_time>0;turret.global_position=actor.kit.device
		var targets=actor.kit.enemies(actor.kit.device,6)
		if not targets.is_empty():
			var direction: Vector3=targets[0].position-turret.global_position
			turret.rotation.y=atan2(-direction.x,-direction.z)
		drone.visible=actor.kit.buffs.has("drone")
		drone.global_position=actor.global_position+Vector3(cos(age*2)*0.6,1.65+sin(age*4)*0.08,sin(age*2)*0.6)
		drone.rotation.y=age*3
