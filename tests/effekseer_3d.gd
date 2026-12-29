extends Node

var failures := 0
var native := false
var output := ""
var arena: Node3D
var render_metrics: Dictionary = {}

func check(condition: bool, message: String) -> void:
	if condition:print("PASS: "+message)
	else:failures+=1;push_error("FAIL: "+message)

func frames(count_: int = 3) -> void:
	for index in count_:await get_tree().process_frame

func _ready() -> void:
	native=EffekseerVFX3D.available()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--output="):output=arg.trim_prefix("--output=")
	var resources=DirAccess.get_files_at("res://Art3D/Spells/Effekseer")
	var count_=0
	for file in resources:
		if not file.ends_with(".efkefc"):continue
		var effect=load("res://Art3D/Spells/Effekseer/"+file)
		check(effect is EffekseerEffect and effect.data_bytes.size()>0,"Effect imports: "+file)
		check(not effect.subresources.is_empty() and effect.subresources.values().all(func(value):return value is Texture2D),"Texture dependencies resolve: "+file)
		count_+=1
	check(count_==126,"All 42 compositions have three imported quality variants")
	for id in TalentTree3D.SKILLS:
		if id in ["pack_bite","pack_pounce"]:continue # Actual wolf contact emits pack_impact.
		check(not EffekseerVFX3D.event_asset(id).is_empty(),"Specialization effect route: "+id)
	check(EffekseerVFX3D.event_asset("impact","Gandalfalo","storm")=="storm_hit","Thunder impacts retain the selected specialization")
	check(EffekseerVFX3D.event_asset("impact","Tiagolas","blood")=="blood_hit","Bleed impacts retain the selected specialization")
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.start_solo()
	arena.set_physics_process(false)
	arena.encounter.set_process(false)
	arena.encounter.set_physics_process(false)
	var boss=arena.actors[-1]
	boss.hp=100000;boss.max_hp=100000
	for index in HeroCatalog3D.ORDER.size():
		var hero=HeroCatalog3D.ORDER[index]
		var actor=arena.actors[1] if index==0 else arena.spawn_actor(index+2,false,Vector3((index%4-1)*1.6,0,2+index/4*1.8),hero,"boss",TalentTree3D.default_build(hero))
		actor.set_physics_process(false)
		actor.arena.effect("impact",actor.actor_id,-1)
		check(actor.alive(),"Presentation initializes with "+hero)
	await frames(8)
	if native:
		check(EffekseerVFX3D.active_emitters>0,"Game events start native emitters")
		var mage=arena.spawn_actor(30,false,Vector3(-2,0,2),"Gandalfalo","boss",TalentTree3D.default_build("Gandalfalo"))
		mage.set_physics_process(false)
		mage.kit.fields.append({"id":"blizzard","point":Vector3(0,0,0),"radius":2.2,"time":6.0,"power":8,"tick":1.0})
		mage.play_pose("prepare_frost_lance",2)
		var aurora=arena.spawn_actor(31,false,Vector3(2,0,2),"Aurora","boss",TalentTree3D.default_build("Aurora"))
		aurora.set_physics_process(false)
		aurora.kit.dots.append({"id":"aff_corruption","target":-1,"time":8.0,"tick":1.0,"power":4})
		aurora.kit.dots.append({"id":"aff_agony","target":-1,"time":8.0,"tick":1.0,"power":4})
		var hp_before=boss.hp
		await get_tree().create_timer(.2).timeout
		var status=boss.get_node_or_null("ActorStatusVFX3D")
		# Script-created nodes have generated names; find the component by script.
		for child in boss.get_children():
			if child.get_script()==preload("res://Scripts/3D/ActorStatusVFX3D.gd"):status=child
		check(status!=null and status.marks.has("corruption"),"Replicated active DoT creates a persistent effect on its target")
		aurora.kit.buffs.epidemic=4.0
		await get_tree().create_timer(.2).timeout
		check(status.empowered.has("corruption") and status.empowered.has("agony"),"Epidemic empowers the caster's replicated DoT visuals")
		check(status.marks.corruption.scale.is_equal_approx(status.marks.agony.scale),"Empowered DoTs pulse together rather than independently")
		aurora.kit.dots.clear()
		await get_tree().create_timer(.2).timeout
		check(status.marks.is_empty(),"Removing the DoT also removes its native effect")
		check(boss.hp==hp_before,"Native flight, fields and status effects never apply damage")
		for kind in ["arrow","frost_lance","haunt"]:
			var projectile=preload("res://Scripts/3D/ProjectileFX3D.gd").new()
			projectile.arena=arena;projectile.source_id=1;projectile.target_id=-1
			projectile.kind=kind;projectile.duration=1.0;projectile.token=arena.round_id
			projectile.position=arena.actors[1].weapon_position()
			arena.add_child(projectile);projectile.set_process(false)
			for step in 6:projectile._process(.05)
			var trail=projectile.ribbon_trail
			check(trail!=null and trail.visible and trail.mesh.get_surface_count()==1,"Continuous visible trail follows "+kind)
			var mesh_id=trail.mesh.get_rid()
			projectile._process(.05)
			check(trail.mesh.get_rid()==mesh_id,"Projectile trail reuses one GPU surface: "+kind)
			if not output.is_empty():
				DirAccess.make_dir_recursive_absolute(output)
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png(output.path_join("trail-%s-%s.png" % [kind,preload("res://Scripts/3D/RenderQuality3D.gd").current]))
			projectile._process(1.0)
			check(trail.fading and trail.get_parent()==arena,"Impact detaches the fading trail: "+kind)
		await get_tree().create_timer(.25).timeout
		for spec in TalentTree3D.TREES:
			var tree=TalentTree3D.TREES[spec]
			var build={"spec":spec,"choices":[0,0,0]}
			var caster=arena.spawn_actor(40,false,Vector3(-2,0,2),tree.hero,"boss",build)
			caster.set_physics_process(false)
			for id in tree.skills:
				arena.visual_effect(id,40,-1,Vector3(0,0,-1),arena.round_id)
				caster.kit.fields.append({"id":id,"point":Vector3(0,0,-1),"radius":1.5,"time":5.0,"power":0,"tick":1.0})
			if caster.animation_player.has_animation("prepare_"+tree.skills[0]):caster.play_pose("prepare_"+tree.skills[0],1)
			else:caster.play_action(tree.skills[0])
			await frames(3)
			check(caster.alive(),"Native cast, skill and field presentation: "+spec)
			arena.clear_effects();arena.remove_actor(40)
			await frames(2)
		for index in 25:arena.effect("ice_critical",1,-1)
		await frames(3)
		var flash_fx=preload("res://Scripts/3D/SkillFX3D.gd")
		check(flash_fx.active_flash_lights<=flash_fx.FLASH_LIMITS[preload("res://Scripts/3D/RenderQuality3D.gd").current],"Impact lights respect their independent quality budget")
		var holder=Node3D.new();add_child(holder)
		for index in 90:EffekseerVFX3D.attach(holder,"frost_cast",true,.5,index%2==0)
		await frames(4)
		check(EffekseerVFX3D.active_emitters<=EffekseerVFX3D.BUDGETS[preload("res://Scripts/3D/RenderQuality3D.gd").current],"Concurrent native emitters respect the quality budget")
		holder.queue_free()
		await frames(3)
		var system=Engine.get_singleton("EffekseerSystem")
		render_metrics={"instances":system.get_total_instance_count(),"draw_calls":system.get_total_draw_call_count(),"vertices":system.get_total_draw_vertex_count(),"quality":preload("res://Scripts/3D/RenderQuality3D.gd").current}
		check(render_metrics.instances>0 and render_metrics.draw_calls>0,"Native effects generate actual rendered geometry in the arena")
		if not output.is_empty():
			DirAccess.make_dir_recursive_absolute(output)
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png(output.path_join("combat-%s.png" % render_metrics.quality))
			var report=FileAccess.open(output.path_join("combat-%s.json" % render_metrics.quality),FileAccess.WRITE)
			report.store_string(JSON.stringify(render_metrics,"  "))
	else:
		check(EffekseerVFX3D.active_emitters==0,"Headless servers retain gameplay without cosmetic native emitters")
	arena.queue_free()
	await frames(4)
	check(EffekseerVFX3D.active_emitters==0,"Leaving the arena releases every native emitter reservation")
	check(preload("res://Scripts/3D/SkillFX3D.gd").active_flash_lights==0,"Leaving the arena releases every impact light reservation")
	print("Effekseer 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
