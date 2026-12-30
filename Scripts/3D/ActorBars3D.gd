extends CanvasLayer

var arena: Node3D

func _ready() -> void:
	layer = 0 # The HUD remains above the projected world bars.
	process_priority = 100

func _process(delta: float) -> void:
	refresh(delta, false)

func refresh(delta: float = 0, force: bool = true) -> void:
	arena.dot_status.refresh(arena,force)
	var camera = arena.camera
	if not is_instance_valid(camera):return
	var viewport = get_viewport().get_visible_rect()
	var safe = viewport.grow(-8)
	var placed: Array[Rect2] = hud_rects()
	var actors: Array = arena.actors.values()
	actors.sort_custom(func(a,b):
		var priority_a = priority(a)
		var priority_b = priority(b)
		return priority_a<priority_b if priority_a!=priority_b else a.actor_id<b.actor_id)
	for actor in actors:
		if not is_instance_valid(actor.nameplate):continue
		var plate = actor.nameplate
		var card = plate.card
		var width = 204 if actor.is_boss() else (142 if actor.enemy else 152)
		card.size.x=width
		var point: Vector3 = plate.global_position
		var visible = arena.phase!="menu" and actor.is_visible_in_tree() and plate.is_visible_in_tree() and not actor.dormant and not camera.is_position_behind(point)
		if arena.camp.active():
			visible=visible and actor.hp<actor.max_hp
		if actor.is_boss() and arena.hud!=null and arena.hud.visible and arena.hud.boss_vitals.is_visible_in_tree(): visible = false
		var anchor = camera.unproject_position(point) if visible else Vector2(-10000,-10000)
		visible = visible and viewport.has_point(anchor)
		card.visible = visible
		if not visible:
			# Keep hidden vitals current too: a reset must clear old shields and height.
			card.set_actor(actor,plate.display_name,false,arena.dot_status.for_target(actor.actor_id))
			card.connector.visible = false
			continue
		card.set_actor(actor,plate.display_name,false,arena.dot_status.for_target(actor.actor_id))
		card.advance(delta)
		card.size = Vector2(width,card.custom_minimum_size.y)
		var desired = anchor-Vector2(width*.5,card.size.y+7)
		var position_ = place_card(desired,card.size,safe,placed)
		card.position = position_.round()
		placed.append(Rect2(card.position,card.size))
		card.connector.points = PackedVector2Array([Vector2(width*.5,card.size.y),anchor-card.position])
		card.connector.visible = card.position.distance_to(desired)>12

func priority(actor: Node3D) -> int:
	if actor.actor_id==arena.multiplayer.get_unique_id():return 0
	if actor.actor_id==arena.local_target:return 1
	return 2

func hud_rects() -> Array[Rect2]:
	var result: Array[Rect2] = []
	if not is_instance_valid(arena.hud) or not arena.hud.visible or not arena.hud.header.visible:return result
	for control in [arena.hud.player_vitals.get_parent(),arena.hud.boss_vitals,arena.hud.boss_status,arena.hud.spell_status,arena.hud.room_status.get_parent()]:
		if control.is_visible_in_tree():result.append(control.get_global_rect())
	return result

func place_card(desired: Vector2, size_: Vector2, bounds: Rect2, placed: Array[Rect2]) -> Vector2:
	var offsets = [Vector2.ZERO]
	for rect in placed:
		if not Rect2(desired,size_).grow(3).intersects(rect):continue
		offsets.append(Vector2(0,rect.position.y-desired.y-size_.y-6))
		offsets.append(Vector2(0,rect.end.y-desired.y+6))
		offsets.append(Vector2(rect.position.x-desired.x-size_.x-6,0))
		offsets.append(Vector2(rect.end.x-desired.x+6,0))
	for row in range(1,7):
		offsets.append(Vector2(0,-row*(size_.y+5)))
		offsets.append(Vector2(-size_.x-6,-(row-1)*(size_.y+5)))
		offsets.append(Vector2(size_.x+6,-(row-1)*(size_.y+5)))
	offsets.sort_custom(func(a,b):return a.length_squared()<b.length_squared())
	var best = bounds.position
	var least_overlap = INF
	for offset in offsets:
		var point = desired+offset
		point.x = clampf(point.x,bounds.position.x,bounds.end.x-size_.x)
		point.y = clampf(point.y,bounds.position.y,bounds.end.y-size_.y)
		var rect = Rect2(point,size_).grow(3)
		var overlap = 0.0
		for other in placed:
			var intersection = rect.intersection(other)
			overlap += intersection.get_area()
		if overlap==0:return point
		if overlap<least_overlap:
			least_overlap=overlap
			best=point
	return best
