extends Node

var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	arena.clear_effects();arena.threat.clear();arena.taunts.clear()
	for id in [1,42,-100,-101]:arena.remove_actor(id)
	var hero=arena.spawn_actor(1,false,Vector3.ZERO,TalentTree3D.TREES[spec].hero,"boss",{"spec":spec,"choices":picks})
	hero.target_id=-1;hero.fury=int(hero.kit.data().cap)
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
	var hero=fresh("affliction")
	for index in 4:hero.cooldowns.clear();hero.cast("aff_corruption",-1)
	check(hero.kit.dots.size()==1 and hero.kit.dots[0].stacks==3,"Affliction refreshes its own Corruption up to three layers")
	advance(hero,1.025)
	check(boss.hp==9994 and hero.kit.count("torment")==1,"stacked Corruption ticks for six and generates Torment")
	check(preload("res://Scripts/3D/DotStatus3D.gd").for_actor(boss)[0].stacks==3,"DoT presentation carries the actual layer count")
	hero.kit.counters.torment=6
	hero.cast("aff_epidemic",-1);advance(hero,1.05)
	check(hero.kit.buffs.has("epidemic") and hero.kit.dot_interval()==.5,"Epidemic doubles periodic tick frequency even against a single boss")
	check(hero.kit.count("torment")==0 and hero.kit.dots[0].time>10,"Epidemic consumes Torment and prolongs existing curses")
	hero=fresh("affliction",[1,1,1])
	hero.kit.add_dot("aff_corruption",-1,2,8)
	var ally=arena.spawn_actor(42,false,Vector3(1,0,0),"Aurora","boss",{"spec":"affliction","choices":[0,0,0]})
	ally.kit.add_dot("aff_corruption",-1,2,8)
	hero.cast("aff_reap",-1);advance(hero,1.05)
	check(hero.kit.dots.is_empty() and ally.kit.dots.size()==1,"Colheita consumes only the caster's curses")
	hero=fresh("destruction",[1,0,0])
	hero.cast("dest_bolt",-1);hero.move_input=Vector2.RIGHT;advance(hero,.9);hero.move_input=Vector2.ZERO
	check(boss.hp==9980 and hero.kit.dots.is_empty(),"Destruction can cast direct Shadow Bolt while moving without adding DoTs")
	for index in 2:hero.kit.hit(boss,1)
	check(hero.kit.count("ruin")==3 and hero.ability("dest_bolt").cast==0,"three Ruins enable the next instant Shadow Bolt")
	hero.cooldowns.clear();hero.cast("dest_bolt",-1)
	check(hero.kit.cast_id.is_empty() and hero.kit.count("ruin")==0,"empowered Bolt consumes Ruin at release")
	hero=fresh("guardian")
	check(hero.max_hp==195,"Guardian receives its tank health profile")
	arena.hit(boss,hero,100)
	check(hero.hp==115,"Guardian's physical mitigation reduces incoming damage by twenty percent")
	hero.reset_combat();hero.fury=100;hero.cast("guard_block",1)
	arena.hit(boss,hero,10)
	check(hero.hp==195 and hero.shield==24 and hero.kit.count("blocks")==1,"personal absorption builds a Shield Block charge")
	hero.kit.counters.blocks=3
	hero.cast("guard_bash",-1)
	check(boss.hp==9964 and hero.kit.count("blocks")==0,"Shield Bash consumes three Blocks for thirty-six damage")
	ally=arena.spawn_actor(42,false,Vector3(0,0,-.8),"Tiagolas")
	arena.add_threat(ally,boss,1000)
	check(arena.pick_target(boss,arena.living_players())==ally,"damage can draw the enemy's attention")
	hero.cast("guard_taunt",-1)
	check(arena.pick_target(boss,arena.living_players())==hero,"taunt forces the tank as target despite another player's threat")
	arena.encounter.begin_cast("rupture",boss,ally)
	var locked=arena.encounter.point
	arena.taunt(hero,boss,5)
	check(arena.encounter.point==locked,"taunting preserves the already warned spell position")
	hero=fresh("guardian",[0,1,0]);hero.cast("guard_block",1)
	ally=arena.spawn_actor(42,false,Vector3(1,0,0),"Tiagolas")
	arena.hit(boss,ally,40)
	check(ally.hp==110 and hero.shield==24,"Interposition redirects one quarter of nearby ally damage into the tank's shield")
	hero=fresh("protection");hero.fury=0
	hero.cast("prot_throw",-1);advance(hero,.2)
	check(hero.fury==1 and boss.hp==9986,"Protection generates Holy Power by throwing its shield")
	hero.fury=5;hero.cast("prot_aegis",1);arena.hit(boss,hero,10)
	check(hero.fury==4 and hero.shield>0,"the first Aegis absorption returns one Holy Power")
	hero=fresh("holy");hero.hp=60;hero.fury=0
	hero.cast("holy_mend",1);advance(hero,.85)
	check(hero.hp>60 and hero.fury==1,"effective healing builds Holy Power without a Mana cost")
	ally=arena.spawn_actor(42,false,Vector3(1,0,0),"Tiagolas");ally.hp=70
	hero.cast("holy_beacon",42);hero.cooldowns.clear();hero.hp=60
	hero.cast("holy_mend",1);advance(hero,.85)
	check(ally.hp>70,"Farol mirrors healing into the marked ally")
	hero=fresh("holy",[1,1,1]);hero.hp=30;hero.fury=5
	hero.cast("holy_communion",1);advance(hero,1.05)
	check(hero.hp>30 and boss.hp==10000,"Communion heals allies without damaging enemies")
	hero.move_input=Vector2.RIGHT;advance(hero,.1)
	check(hero.kit.fields.is_empty(),"moving cancels the remaining Communion pulses")
	hero=fresh("duelist");hero.basic_attack();advance(hero,.35)
	check(boss.hp==9988 and hero.kit.count("cadence")==1,"Duelist basics alternate both weapons and grant Cadence")
	hero.kit.counters.cadence=3;hero.cast("duel_cross",-1)
	check(hero.kit.count("cadence")==1 and boss.hp==9952,"perfect Cross preserves one Cadence and deals direct burst")
	hero=fresh("blood")
	for index in 3:hero.cooldowns.clear();hero.cast("blood_rend",-1)
	check(hero.kit.dots.size()==1 and hero.kit.dots[0].stacks==4-1,"Hemorrhage applies owned stacking bleeds")
	var before=boss.hp
	hero.cast("blood_hemorrhage",-1)
	check(boss.hp==before-48 and hero.kit.dots.is_empty(),"Hemorrhage consumes all remaining bleed damage immediately")
	hero=fresh("precision")
	for index in 3:hero.attack_time=0;hero.basic_attack();advance(hero,.2)
	check(hero.kit.count("aim")==3 and hero.ability("marks_aim").cast==0,"stationary shots build three Aim and enable instant Aimed Shot")
	hero.cast("marks_aim",-1)
	check(hero.kit.cast_id.is_empty() and hero.kit.count("aim")==0,"Aimed Shot spends Aim at release")
	hero=fresh("pack");advance(hero,.5)
	check(boss.hp<10000 and hero.kit.count("bond")>0,"wolf approaches the selected target, attacks and generates Bond")
	hero.kit.counters.bond=5;hero.cast("pack_bite",-1)
	check(hero.kit.count("bond")==0,"Coordinated Bite spends Bond through the normal command path")
	hero.hp=60;hero.kit.counters.bond=3;hero.cast("pack_recall",1)
	check(hero.kit.pet_recall==3 and hero.shield==18 and hero.hp==75,"Recall converts three Bond into protection and its chosen healing talent")
	hero=fresh("storm")
	for index in 4:hero.cooldowns.clear();hero.cast("storm_bolt",-1);advance(hero,.85)
	check(hero.kit.count("charge")==4 and hero.kit.crystals==0,"Thunder builds electrical Charge independently from Frost crystals")
	before=boss.hp;hero.cast("storm_chain",-1);advance(hero,.15)
	check(boss.hp==before-30 and hero.kit.count("charge")==0,"Chain Lightning consumes four Charge for thirty damage against its first target")
	hero=fresh("frost",[1,0,0]);hero.kit.crystals=3;hero.kit.crystal_time=10
	hero.cast("ice_shatter",-1)
	check(boss.hp==9908 and hero.kit.crystals==2,"Frost storage preserves a crystal before the guaranteed critical replenishes another")
	hero=fresh("artillery");hero.kit.counters.heat=100;hero.fury=100
	hero.cast("art_grenade",-1,boss.position)
	check(boss.hp==9960 and hero.kit.count("heat")==0,"Artillery grenade consumes Heat to amplify its explosion")
	hero.kit.counters.heat=60;hero.fury=20;hero.cast("art_vent",1)
	check(hero.kit.count("heat")==0 and hero.fury==50,"thermal recycling converts removed Heat into Pressure")
	hero=fresh("mechanist");hero.cast("mech_turret",-1,Vector3.ZERO);advance(hero,.5)
	check(hero.kit.device_time>15 and boss.hp<10000,"Mechanist turret fires independently from the player's basics")
	hero.kit.device_time=2;hero.fury=100;hero.cast("mech_repair",1);advance(hero,.55)
	check(hero.kit.device_time>7,"Repair extends the existing turret rather than creating duplicates")
	check(not arena.select_build({"spec":"artillery","choices":[0,0,0]}),"active combat locks local specialization changes")
	check(not arena.apply_build(1,{"spec":"artillery","choices":[0,0,0]}),"active combat locks authoritative specialization changes")
	hero.reset_combat()
	check(hero.kit.device_time==0 and hero.kit.counters.is_empty(),"round reset clears devices, counters and temporary mechanics")
	print("Specialization mechanics 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
