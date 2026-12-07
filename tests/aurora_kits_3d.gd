extends Node

var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	for id in [1,42,-100]:arena.remove_actor(id)
	arena.clear_effects()
	var hero=arena.spawn_actor(1,false,Vector3.ZERO,"Aurora","boss",{"spec":spec,"choices":picks})
	hero.target_id=-1;hero.fury=100;hero.kit.proc_chance=0
	var boss=arena.actors[-1];boss.max_hp=10000;boss.reset_combat();boss.position=Vector3(0,0,-1)
	arena.phase="active"
	return hero

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("forge");arena.start_solo();arena.set_physics_process(false);arena.set_process(false)
	await get_tree().physics_frame
	var boss=arena.actors[-1]
	check(TalentTree3D.default_build("Aurora")=={"spec":"affliction","choices":[0,0,1]},"Aurora defaults to the user's Maldições / Transe / Sussurros selection")
	for spec in ["affliction","destruction"]:
		var expected=["aff_haunt","aff_corruption","aff_agony","aff_epidemic"] if spec=="affliction" else ["dest_bolt","dest_chaos","dest_veil","dest_cataclysm"]
		for combination in 8:
			var hero=fresh(spec,[combination&1,(combination>>1)&1,(combination>>2)&1])
			check(hero.skill_ids()==expected,spec+" keeps its approved four skills with talent combination "+str(combination))
			for id in expected:check(hero.animation_player.has_animation(id),id+" has its actual action animation")
	var hero=fresh("affliction")
	for index in 4:hero.cooldowns.clear();hero.cast("aff_corruption",-1)
	check(hero.kit.dots.size()==1 and hero.kit.dots[0].stacks==1,"Corruption refreshes without stacking")
	advance(hero,8.025)
	check(boss.hp==9973,"fractional carry gives the full periodic +15% talent over eight ticks")
	check(hero.kit.count("torment")==6,"periodic damage builds and caps Torment at six")
	hero=fresh("affliction",[1,1,0]);hero.cast("aff_agony",-1);advance(hero,6.05)
	var dot=hero.kit.dots[0];var age=dot.age
	hero.cooldowns.clear();hero.cast("aff_agony",-1)
	check(dot.age==age and dot.time==12,"refreshing Agony preserves its elapsed ramp")
	var ally=arena.spawn_actor(42,false,Vector3(1,0,0),"Aurora","boss",{"spec":"affliction","choices":[0,0,1]})
	ally.kit.add_dot("aff_corruption",-1,3,4)
	hero.kit.counters.torment=6;hero.cast("aff_epidemic",1);advance(hero,1.025)
	check(hero.kit.buffs.has("epidemic") and dot.time>11.9 and dot.age>age,"Epidemic refreshes owned Agony without resetting its ramp")
	check(ally.kit.dots[0].time==4,"Epidemic does not renew another Aurora's curses")
	check(hero.kit.count("torment")==6,"Epidemic preserves Torment")
	check(hero.kit.dot_interval(dot)==1,"Epidemic increases damage rather than tick frequency")
	var sample={"id":"aff_corruption","power":3,"time":12.0,"tick":0.0}
	var before=boss.hp;hero.kit.dot_hit(sample,boss);hero.kit.dot_hit(sample,boss)
	check(boss.hp==before-9,"Epidemia devastadora applies +50% damage with fractional carry")
	hero=fresh("affliction",[1,0,1]);hero.kit.proc_chance=1
	hero.cast("aff_corruption",-1);hero.cooldowns.aff_haunt=5.0
	hero.kit.dot_hit(hero.kit.dots[0],boss)
	check(hero.cooldowns.aff_haunt==0 and hero.ability("aff_haunt").cast==0,"Trance resets cooldown and enables one instant Haunt")
	check(hero.kit.buffs.haunt_proc==8 and hero.kit.buffs.trance_lock==3,"Trance has an eight-second charge and three-second trigger lock")
	hero.kit.counters.torment=6;var mana=hero.fury
	check(hero.cast("aff_haunt",-1).is_empty(),"the ready Trance is accepted through normal cast validation")
	check(hero.kit.cast_id.is_empty() and not hero.kit.buffs.has("haunt_proc"),"instant Haunt consumes its single Trance charge")
	check(hero.fury==mana-12 and hero.cooldowns.aff_haunt==6,"instant Haunt still pays Mana and starts its next normal cooldown")
	check(hero.kit.count("torment")==3,"Haunt consumes at most three Torments")
	advance(hero,.2)
	check(hero.kit.marks[-1].stacks==3 and is_equal_approx(hero.kit.dot_interval({"target":-1}),.625),"Haunt applies target-specific sixty-percent periodic haste")
	check(hero.kit.dot_interval({"target":-100})==1,"Haunt never accelerates an unmarked target")
	hero.kit.proc_chance=0;hero.kit.buffs.haunt_proc=8;hero.cooldowns.aff_haunt=0;hero.fury=0
	check(not hero.cast("aff_haunt",-1).is_empty() and hero.kit.buffs.has("haunt_proc"),"insufficient Mana cannot consume or exploit Trance")
	hero=fresh("affliction",[0,0,1]);hero.kit.proc_chance=1
	hero.cast("aff_corruption",-1);hero.cast("aff_haunt",-1);advance(hero,.2)
	hero.kit.dot_hit(hero.kit.dots[0],boss)
	check(hero.kit.cast_id=="aff_haunt" and hero.ability("aff_haunt").cast==.8,"a mid-cast proc does not collapse the current cast bar")
	advance(hero,.625)
	check(hero.kit.buffs.has("haunt_proc") and hero.cooldowns.aff_haunt==0,"a mid-cast proc survives the normal cast's completion")
	hero.cast("aff_haunt",-1)
	check(hero.kit.cast_id.is_empty() and not hero.kit.buffs.has("haunt_proc"),"the saved mid-cast proc makes the following Haunt instant")
	hero=fresh("affliction",[0,1,1])
	check(hero.ability("aff_haunt").cd==4 and hero.ability("aff_haunt").cast==.8,"Assédio reduces cooldown to four without changing cast time")
	hero.kit.add_dot("aff_corruption",-1,3,12);hero.kit.buffs.epidemic=8;hero.cooldowns.aff_haunt=5
	for index in 6:hero.kit.dot_hit(hero.kit.dots[0],boss)
	check(is_equal_approx(hero.cooldowns.aff_haunt,4.5),"Sussurros caps reductions to half a second per one-second window")
	hero.kit.buffs.haunt_proc=8
	var replica=arena.spawn_actor(42,false,Vector3(1,0,0),"Aurora")
	replica.apply_snapshot(hero.snapshot(),true)
	check(replica.kit.buffs.has("haunt_proc") and replica.kit.dots==hero.kit.dots and replica.cooldowns==hero.cooldowns,"snapshots reconstruct procs, fractional ticks and authoritative cooldowns")
	hero.reset_combat()
	check(hero.kit.buffs.is_empty() and hero.kit.dots.is_empty() and hero.kit.marks.is_empty(),"reset clears curses, haste and pending procs")
	hero=fresh("destruction")
	hero.kit.hit(boss,1)
	check(hero.kit.count("ruin")==0,"basic damage and arbitrary hits do not generate Ruin")
	hero.cast("dest_bolt",-1);hero.move_input=Vector2.RIGHT;advance(hero,.15);hero.move_input=Vector2.ZERO
	check(hero.kit.cast_id.is_empty() and not hero.cooldowns.has("dest_bolt"),"movement interrupts a normal unprotected Shadow Bolt")
	hero.cast("dest_veil",1);hero.cast("dest_bolt",-1);hero.move_input=Vector2.RIGHT;advance(hero,1.1);hero.move_input=Vector2.ZERO
	check(hero.kit.count("ruin")==1 and boss.hp==9979,"Veil permits a real moving Bolt and Ruin is awarded at impact")
	for index in 2:
		hero.cooldowns.dest_bolt=0;hero.cast("dest_bolt",-1);advance(hero,1.1)
	check(hero.kit.count("ruin")==3 and hero.ability("dest_bolt").cast==.6,"three Ruins do not make Shadow Bolt instant")
	hero.position=Vector3.ZERO
	var add=arena.spawn_actor(-100,true,Vector3(.8,0,-1),"Tiagolas","gladiator");add.max_hp=100;add.hp=100
	before=boss.hp;hero.cast("dest_chaos",-1);advance(hero,.85)
	check(hero.kit.count("ruin")==0 and boss.hp==before-67 and add.hp==33,"full-Ruin Chaos hits its actual area for the twenty-percent talent bonus")
	hero=fresh("destruction",[1,1,1])
	hero.cast("dest_veil",1)
	check(hero.guard_time==5 and hero.kit.buffs.void_walk==5,"Véu prolongado extends shield and movement casting to five seconds")
	hero.cast("dest_cataclysm",-1,boss.position);advance(hero,1.6)
	check(hero.kit.count("ruin")==3 and hero.kit.buffs.has("overflow_ruin"),"Cataclysm creates three Ruins and the eight-second preservation window")
	hero.cast("dest_chaos",-1);advance(hero,.8)
	check(hero.kit.count("ruin")==3 and not hero.kit.buffs.has("overflow_ruin"),"the first Chaos consumes the preservation effect instead of the Ruins")
	check(not hero.cast("dest_chaos",-1).is_empty(),"preserved Ruin does not bypass Chaos's six-second cooldown")
	advance(hero,6.1);hero.cast("dest_chaos",-1);advance(hero,.8)
	check(hero.kit.count("ruin")==0,"a second Chaos spends the preserved Ruins normally")
	hero=fresh("destruction")
	hero.cast("dest_cataclysm",-1,boss.position);advance(hero,1.6)
	check(boss.hp==9925 and hero.kit.count("ruin")==3,"Impacto increases Cataclysm damage to seventy-five and still grants Ruin")
	check(TalentTree3D.build_ability({"spec":"destruction","choices":[1,0,1]},"dest_bolt").cast==hero.ability("dest_bolt").cast,"menu preview uses the same talent cast-time calculation as combat")
	print("Aurora kits 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
