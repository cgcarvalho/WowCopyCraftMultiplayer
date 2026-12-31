extends RefCounted

# Definitions are immutable. Combat procs select a cached variant instead of
# mutating the shared base, so a proc expiring cannot leave an instant cast.
var hero = ""
var build: Dictionary = {}
var stat_variants: Dictionary = {}
var abilities: Dictionary = {}
var instant_abilities: Dictionary = {}

func configure(actor) -> void:
	if hero == actor.hero_id and build == actor.build:
		return
	hero = actor.hero_id
	build = actor.build.duplicate(true)
	stat_variants.clear()
	abilities.clear()
	instant_abilities.clear()
	var stats = HeroCatalog3D.HEROES[hero].duplicate(true)
	if not build.is_empty():
		stats.merge(TalentTree3D.TREES[build.spec].stats, true)
		stats.skills = TalentTree3D.skills(build)
	freeze(stats)
	stat_variants[1.0] = stats

func data(actor, interval_multiplier: float = 1.0) -> Dictionary:
	configure(actor)
	if not stat_variants.has(interval_multiplier):
		var stats: Dictionary = stat_variants[1.0].duplicate()
		stats.interval = float(stats.interval) * interval_multiplier
		stats.make_read_only()
		stat_variants[interval_multiplier] = stats
	return stat_variants[interval_multiplier]

func ability(actor, id: String, instant: bool = false) -> Dictionary:
	configure(actor)
	if not abilities.has(id):
		var skill = TalentTree3D.build_ability(build, id)
		if not skill.is_empty():skill.description=preload("res://Scripts/3D/AbilityText3D.gd").description(id,skill)
		if id == "holy_communion":skill.channel = 4.0
		if id == "virt_solo":skill.channel = 2.5
		freeze(skill)
		abilities[id] = skill
	if not instant or abilities[id].is_empty():
		return abilities[id]
	if not instant_abilities.has(id):
		var skill: Dictionary = abilities[id].duplicate()
		skill.cast = 0
		skill.make_read_only()
		instant_abilities[id] = skill
	return instant_abilities[id]

static func freeze(value) -> void:
	if value is Dictionary:
		for child in value.values():freeze(child)
		value.make_read_only()
	elif value is Array:
		for child in value:freeze(child)
		value.make_read_only()
