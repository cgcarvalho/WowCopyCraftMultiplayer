extends Node

var failures=0
var arena

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	for frame in 3:await get_tree().process_frame
	var count=arena.hud.static_refresh_count
	for frame in 5:arena.hud._process(0)
	check(arena.hud.static_refresh_count==count,"unchanged hidden selector does not rebuild its labels or layout")
	for hero in HeroCatalog3D.ORDER:
		arena.remove_actor(1)
		var actor=arena.spawn_actor(1,false,Vector3.ZERO,hero)
		var first=TalentTree3D.branches(hero)[0]
		var build={"spec":first,"choices":TalentTree3D.default_choices(first)}
		actor.set_build(build)
		var original=actor.animation_player.get_animation_list()
		for spec in TalentTree3D.branches(hero):actor.set_build({"spec":spec,"choices":TalentTree3D.default_choices(spec)})
		actor.set_build(build)
		check(actor.animation_player.get_animation_list()==original,hero+" drops aliases of previously visited specializations")
		actor.play_action("attack");actor.update_presentation(0)
		actor.pose_time=0;actor.update_presentation(.1)
		var machine=actor.animation_tree.tree_root.get_node("Action")
		check(machine.get_transition_count()<original.size()*2,hero+" only creates direct transitions used by playback")
		await get_tree().process_frame
	arena.remove_actor(1)
	var aurora=arena.spawn_actor(1,false,Vector3.ZERO,"Aurora","boss",TalentTree3D.default_build("Aurora"))
	var normal=aurora.ability("aff_haunt")
	check(normal.is_read_only() and aurora.kit.data().is_read_only(),"resolved skills and stats are immutable")
	aurora.kit.buffs.haunt_proc=8
	check(aurora.ability("aff_haunt").cast==0 and normal.cast>0,"instant proc does not mutate the normal cached skill")
	aurora.kit.buffs.erase("haunt_proc")
	check(is_same(aurora.ability("aff_haunt"),normal),"expiring proc restores the cached normal variant")
	aurora.build.choices[1]=1
	check(aurora.ability("aff_haunt").cd==4,"cache detects an in-place talent change")
	var schema=preload("res://Scripts/Data/DefinitionSchema.gd").validate_catalog()
	check(schema.is_empty(),"all skill/tree definitions satisfy the shared schema: "+str(schema))
	var mage=arena.spawn_actor(98,false,Vector3.ZERO,"Gandalfalo","boss",TalentTree3D.default_build("Gandalfalo"))
	var boss=arena.actors[-1];boss.position=Vector3(0,0,-1);boss.hp=600
	check(mage.cast("frost_lance",-1).is_empty(),"Frost primary starts through its specialization action route")
	for tick in 15:mage.server_tick(.1)
	check(boss.hp<600,"Frost primary resolves a real projectile hit after cast and travel")
	arena.remove_actor(98)
	var text=preload("res://Scripts/3D/AbilityText3D.gd").description("valve_burst",{"description":"125 de dano em raio 125"})
	check(text=="125 de dano em raio 1,25 m","unit formatting never changes an unrelated damage number")
	var effect=arena.fx_pool.acquire("blizzard",Color.CYAN)
	arena.add_child(effect);effect.advance(.3)
	var identity=effect.get_instance_id()
	arena.fx_pool.release(effect)
	var reused=arena.fx_pool.acquire("blizzard",Color.CYAN)
	arena.add_child(reused)
	check(reused.get_instance_id()==identity and reused.age==0 and reused.visible,"pool resets time and visibility when reusing an effect")
	check(reused.parts[0].node.transform==reused.parts[0].rest,"pool restores part transforms rather than retaining the previous cast")
	var other=arena.fx_pool.acquire("blizzard",Color.MAGENTA);arena.add_child(other)
	check(reused.parts[0].node.mesh==other.parts[0].node.mesh,"simultaneous spells share immutable geometry")
	check(reused.parts[0].node.material_override==other.parts[0].node.material_override,"spell materials are shared with individual instance colors")
	other.advance(.2)
	check(reused.parts[0].node.get_instance_shader_parameter("part_tint")!=other.parts[0].node.get_instance_shader_parameter("part_tint"),"one spell cannot change another spell's color")
	arena.fx_pool.release(reused);arena.fx_pool.release(other)
	for index in 40:
		var extra=arena.fx_pool.acquire("impact",Color(float(index)/40,.4,.7))
		arena.add_child(extra);arena.fx_pool.release(extra)
	check(arena.fx_pool.retained<=32,"retained cosmetic effects remain bounded after many variants")
	var ribbon=preload("res://Scripts/3D/RibbonMesh3D.gd").new()
	var history=[{"base":Vector3(1,2,3),"tip":Vector3(2,2,3),"age":0.0},{"base":Vector3(1,2,4),"tip":Vector3(2,2,4),"age":.05}]
	var mesh_id=ribbon.mesh.get_rid()
	check(ribbon.update(history,.06,Color.WHITE),"fixed ribbon becomes visible with two samples")
	check(is_equal_approx(ribbon.vertex_bytes.decode_float(0),1) and is_equal_approx(ribbon.vertex_bytes.decode_float(4),2),"ribbon vertex buffer uses the expected float32 layout")
	check(ribbon.color_bytes[3]>0 and ribbon.color_bytes[3]<255,"ribbon attribute buffer uses normalized RGBA8 alpha")
	ribbon.update(history,.20,Color.WHITE)
	check(ribbon.mesh.get_rid()==mesh_id and ribbon.mesh.get_surface_count()==1,"ribbon updates reuse the same mesh and surface")
	check(not ribbon.update([],1,Color.WHITE),"empty ribbon is hidden without rebuilding its surface")
	var codec=preload("res://Scripts/3D/ArenaReplication3D.gd").new()
	var packet=arena.snapshot_packet()
	check(not codec.decode(arena,packet),"dynamic frames arriving before their reliable baseline are discarded")
	codec.accept_roster(arena.pack_actors(),arena.roster_revision)
	arena.snapshot_serial=1000
	packet=arena.snapshot_packet()
	check(codec.decode(arena,packet) and arena.actors[1].hero_id=="Aurora" and arena.actors[1].build==aurora.build,"compact frame roundtrip retains reliable hero/build identity")
	arena.snapshot_serial+=1
	packet=arena.snapshot_packet()
	var chunks=ceili(float(packet.size())/100)
	for part in range(chunks-1,0,-1):codec.receive_chunk(arena,1001,part,chunks,packet.slice(part*100,mini(packet.size(),(part+1)*100)))
	check(arena.last_serial==1000,"incomplete fragmented frame never partially changes the game")
	check(codec.receive_chunk(arena,1001,0,chunks,packet.slice(0,100)) and arena.last_serial==1001,"out-of-order chunks reconstruct a complete disposable frame")
	check(not codec.receive_chunk(arena,1000,0,1,packet) and not codec.receive_chunk(arena,1002,0,65,packet),"stale and oversized fragment groups are rejected")
	var wrong=bytes_to_var(packet.decompress_dynamic(262144,FileAccess.COMPRESSION_DEFLATE))
	wrong[1]+=1
	check(not codec.decode(arena,var_to_bytes(wrong).compress(FileAccess.COMPRESSION_DEFLATE)),"old definitions cannot decode a newer roster revision")
	for id in arena.RenderQuality.IDS:
		check(arena.set_graphics_quality(id,false),"graphics preset applies: "+id)
		check(get_viewport().msaa_3d==arena.RenderQuality.PRESETS[id].msaa,"preset controls viewport quality: "+id)
	check(not arena.set_graphics_quality("invalid",false),"unknown graphics preset is rejected")
	arena.set_graphics_quality("high",false)
	var lightweight=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	lightweight.presentation_enabled=false
	add_child(lightweight);lightweight.start_solo()
	lightweight.set_process(false);lightweight.set_physics_process(false)
	check(lightweight.hud==null and lightweight.actor_bars==null,"simulation backend creates no HUD or nameplate layer")
	check(lightweight.actors[1].visual.find_children("*","MeshInstance3D",true,false).is_empty(),"simulation backend keeps no character render meshes")
	var visible_actor=arena.spawn_actor(99,false,Vector3.ZERO,HeroCatalog3D.DEFAULT_HERO)
	var logical_actor=lightweight.actors[1]
	logical_actor.position=Vector3.ZERO
	for actor in [visible_actor,logical_actor]:
		actor.set_facing(0,true);actor.play_action("attack");actor.update_presentation(0);actor.animation_tree.advance(.12)
	check(visible_actor.weapon_position().distance_to(logical_actor.weapon_position())<.0001,"renderless backend preserves animated gameplay sockets")
	lightweight.effect("blizzard",1,-1,Vector3.ZERO)
	check(lightweight.effects.is_empty(),"simulation backend does not allocate cosmetic spell effects")
	lightweight.queue_free()
	await get_tree().process_frame
	print("Optimization 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
