extends Node

const Status = preload("res://Scripts/3D/DotStatus3D.gd")
var failures=0
var arena: Node3D

func check(value: bool, title: String) -> void:
	if value:print("PASS: "+title)
	else:
		failures+=1
		push_error("FAIL: "+title)

func refresh() -> void:
	arena.actor_bars.refresh()
	arena.hud._process(0)

func _ready() -> void:
	arena=preload("res://Scenes/3D/Arena3D.tscn").instantiate()
	add_child(arena)
	arena.select_arena("garden")
	arena.select_hero("Aurora")
	arena.start_solo()
	arena.set_physics_process(false)
	arena.set_process(false)
	await get_tree().process_frame
	var caster=arena.actors[1]
	var boss=arena.actors[-1]
	caster.position=Vector3(-1,0,1)
	boss.position=Vector3(0,0,-2)
	caster.kit.proc_chance=0
	check(caster.cast("corruption",-1).is_empty() and caster.cast("curse_of_death",-1).is_empty(),"real Aurora skills start two target DoTs")
	refresh()
	var card=boss.nameplate.card
	check(card.dot_effects.size()==2 and caster.nameplate.card.dot_effects.is_empty(),"DoT timers appear on the damaged target rather than their caster")
	check(card.dot_badges["1:corruption"].timer.text=="10s" and card.dot_badges["1:curse_of_death"].timer.text=="10s","each active DoT has its own timer")
	check(card.bar_y>card.dot_badges["1:corruption"].position.y+40,"timers are placed above the HP fill")
	check(card.dot_badges["1:corruption"].icon.texture!=null,"existing skill artwork identifies the effect")
	check(card.dot_badges["1:corruption"].mouse_filter==Control.MOUSE_FILTER_IGNORE,"DoT indicators preserve click targeting")
	check(arena.hud.boss_vitals.dot_effects.size()==2,"boss HUD and overhead display the same effects")
	check(not arena.hud.spell_status.visible,"moved DoT timers leave no redundant empty cast row in the HUD")
	caster.kit.tick(2.2)
	refresh()
	check(card.dot_badges["1:corruption"].timer.text=="8s","timer follows actual elapsed DoT duration")
	caster.kit.apply_dot("corruption",-1,2,10)
	refresh()
	check(card.dot_badges.size()==2 and card.dot_badges["1:corruption"].timer.text=="10s","reapplication renews its timer without creating a second icon")
	check(card.dot_badges["1:curse_of_death"].timer.text=="8s","renewing one DoT leaves the other timer unchanged")
	var ally=arena.spawn_actor(2,false,Vector3(1,0,1),"Aurora")
	ally.kit.apply_dot("corruption",-1,2,4.2)
	refresh()
	check(card.dot_badges.size()==3 and card.dot_badges["2:corruption"].timer.text=="5s","different casters retain independent timers for the same skill")
	check(card.dot_badges["1:corruption"].owner_tag.text=="EU" and card.dot_badges["2:corruption"].owner_tag.text=="AL" and card.dot_badges["1:corruption"].owner_tag.visible,"repeated effects identify your timer and the ally's timer")
	ally.kit.dots[0].time=2.4
	refresh()
	check(card.dot_badges["2:corruption"].timer.text=="2.4s","expiring DoTs show tenths of a second")
	check(Status.timer_text(.01)=="0.1s","active effects never misleadingly display zero seconds")
	ally.kit.dots[0].time=0
	refresh()
	check(not card.dot_badges.has("2:corruption") and not card.dot_badges["1:corruption"].owner_tag.visible,"expired effect and duplicate-source marker disappear")
	ally.kit.apply_dot("corruption",-1,2,4)
	ally.hp=0
	refresh()
	check(not card.dot_badges.has("2:corruption"),"dead caster leaves no active DoT indicator")
	ally.hp=100
	ally.kit.reset()
	var hunter=arena.spawn_actor(3,false,Vector3(2,0,1),"Lulu")
	check(hunter.cast("poison_arrow",-1).is_empty(),"real Poison Arrow can be launched")
	refresh()
	check(not card.dot_badges.has("3:poison_arrow"),"poison timer does not appear before projectile impact")
	hunter.kit.tick(1)
	refresh()
	check(card.dot_badges.has("3:poison_arrow") and card.dot_badges["3:poison_arrow"].icon.texture!=null,"poison impact adds its own icon and duration")
	ally.kit.apply_dot("corruption",-1,2,4)
	ally.kit.apply_dot("curse_of_death",-1,2,4)
	refresh()
	check(card.dot_badges.size()==5 and card.effects_height==88,"multiple sources wrap into additional rows instead of hiding timers")
	for badge in card.dot_badges.values():
		check(badge.position.y+badge.size.y<card.bar_y,"wrapped DoT indicator stays above the life fill")
	ally.kit.reset()
	arena.rules.marks[1]=5.4
	refresh()
	check(caster.nameplate.card.dot_badges.has("-1:moon_curse") and arena.hud.player_vitals.dot_badges.has("-1:moon_curse"),"Moon curse appears over player life and in the HUD")
	caster.position=ArenaCatalog3D.definition("garden").objects[0].point
	arena.rules.interact(1)
	refresh()
	check(not arena.rules.marks.has(1) and arena.hud.player_vitals.dot_effects.is_empty(),"flower interaction cleanses authoritative and HUD curse state")
	check(caster.nameplate.card.dot_effects.is_empty(),"cleansing removes the Moon curse timer immediately")
	var snap=caster.snapshot()
	snap.kit.dots=[{"id":"corruption","target":-1,"power":2,"time":6.1,"tick":.2}]
	caster.apply_snapshot(snap,true)
	refresh()
	check(card.dot_badges["1:corruption"].timer.text=="7s" and not card.dot_badges.has("1:curse_of_death"),"snapshot restores exact live timers and removes absent effects")
	for dimensions in [Vector2i(1280,720),Vector2i(800,600)]:
		get_window().size=dimensions
		for frame in 3:await get_tree().process_frame
		refresh()
		check(get_viewport().get_visible_rect().encloses(card.get_rect()),"complete DoT rack fits window "+str(dimensions))
	boss.hp=0
	refresh()
	check(card.dot_effects.is_empty(),"defeated targets have no lingering DoT countdown")
	arena.finish_round("victory")
	refresh()
	check(arena.hud.boss_vitals.dot_effects.is_empty(),"round end clears HUD effect rows")
	arena.start_round()
	refresh()
	check(Status.for_actor(boss).is_empty() and card.custom_minimum_size.y==40,"new round restores compact health bars without stale timers")
	print("DoT timers 3D failures: ",failures)
	get_tree().quit(1 if failures else 0)
