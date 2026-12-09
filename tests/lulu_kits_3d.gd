extends Node

var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	for id in [1,42,-100,-101,-102]:arena.remove_actor(id)
	arena.clear_effects();arena.threat.clear();arena.taunts.clear()
	var hero=arena.spawn_actor(1,false,Vector3.ZERO,"Lulu","boss",{"spec":spec,"choices":picks})
	hero.target_id=-1
	var boss=arena.actors[-1];boss.kit=null;boss.max_hp=10000;boss.reset_combat();boss.position=Vector3(0,0,-1)
	arena.phase="active"
	return hero

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func noncritical(hero) -> void:
	# Select a deterministic noncritical next roll without changing production odds.
	hero.kit.rng.seed=1234
	for index in 50:
		var state=hero.kit.rng.state
		if hero.kit.rng.randf()>=.2:hero.kit.rng.state=state;return

func finish_command(hero) -> void:
	for index in 320:
		if hero.kit.command_targets.is_empty():return
		hero.server_tick(.025)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("forge");arena.start_solo();arena.set_physics_process(false);arena.set_process(false)
	await get_tree().physics_frame
	var boss=arena.actors[-1]
	check(TalentTree3D.branches("Lulu")==["precision","pack"],"Lulu exposes exactly Precision and Pack")
	for spec in TalentTree3D.branches("Lulu"):
		for mask in 8:
			var hero=fresh(spec,[mask&1,(mask>>1)&1,(mask>>2)&1])
			check(hero.kit.get_script()==preload("res://Scripts/3D/LuluKit3D.gd") and hero.fury==100 and hero.kit.data().regen==8,spec+" build "+str(mask)+" installs the approved Focus kit")
			for id in hero.skill_ids():check(hero.animation_player.has_animation(id) and preload("res://Scripts/3D/SkillIcons3D.gd").icon(id)!=null,id+" has an animation and icon")
			check(hero.skill_ids()[3]==(TalentTree3D.TREES[spec].skills[3] if (mask&4)==0 else TalentTree3D.TREES[spec].alternate),"the third talent tier installs the matching ultimate")
	var hero=fresh("precision")
	for index in 3:hero.attack_time=0;hero.basic_attack();advance(hero,.2)
	check(hero.kit.count("aim")==3 and hero.kit.aim_time>7.9 and hero.ability("marks_aim").cast==0,"three stationary effective basics grant eight-second Aim and the instant talent")
	noncritical(hero);hero.cast("marks_aim",-1)
	check(hero.fury==80 and hero.kit.count("aim")==0 and hero.cooldowns.marks_aim==4,"instant Aimed Shot pays once and spends all Aim at release")
	var before=boss.hp;advance(hero,.2)
	check(boss.hp==before-48,"Aimed Shot deals the approved 24 plus eight per charge")
	hero.kit.counters.aim=3;hero.kit.aim_time=8
	hero.move_input=Vector2.RIGHT;advance(hero,.025)
	check(hero.kit.count("aim")==0 and hero.kit.aim_time==0,"walking clears Aim without a lingering movement grace window")
	hero=fresh("precision");hero.move_input=Vector2.RIGHT;hero.basic_attack();hero.move_input=Vector2.ZERO;advance(hero,.2)
	check(hero.kit.count("aim")==0,"a basic released while walking cannot create Aim by stopping before impact")
	hero.kit.counters.aim=2;hero.kit.aim_time=.1;advance(hero,.125)
	check(hero.kit.count("aim")==0,"Aim expires without an effective refresh")
	hero=fresh("precision",[1,0,0]);hero.kit.counters.aim=3;hero.kit.aim_time=8
	hero.cast("marks_aim",-1);advance(hero,.4);hero.move_input=Vector2.RIGHT;advance(hero,.1)
	check(hero.kit.cast_id.is_empty() and not hero.cooldowns.has("marks_aim") and hero.fury==100,"walking cancels a prepared critical cast without paying or starting its cooldown")
	hero=fresh("precision",[1,0,0]);hero.kit.counters.aim=3;hero.kit.aim_time=8
	hero.cast("marks_aim",-1);advance(hero,1.3)
	check(boss.hp==9904 and hero.kit.last_critical,"three-charge Lethal Aim guarantees exactly ninety-six damage")
	hero.kit.counters.aim=3;hero.kit.aim_time=8;noncritical(hero)
	hero.cast("marks_deadeye",-1);advance(hero,1.5)
	check(boss.hp==9814 and not hero.kit.last_critical and hero.kit.count("aim")==0,"Eagle Eye spends Aim for ninety damage without inheriting Aimed Shot's guaranteed critical")
	hero=fresh("precision");hero.fury=0;hero.kit.counters.aim=2;hero.kit.aim_time=1
	var point=hero.position;hero.cast("marks_disengage",1)
	check(is_equal_approx(hero.position.distance_to(point),2) and hero.kit.count("aim")==3 and hero.kit.aim_time==8 and hero.fury==0,"Calculated Retreat moves two metres, preserves/adds Aim and remains free")
	hero=fresh("precision",[0,1,0]);hero.fury=10;hero.kit.counters.aim=3;hero.kit.aim_time=8
	hero.cast("marks_disengage",1)
	check(hero.fury==35 and hero.cooldowns.marks_disengage==10 and hero.kit.count("aim")==0,"Tactical Reload restores twenty-five Focus with the approved ten-second cooldown")
	hero=fresh("precision");var e1=arena.spawn_actor(-100,true,Vector3(0,0,-2),"Tiagolas","gladiator")
	var e2=arena.spawn_actor(-101,true,Vector3(0,0,-3),"Tiagolas","gladiator")
	var outside=arena.spawn_actor(-102,true,Vector3(2,0,-2),"Tiagolas","gladiator")
	hero.cast("marks_pierce",-1)
	check(hero.kit.projectiles.size()==3 and hero.kit.projectiles.all(func(p):return p.power==18),"Piercing Arrow launches eighteen damage at three aligned distinct enemies")
	advance(hero,.5)
	check(e1.hp<e1.max_hp and e2.hp<e2.max_hp and outside.hp==outside.max_hp,"the piercing line excludes enemies outside its lane")
	hero=fresh("precision",[1,0,1]);hero.kit.counters.aim=3;hero.kit.aim_time=8
	hero.cast("marks_rain",-1,boss.position);advance(hero,7.2)
	check(boss.hp==9940 and hero.kit.fields.is_empty() and hero.kit.count("aim")==3,"Arrow Rain delivers six noncritical ten-damage salvos and never consumes Aim")
	hero=fresh("precision");hero.kit.rng.seed=72642
	var criticals=0
	for index in 200:hero.kit.hit(boss,1);criticals+=int(hero.kit.last_critical)
	check(criticals>20 and criticals<65,"seeded normal Precision hits include both ordinary and double-damage critical rolls")
	hero=fresh("pack",[1,1,0]);hero.kit.pet_position=Vector3(0,0,-.2);hero.kit.pet_tick=100
	check(hero.max_hp==110 and hero.kit.data().damage==5,"Pack has the separate one-hundred-ten-health archer profile")
	hero.kit.wolf_hit(boss,4);check(boss.hp==9996,"an unmarked ordinary wolf bite deals four damage")
	hero.cast("pack_mark",-1);hero.kit.wolf_hit(boss,4)
	check(boss.hp==9983 and hero.kit.marks.size()==1,"the mark's eight damage is separate from the wolf-only twenty-percent bonus")
	hero.cast("pack_hunt",1);hero.kit.wolf_hit(boss,4)
	check(boss.hp==9977 and is_equal_approx(hero.kit.data().interval,1.15/1.3),"Hunt multiplies the wolf's marked damage and increases archer speed by thirty percent")
	hero.kit.counters.bond=0;hero.kit.bond_time=0;hero.kit.pet_recall=99
	hero.basic_attack();advance(hero,.2)
	check(hero.kit.count("bond")==0,"archer basics never generate Bond, including during Hunt")
	hero=fresh("pack");hero.kit.pet_position=Vector3(0,0,-.2)
	hero.cast("pack_mark",-1);advance(hero,.9)
	check(hero.kit.count("bond")==1 and hero.kit.bond_time>7,"fast marked bites respect the global one-Bond-per-second gate")
	hero.kit.pet_recall=99;advance(hero,8.1)
	check(hero.kit.count("bond")==0 and hero.kit.bond_time==0,"Bond expires after eight seconds without generation")
	hero=fresh("pack");boss.position=Vector3(0,0,-6);hero.kit.counters.bond=5;hero.kit.bond_time=8
	hero.cast("pack_bite",-1)
	check(hero.fury==80 and boss.hp==10000 and hero.kit.count("bond")==5 and hero.kit.command_targets==[-1],"a remote Bite pays once but waits for physical wolf travel before consuming Bond")
	check(not hero.cast("pack_bite",-1).is_empty(),"duplicate wolf commands cannot stack")
	finish_command(hero)
	check(hero.kit.command_targets.is_empty() and hero.kit.count("bond")==0 and boss.hp==9949,"the wolf reaches the prey and consumes five Bond for the synchronized fifty-one-damage bite")
	hero=fresh("pack",[1,1,0]);hero.hp=60;hero.shield=100;hero.kit.counters.bond=3;hero.kit.bond_time=8
	hero.cast("pack_recall",1)
	check(hero.shield==20 and hero.guard_time==4 and hero.hp==75 and hero.kit.pet_recall==3 and hero.kit.count("bond")==0,"Recall replaces the personal shield with eight plus four per Bond and heals five per charge")
	arena.hit(boss,hero,10)
	check(hero.shield==11 and hero.hp==75,"the nearby Guardian Companion provides exactly ten-percent mitigation")
	hero=fresh("pack");hero.kit.counters.bond=4;hero.kit.bond_time=1;hero.cooldowns.pack_bite=5
	hero.cast("pack_hunt",1)
	check(hero.kit.count("bond")==5 and hero.kit.bond_time==8 and hero.cooldowns.pack_bite==0 and hero.fury==65,"Alpha Leadership grants three capped Bond and resets Bite once without making it free")
	hero=fresh("pack",[0,0,1]);hero.kit.pet_position=Vector3(0,0,-.2);hero.kit.counters.bond=5;hero.kit.bond_time=8
	e1=arena.spawn_actor(-100,true,Vector3(.8,0,-1.5),"Tiagolas","gladiator")
	e2=arena.spawn_actor(-101,true,Vector3(-.8,0,-1.5),"Tiagolas","gladiator")
	hero.cast("pack_pounce",-1);finish_command(hero)
	check(boss.hp==9978 and e1.hp==e1.max_hp-22 and e2.hp==e2.max_hp-22 and hero.kit.marks.size()==3,"Pack Pounce physically visits three distinct enemies for twenty-two damage and marks each")
	check(hero.kit.count("bond")==5 and not hero.kit.buffs.has("hunt") and hero.cooldowns.pack_pounce>30,"Pounce does not spend Bond, trigger Hunt or use the old thirty-second cooldown")
	hero=fresh("pack");boss.position=Vector3(0,0,-6);hero.kit.counters.bond=4;hero.kit.bond_time=8;hero.cast("pack_bite",-1)
	var state=hero.kit.pack();var other=arena.spawn_actor(42,false,Vector3(1,0,0),"Lulu","boss",hero.build)
	other.kit.unpack(state)
	check(other.kit.command_targets==[-1] and other.kit.command_id=="pack_bite" and other.kit.count("bond")==4 and other.kit.bond_time==8,"snapshots preserve a pending travelling command and its unspent Bond")
	hero.cast("pack_recall",1)
	check(hero.kit.command_targets.is_empty() and hero.shield==24,"Recall cancels a pending attack and spends its reserve on defense")
	hero=fresh("pack");hero.position=Vector3(6,0,2);hero.kit.pet_position=Vector3(1,0,0);boss.position=Vector3(6,0,0)
	hero.cast("pack_bite",-1)
	var crossed=false
	for index in 250:
		var old: Vector3=hero.kit.pet_position;hero.server_tick(.025)
		if not arena.path_clear(Vector2(old.x,old.z),Vector2(hero.kit.pet_position.x,hero.kit.pet_position.z),ArenaCatalog3D.obstacles("forge")):crossed=true
		if hero.kit.command_targets.is_empty():break
	check(not crossed and hero.kit.command_targets.is_empty() and boss.hp<10000,"the real wolf route goes around the arena pillar before its bite")
	hero.kit.counters.bond=5;hero.kit.bond_time=8;hero.receive_damage(999)
	check(hero.kit.count("bond")==0 and hero.kit.command_targets.is_empty() and hero.kit.marks.is_empty(),"death clears wolf commands, marks and resource state")
	check(not arena.select_build({"spec":"precision","choices":[1,1,1]}),"a new Lulu tree cannot be selected during an active round")
	print("Lulu kits 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
