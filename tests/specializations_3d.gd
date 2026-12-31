extends Node

var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	if arena.actors.has(1):arena.remove_actor(1)
	var tree=TalentTree3D.TREES[spec]
	var hero=arena.spawn_actor(1,false,Vector3.ZERO,tree.hero,"boss",{"spec":spec,"choices":picks})
	hero.target_id=-1
	var boss=arena.actors[-1];boss.max_hp=10000;boss.reset_combat();boss.position=Vector3(0,0,-1)
	arena.phase="active"
	return hero

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("forge");arena.start_solo();arena.set_physics_process(false);arena.set_process(false)
	await get_tree().physics_frame
	check(TalentTree3D.TREES.size()==19,"the roster includes the four approved Samira and Rafaelton specializations")
	for hero in HeroCatalog3D.ORDER:check(TalentTree3D.branches(hero).size()==(3 if hero=="Charger" else 2),hero+" has its intended specialization choices")
	for spec in TalentTree3D.TREES:
		for alternate in 2:
			var hero=fresh(spec,[alternate,alternate,alternate])
			check(hero.kit!=null and hero.skill_ids().size()==4,spec+" installs its actual four-skill kit")
			for id in hero.skill_ids():
				hero.reset_combat();hero.fury=int(hero.kit.data().cap)
				hero.kit.pet_position=arena.actors[-1].position
				hero.kit.device_time=16
				if id=="aff_epidemic":hero.kit.add_dot("aff_corruption",-1,3,12)
				if id=="virt_encore":hero.kit.remember("virt_note",-1,16,7)
				if id=="blood_hemorrhage":hero.kit.add_bleed(-1)
				hero.hp=maxi(1,hero.max_hp-30)
				var skill=hero.ability(id)
				var target=1 if skill.mode=="ALLY" else -1
				check(hero.cast(id,target,arena.actors[-1].position).is_empty(),spec+" accepts "+id)
				check(hero.animation_player.has_animation(id),id+" has a skeletal action")
				advance(hero,float(skill.cast)+.05)
				check(hero.cooldowns.has(id),id+" commits and starts its real cooldown")
			advance(hero,1)
			var replica=arena.spawn_actor(42,false,Vector3.ZERO,hero.hero_id)
			replica.apply_snapshot(hero.snapshot(),true)
			check(replica.build==hero.build and replica.skill_ids()==hero.skill_ids(),spec+" replicates build, loadout and class kit")
			arena.remove_actor(42)
	check(not TalentTree3D.valid("Aurora",{"spec":"guardian","choices":[0,0,0]}),"cross-class tree injection is rejected")
	check(not TalentTree3D.valid("Aurora",{"spec":"affliction","choices":[0,0,9]}),"out-of-range talent choices are rejected")
	check(not TalentTree3D.valid("Aurora",{"spec":"affliction","choices":[0.0,0,0]}),"non-integer talent injection is rejected")
	print("Specialization 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
