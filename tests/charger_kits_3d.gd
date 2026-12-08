extends Node

var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	for id in [1,42,43,44,-100,-101]:arena.remove_actor(id)
	arena.clear_effects();arena.threat.clear();arena.taunts.clear();arena.rules.marks.clear()
	var hero=arena.spawn_actor(1,false,Vector3.ZERO,"Charger","boss",{"spec":spec,"choices":picks})
	hero.target_id=-1
	var boss=arena.actors[-1];boss.kit=null;boss.max_hp=10000;boss.reset_combat();boss.position=Vector3(0,0,-1)
	arena.phase="active"
	return hero

func ally(id: int = 42):
	return arena.spawn_actor(id,false,Vector3(1,0,0),"Tiagolas")

func advance(hero,seconds: float) -> void:
	for index in ceili(seconds/.025):hero.server_tick(.025)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena)
	arena.select_arena("forge");arena.start_solo();arena.set_physics_process(false);arena.set_process(false)
	await get_tree().physics_frame
	var boss=arena.actors[-1]
	check(TalentTree3D.branches("Charger")==["protection","vengeance","holy"],"Charger exposes precisely the three approved versions")
	for spec in TalentTree3D.branches("Charger"):
		for mask in 8:
			var hero=fresh(spec,[mask&1,(mask>>1)&1,(mask>>2)&1])
			check(hero.kit.get_script()==preload("res://Scripts/3D/ChargerKit3D.gd") and hero.fury==2 and hero.kit.data().cap==5 and hero.kit.data().regen==0,spec+" combination "+str(mask)+" installs the server-owned five-point kit")
			for id in hero.skill_ids():
				check(hero.animation_player.has_animation(id) and preload("res://Scripts/3D/SkillIcons3D.gd").icon(id)!=null,id+" has an action and readable artwork")
			var expected_r=TalentTree3D.TREES[spec].alternate if (mask&4)!=0 else TalentTree3D.TREES[spec].skills[3]
			check(hero.skill_ids()[3]==expected_r,"the selected capstone installs its actual ultimate")
	var hero=fresh("protection");hero.fury=0
	arena.request_skill("prot_ground")
	check(arena.aiming_skill.is_empty() and hero.kit.fields.size()==1,"the production button casts marching Consagration immediately instead of opening a ground cursor")
	hero.kit.fields.clear()
	var enemy_a=arena.spawn_actor(-100,true,Vector3(.8,0,-1),"Tiagolas","gladiator")
	var enemy_b=arena.spawn_actor(-101,true,Vector3(1.6,0,-1),"Tiagolas","gladiator")
	hero.cast("prot_throw",-1);advance(hero,1.1)
	check(boss.hp==9988 and enemy_a.hp==enemy_a.max_hp-6 and enemy_b.hp==enemy_b.max_hp-6,"the shield genuinely travels through three distinct enemies for 12/6/6")
	check(hero.fury==1 and hero.kit.projectiles.is_empty(),"ricochets generate just one Holy Power and stop after three hits")
	hero=fresh("protection",[1,1,0]);hero.fury=0
	hero.cast("prot_throw",-1);advance(hero,.2)
	check(boss.hp==9982 and hero.fury==2,"an isolated focused shield deals eighteen damage and generates two points")
	for index in 3:hero.attack_time=0;hero.basic_attack();advance(hero,.2)
	check(hero.fury==3 and hero.kit.count("holy_basics")==0,"exactly three effective tank basics generate one point")
	hero=fresh("protection",[0,1,0]);hero.fury=5
	hero.cast("prot_ground",-1,Vector3(2,0,0))
	var friend=ally();friend.position=Vector3(2,0,0)
	check(hero.fury==5 and hero.kit.protection_for(friend)==.10,"fixed Consagration is free and Shelter protects allies inside it")
	hero.position=Vector3(2,0,0)
	check(hero.kit.damage_reduction()==.15,"standing inside Consagration activates fifteen-percent personal protection")
	hero.cast("prot_aegis",1);hero.fury=5;hero.cast("prot_sanctuary",1)
	arena.hit(boss,hero,100)
	check(hero.hp==152 and hero.shield==0 and hero.aux_shield==0,"Aegis, Consagration and Sanctuary use one maximum reduction, not stacked reductions")
	# 75 damage, with 32 personal + 15 auxiliary absorption, leaves 28 health loss.
	check(hero.max_hp-hero.hp==28,"personal and group shields absorb their distinct portions exactly once")
	hero.position=Vector3(7,0,0)
	check(hero.kit.protection_for(hero)==0 and hero.kit.protection_for(friend)==.25,"Sanctuary remains at its cast position rather than following Charger")
	hero=fresh("protection");hero.cast("prot_ground",-1)
	hero.position=Vector3(4,0,0);advance(hero,.05)
	check(hero.kit.fields[0].point==hero.position and hero.kit.damage_reduction()==.15,"Marching Consagration follows the live authoritative position")
	hero=fresh("protection",[1,1,1]);hero.fury=5
	hero.cast("prot_verdict",-1)
	check(boss.hp==9952 and hero.shield==24 and hero.fury==1,"Verdict converts half of actual damage to a personal shield and pays four points")
	check(arena.taunts[-1].time==3,"Verdict uses the approved three-second taunt")
	hero=fresh("vengeance");hero.shield=10
	arena.hit(boss,hero,20)
	check(hero.hp==170 and is_equal_approx(hero.kit.revenge(),6),"Revanche observes ten personal absorption plus ten health loss once")
	hero.kit.counters.revenge=0;hero.aux_shield=20
	hero.receive_damage(20)
	check(hero.kit.revenge()==0,"ally-provided auxiliary shields do not feed Revanche")
	hero.receive_damage(10,true)
	check(hero.kit.revenge()==0,"redirected guardian damage cannot feed Revanche or Debt")
	for index in 3:hero.receive_damage(1)
	check(is_equal_approx(hero.kit.revenge(),.9),"small hits retain fractional Revanche instead of rounding it away")
	hero.shield=200;hero.receive_damage(200)
	check(hero.kit.revenge()==45,"Martyr armor raises and enforces the forty-five-point cap")
	hero=fresh("vengeance",[1,1,0]);hero.receive_damage(20)
	check(hero.kit.revenge()==10,"Immediate Collection stores fifty percent with its normal thirty-point cap")
	hero=fresh("vengeance");hero.hp=80;hero.fury=5
	hero.cast("venge_judgement",1);hero.cast("venge_reckoning",-1)
	check(boss.hp==9881 and hero.hp==114 and hero.fury==0,"full Revanche powers an eighty-nine damage finisher without amplifying its thirty-four healing")
	check(hero.kit.revenge()==0 and not hero.kit.buffs.has("reckoning_bonus"),"the finisher consumes both its reserve and its single-use damage bonus")
	hero=fresh("vengeance",[1,1,0]);hero.fury=5;hero.hp=80;hero.kit.counters.revenge=20
	enemy_a=arena.spawn_actor(-100,true,Vector3(1,0,-1),"Tiagolas","gladiator")
	hero.cast("venge_reckoning",-1)
	check(boss.hp==9966 and enemy_a.hp==enemy_a.max_hp-10 and hero.hp==90,"splash deals thirty percent to other enemies and heals the owner once")
	hero=fresh("vengeance",[0,0,1]);hero.fury=5
	hero.cast("venge_debt",-1)
	check(hero.kit.debt_time==6 and hero.shield==15 and hero.kit.revenge()==0,"Debt starts its six-second contract without granting immediate Revanche")
	arena.hit(boss,hero,40);hero.receive_damage(10,true)
	check(hero.kit.debt_damage==20 and hero.kit.revenge()==12,"Debt and Revanche use eligible damage while excluding transfers")
	var copy=arena.spawn_actor(44,false,Vector3(4,0,0),"Charger")
	copy.apply_snapshot(hero.snapshot(),true)
	check(copy.build==hero.build and copy.kit.debt_target==-1 and copy.kit.debt_damage==20 and copy.kit.revenge()==12,"a snapshot reconstructs the complete Vengeance reserve and delayed target")
	advance(hero,6.05)
	check(boss.hp==9980 and hero.kit.debt_target==0 and arena.taunts[-1].time==3,"Debt detonates once and taunts after its full duration")
	hero=fresh("holy");hero.fury=0;hero.basic_attack();advance(hero,.2)
	check(hero.fury==0 and boss.hp==9996,"Arauto's ranged basic contributes damage without generating Holy Power")
	hero.hp=10
	for index in 3:hero.cooldowns.clear();hero.cast("holy_mend",1);advance(hero,.825)
	check(hero.hp==58 and hero.fury==3 and hero.kit.buffs.has("grace_proc"),"three effective Lights prepare one instant Grace and three points")
	arena.hud._process(0)
	check(arena.hud.skill_buttons[0].disabled and arena.hud.skill_buttons[0].cost_label.text.contains("Instantâneo"),"the ready Grace is highlighted without bypassing Light's remaining cooldown")
	hero.cooldowns.clear();hero.cast("holy_mend",1)
	check(hero.kit.cast_id.is_empty() and hero.hp==74 and hero.fury==4 and not hero.kit.buffs.has("grace_proc"),"the instant Light consumes one Grace and still starts its cooldown")
	hero=fresh("holy");hero.fury=0;hero.cast("holy_mend",1);advance(hero,.825)
	check(hero.fury==0 and hero.kit.count("grace")==0,"overhealing cannot build Holy Power or Grace")
	hero.hp=20;hero.cooldowns.clear();hero.cast("holy_mend",1);hero.move_input=Vector2.RIGHT;advance(hero,.1)
	check(hero.kit.cast_id.is_empty() and hero.hp==20,"the ordinary healer cast cancels on movement")
	hero=fresh("holy",[1,1,0]);hero.hp=20;hero.cast("holy_mend",1);hero.move_input=Vector2.RIGHT;advance(hero,.825);hero.move_input=Vector2.ZERO
	check(hero.hp==36 and hero.fury==3,"Marching Prayer keeps Light's cast time while allowing movement")
	hero=fresh("holy",[0,1,0]);friend=ally();friend.hp=30;hero.hp=20;hero.fury=0
	hero.cast("holy_beacon",42)
	check(friend.hp==38 and hero.fury==0 and hero.kit.farols[42]==15,"Farol applies its eight-point initial heal without generating resource")
	hero.cast("holy_mend",1);advance(hero,.825)
	check(hero.hp==36 and friend.hp==43 and hero.fury==1 and hero.kit.count("grace")==1,"single Farol repeats thirty percent without creating resources or extra Grace")
	hero.fury=5;friend.hp=30;hero.cast("holy_pulse",42)
	check(friend.hp==66 and hero.fury==2 and hero.kit.hots.size()==1,"Word of Glory gets the marked-target twenty-percent bonus and its chosen HoT")
	advance(hero,4.05)
	check(friend.hp==82 and hero.fury==2 and hero.kit.count("grace")==1,"Blessing heals exactly four pulses without charging resource or Grace")
	hero=fresh("holy");friend=ally();var friend_b=ally(43);friend.hp=30;friend_b.hp=30;hero.fury=0
	hero.cast("holy_beacon",42);hero.cooldowns.clear();hero.cast("holy_beacon",43)
	friend.hp=30;friend_b.hp=30;hero.cast("holy_mend",42);advance(hero,.825)
	check(friend.hp==48 and friend_b.hp==34 and hero.fury==1 and hero.kit.farols.size()==2,"Dual Farol uses fifteen-percent direct bonus and one twenty-percent copy")
	hero.kit.farols[42]=5;hero.kit.farols[43]=10;hero.cooldowns.clear();hero.cast("holy_beacon",1)
	check(not hero.kit.farols.has(42) and hero.kit.farols.has(43) and hero.kit.farols.has(1),"a third Farol replaces only the oldest active mark")
	friend.hp=30;friend_b.hp=30;hero.kit.add_hot("holy_afterglow",42,3);var resource=hero.fury
	advance(hero,1.025)
	check(friend.hp==33 and friend_b.hp==30 and hero.fury==resource,"periodic healing never produces Farol copies or resource")
	hero=fresh("holy");friend=ally();friend.hp=20;hero.hp=20;hero.fury=5
	boss.kit=preload("res://Scripts/3D/ClassKit3D.gd").new(boss)
	boss.kit.dots.append({"id":"poison_arrow","target":42,"power":4,"time":8.0,"tick":1.0,"dispellable":true})
	boss.kit.dots.append({"id":"aff_agony","target":42,"power":2,"time":8.0,"tick":1.0,"dispellable":false})
	arena.rules.marks[42]=6.0
	hero.kit.mark_farol(friend);hero.cast("holy_dawn",1);advance(hero,1.025)
	check(boss.kit.dots.size()==1 and boss.kit.dots[0].id=="aff_agony" and arena.rules.marks[42]==6,"Dawn removes one eligible hostile DoT without erasing arena mechanics or protected effects")
	check(hero.kit.hots.size()==2 and hero.kit.farols[42]>14.9 and hero.fury==1,"Lasting Dawn renews active Farols, applies separate HoTs and pays four points")
	hero=fresh("holy",[0,0,1]);hero.hp=10;hero.fury=5;friend=ally();friend.hp=30
	hero.kit.mark_farol(friend);hero.cast("holy_communion",1);advance(hero,4.05)
	check(hero.hp==58 and friend.hp==78 and hero.fury==1,"Communion performs exactly four raw twelve-point pulses, without Farol multiplication")
	check(hero.kit.cast_id.is_empty() and hero.kit.fields.is_empty() and hero.cooldowns.holy_communion<42,"natural channel completion never spends or commits a second ultimate")
	hero=fresh("holy",[0,0,1]);hero.hp=10;hero.fury=5;hero.cast("holy_communion",1);advance(hero,1.025)
	hero.move_input=Vector2.RIGHT;advance(hero,.1);hero.move_input=Vector2.ZERO
	check(hero.hp==22 and hero.kit.fields.is_empty() and hero.kit.cast_id.is_empty() and hero.fury==1,"movement cancels remaining Communion pulses without refunding its cost")
	hero.reset_combat()
	check(hero.kit.farols.is_empty() and hero.kit.hots.is_empty() and hero.kit.counters.is_empty() and hero.kit.debt_time==0,"round reset clears every transient Charger mechanic")
	check(not arena.select_build({"spec":"vengeance","choices":[0,0,0]}),"the new tank cannot be selected during active combat")
	print("Charger kits 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
