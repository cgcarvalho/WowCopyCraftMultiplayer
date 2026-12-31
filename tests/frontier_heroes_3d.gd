extends Node
var arena
var failures=0

func check(value: bool,title: String) -> void:
	if value:print("PASS: "+title)
	else:failures+=1;push_error("FAIL: "+title)

func fresh(spec: String,picks: Array = [0,0,0]):
	for id in [1,42]:
		if arena.actors.has(id):arena.remove_actor(id)
	var tree=TalentTree3D.TREES[spec]
	var actor=arena.spawn_actor(1,false,Vector3.ZERO,tree.hero,"boss",{"spec":spec,"choices":picks});actor.target_id=-1
	var boss=arena.actors[-1];boss.max_hp=10000;boss.reset_combat();boss.position=Vector3(0,0,-1);arena.phase="active"
	return actor

func advance(seconds: float) -> void:
	for index in ceili(seconds/.025):
		for actor in arena.actors.values():actor.server_tick(.025)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate();add_child(arena);arena.select_arena("forge");arena.start_solo()
	arena.set_physics_process(false);arena.set_process(false);await get_tree().physics_frame
	for spec in ["raider","jarl","virtuoso","maestro"]:
		for mask in 8:
			var picks=[mask&1,(mask>>1)&1,(mask>>2)&1];var hero=fresh(spec,picks)
			check(hero.skill_ids()==TalentTree3D.skills(hero.build) and hero.max_hp==TalentTree3D.TREES[spec].stats.hp,spec+" loadout "+str(mask)+" installs its actual stats and skills")
			check(HeroCatalog3D.has_deformation_rig(hero.skeleton),spec+" has calibrated neck, clavicles, wrists and twist controls")
			for id in hero.skill_ids():check(hero.animation_player.has_animation(id) and preload("res://Scripts/3D/SkillIcons3D.gd").icon(id)!=null,id+" has animation and artwork")
	var hero=fresh("raider");var boss=arena.actors[-1]
	check(hero.cast("raider_cut",-1).is_empty(),"Talho accepts a live melee target")
	advance(.3);check(boss.hp==9984 and hero.fury==12 and hero.kit.wound_stacks(-1)==1,"Talho resolves its cast once and generates Valor and one owned wound")
	for index in 4:hero.kit.wound(-1)
	check(hero.kit.wound_stacks(-1)==3 and hero.kit.dots.size()==1,"wounds refresh with a strict three-stack per-caster limit")
	hero.kit.dots.clear();hero.cooldowns.clear();hero.cast("raider_axe",-1);advance(.6)
	check(boss.hp==9958 and hero.kit.wound_stacks(-1)==1 and hero.fury==20,"axe hits once outbound and once on return, generating Valor once")
	hero.fury=100;hero.cast("raider_cry",1);check(is_equal_approx(hero.kit.data().interval,1.0/1.3),"battle cry increases actual attack speed by thirty percent")
	hero=fresh("raider",[1,1,1]);hero.fury=100;hero.cast("raider_banner",-1,Vector3.ZERO)
	var ally=arena.spawn_actor(42,false,Vector3(.5,0,0),"SirGura")
	check(is_equal_approx(ally.support_attack_interval(),1.0/1.15),"the banner applies its attack speed buff to nearby allies")
	ally.position.x=5;check(ally.support_attack_interval()==1,"leaving the banner removes the shared attack bonus")
	hero=fresh("raider",[0,0,0]);hero.fury=100;hero.kit.wound(-1);hero.kit.wound(-1);hero.kit.wound(-1)
	hero.cast("raider_incursion",-1);advance(1.25)
	check(boss.hp<9935 and hero.kit.attacks.is_empty(),"Incursion executes four authoritative strikes and consumes wounds with Feast")
	check(hero.kit.wound_stacks(-1)==0,"Feast removes only the caster's consumed wounds")
	hero=fresh("jarl",[0,1,0]);hero.fury=100;hero.facing_yaw=0;hero.cast("jarl_wall",1)
	var before=hero.hp;arena.hit(boss,hero,40)
	check(hero.hp==before-20 and hero.kit.wall_budget==60,"Muralha blocks half a frontal hit and spends its eighty-point budget")
	check(hero.kit.buffs.has("jarl_counter"),"perfect guard prepares only one counter-attack")
	before=hero.hp;arena.hit(boss,hero,10,false,false,false)
	check(hero.hp==before-10 and hero.kit.wall_budget==60,"ground hazards and encounter DoTs bypass directional block")
	boss.position.z=1;before=hero.hp;arena.hit(boss,hero,40)
	check(hero.hp==before-40 and hero.kit.wall_budget==60,"back attacks bypass directional block")
	check(is_equal_approx(hero.support_movement_multiplier(),.7),"holding the wall applies the movement penalty")
	hero=fresh("jarl",[1,0,0]);hero.fury=100;hero.cast("jarl_wall",1)
	check(hero.support_movement_multiplier()==1,"Passo da Muralha removes only the wall's movement penalty")
	hero.cast("jarl_challenge",-1);check(arena.taunts.get(-1,{}).get("id",0)==1 and hero.aux_shield==10,"Desafio creates a real taunt and an owned support barrier")
	hero=fresh("jarl");hero.fury=100;hero.cast("jarl_oath",1);advance(.55)
	check(hero.aux_shield==24 and is_equal_approx(hero.kit.protection_for(hero),.15),"Juramento grants one owned shield and a mobile reduction aura")
	ally=arena.spawn_actor(42,false,Vector3(.5,0,0),"SirGura");check(is_equal_approx(hero.kit.protection_for(ally),.15),"entering the oath grants reduction without generating another shield")
	ally.position.x=5;check(hero.kit.protection_for(ally)==0,"leaving the oath immediately loses its reduction")
	hero=fresh("virtuoso",[1,0,0]);hero.kit.rng.seed=1
	check(not hero.cast("virt_encore",1).is_empty() and not hero.cooldowns.has("virt_encore"),"Bis requires an eligible previous offensive cast before spending")
	hero.cast("virt_note",-1);advance(.8);check(hero.kit.count("harmony")==0 and hero.kit.last_record.id=="virt_note","first note starts the alternation without inventing a Harmony")
	hero.cast("virt_chord",-1);check(hero.kit.count("harmony")==1,"alternating note into a successful chord grants Harmony")
	hero.cooldowns.clear();hero.cast("virt_chord",-1);check(hero.kit.count("harmony")==1,"repeating the same chord cannot farm Harmony")
	hero.kit.counters.harmony=3;hero.kit.harmony_time=10;hero.cooldowns.clear();hero.cast("virt_crescendo",-1)
	check(hero.kit.cast_id.is_empty() and hero.kit.count("harmony")==0 and hero.kit.last_record.power in [42,84],"Improviso spends three Harmonies in an instant Crescendo, preserving the original critical roll")
	var recorded=hero.kit.last_record.duplicate(true);hero.fury=100;hero.kit.counters.harmony=2;hero.kit.harmony_time=10
	hero.cast("virt_encore",1);check(hero.kit.echoes.filter(func(e):return e.kind=="copy").size()==2,"Bis queues exactly two copies of the recorded cast")
	advance(.8);check(hero.kit.count("harmony")==2 and hero.kit.last_record==recorded,"copies neither generate Harmony nor replace the last eligible cast")
	hero.cooldowns.virt_encore=0;hero.fury=100;hero.cast("virt_encore",1);boss.position=Vector3(9,0,0);before=boss.hp;advance(.8)
	check(boss.hp==before,"copies revalidate range instead of hitting a remote target")
	hero=fresh("virtuoso",[1,1,1]);hero.fury=100;hero.kit.counters.harmony=3;hero.kit.harmony_time=10
	hero.cast("virt_solo",1);advance(.55);before=boss.hp;hero.move_input=Vector2.RIGHT;advance(.1)
	check(hero.kit.solo_pulses==0 and hero.kit.cast_id.is_empty(),"movement cancels Solo's channel and remaining pulses")
	advance(3);check(boss.hp==before,"cancelled Solo never deals late pulses")
	hero=fresh("maestro",[0,0,0]);hero.hp=40;hero.cast("maestro_mend",1);advance(.85)
	check(hero.hp==66 and hero.kit.count("harmony")==0,"Cordas Suaves heals twenty percent more without full-health resource procs")
	hero.cast("maestro_guard",1);check(hero.aux_shield==18 and hero.kit.count("harmony")==0,"casting a support shield alone grants no Harmony")
	arena.hit(boss,hero,5);check(hero.aux_shield==13 and hero.kit.count("harmony")==1,"first effective absorption grants one alternating Harmony")
	arena.hit(boss,hero,5);check(hero.kit.count("harmony")==1,"subsequent absorption of the same shield grants no duplicate charge")
	hero.cooldowns.maestro_guard=0;hero.cast("maestro_guard",1);check(hero.aux_shield==18,"reapplying the same owned shield replaces its remainder rather than stacking")
	hero.fury=100;hero.kit.counters.harmony=3;hero.kit.harmony_time=10;hero.cooldowns.clear();hero.cast("maestro_mend",1)
	check(hero.kit.cast_id.is_empty(),"Improviso Salvador creates a real instant heal at three Harmonies")
	hero=fresh("maestro",[1,1,1]);hero.fury=100;hero.cast("maestro_guard",1)
	check(hero.aux_shield==23 and hero.barriers.layers.values()[0].time==8,"Acordes Longos changes shield strength and independent duration")
	hero.cast("maestro_refrain",-1,Vector3.ZERO);hero.move_input=Vector2(.1,0);advance(.3)
	check(hero.kit.cast_id=="maestro_refrain" and is_equal_approx(hero.support_movement_multiplier(),.75),"Compasso Andante retains the cast with seventy-five-percent movement")
	hero.move_input=Vector2.ZERO;advance(.8);check(hero.kit.fields.size()==1,"Refrain creates one fixed four-pulse healing area")
	hero.cast("maestro_stage",1,Vector3.ZERO);advance(1.05)
	check(is_equal_approx(hero.support_movement_multiplier(),1.15),"Palco Vivo grants movement speed while inside its area")
	hero.reset_combat();check(hero.aux_shield==0 and hero.kit.fields.is_empty() and hero.kit.last_record.is_empty(),"round reset clears owned shields, fields, Harmony and Bis history")
	check(ProjectSettings.get_setting("application/config/icon")=="res://Art3D/UI/Brand/world-of-copycraft.png","Godot uses the new game icon")
	ally=arena.spawn_actor(42,false,Vector3(.5,0,0),"SirGura");hero.fury=100;hero.cast("maestro_guard",42)
	check(ally.aux_shield==23,"support barriers are attributed to their caster before character replacement")
	arena.remove_actor(1)
	check(ally.aux_shield==0 and ally.barriers.layers.is_empty(),"removing or replacing the caster immediately clears its remaining support barriers")
	print("Frontier heroes 3D failures: "+str(failures));get_tree().quit(1 if failures else 0)
