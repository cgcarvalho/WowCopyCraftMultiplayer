class_name EffekseerVFX3D
extends Node3D

# Presentation only. Server hit timing, targeting and replication own gameplay.
const Quality = preload("res://Scripts/3D/RenderQuality3D.gd")
const BASE = "res://Art3D/Spells/Effekseer/"
const BUDGETS = {"low":24,"balanced":40,"high":64}
const EVENT_ASSETS = {
	"raider_cut":"blood_hit","raider_axe":"steel_hit","raider_slash":"steel_hit","raider_cry":"steel_charge","raider_incursion":"steel_hit","raider_banner":"steel_charge",
	"jarl_strike":"steel_hit","jarl_wall":"holy_guard","jarl_block":"steel_hit","jarl_challenge":"steel_charge","jarl_oath":"holy_guard","jarl_palisade":"holy_guard",
	"virt_note":"nature_cast","virt_chord":"nature_hit","virt_crescendo":"holy_cast","virt_encore":"holy_cast","virt_echo":"nature_hit","virt_repeat":"holy_cast","virt_solo":"holy_cast","virt_solo_pulse":"holy_cast",
	"maestro_mend":"holy_heal","maestro_guard":"holy_guard","maestro_refrain":"holy_ground","maestro_hope":"holy_burst","maestro_stage":"holy_ground",
	"aff_haunt":"haunt", "aff_corruption":"corruption", "aff_agony":"agony", "aff_epidemic":"epidemic",
	"dest_bolt":"shadow_cast", "dest_chaos":"shadow_cast", "dest_veil":"corruption", "dest_cataclysm":"chaos_hit",
	"chaos_impact":"chaos_hit", "shadow_trance":"shadow_cast", "shadow_bolt":"shadow_cast",
	"corruption":"corruption", "curse_of_death":"agony", "soul_reap":"epidemic",
	"frost_lance":"frost_cast", "ice_bolt":"frost_cast", "ice_shatter":"frost_hit", "ice_critical":"frost_critical",
	"glacial_armor":"frost_armor", "frost_glacier":"frost_critical", "blizzard":"frost_field",
	"storm_bolt":"storm_cast", "storm_chain":"storm_hit", "storm_step":"storm_hit", "storm_judgment":"storm_hit",
	"storm_tempest":"storm_field", "lightning_impact":"storm_hit",
	"prot_throw":"holy_cast", "prot_ground":"holy_ground", "prot_aegis":"holy_guard", "prot_sanctuary":"holy_burst", "prot_verdict":"holy_burst",
	"holy_mend":"holy_heal", "holy_beacon":"holy_heal", "holy_pulse":"holy_burst", "holy_dawn":"holy_burst", "holy_communion":"holy_ground",
	"holy_light":"holy_heal", "divine_dawn":"holy_burst", "consecration":"holy_ground", "judgement":"holy_cast",
	"venge_throw":"holy_cast", "venge_guard":"holy_guard", "venge_verdict":"holy_burst", "venge_reckoning":"holy_burst", "venge_sacrifice":"holy_guard", "venge_debt_burst":"holy_burst",
	"venge_strike":"holy_cast", "venge_penance":"holy_guard", "venge_judgement":"holy_burst", "venge_debt":"holy_guard", "art_barrage":"explosion",
	"blood_rend":"blood_hit", "blood_step":"blood_hit", "blood_leech":"blood_dot", "blood_hemorrhage":"blood_hit", "blood_dance":"blood_hit",
	"duel_cross":"steel_hit", "duel_step":"steel_charge", "duel_flurry":"steel_charge", "duel_execution":"steel_hit", "duel_blades":"steel_hit",
	"fury_execute":"steel_hit", "fury_cleave":"steel_hit", "fury_rage":"steel_charge", "fury_slam":"explosion", "fury_storm":"steel_hit",
	"guard_bash":"steel_hit", "guard_taunt":"steel_charge", "guard_block":"holy_guard", "guard_last":"holy_guard", "guard_wall":"holy_ground",
	"twin_cross":"steel_hit", "cleave":"steel_hit", "steel_step":"steel_charge", "charge":"steel_charge", "blade_guard":"holy_guard", "blade_dance":"steel_hit", "bladestorm":"steel_hit", "second_wind":"holy_heal",
	"marks_aim":"nature_cast", "marks_pierce":"nature_cast", "marks_disengage":"nature_hit", "marks_deadeye":"nature_cast", "marks_rain":"nature_hit",
	"pack_mark":"prey_mark", "pack_recall":"nature_cast", "pack_hunt":"nature_cast", "pack_impact":"pack_hit",
	"aimed_shot":"nature_cast", "poison_arrow":"nature_hit", "multishot":"nature_cast", "arrow_rain":"nature_hit",
	"art_repeater":"muzzle", "art_grenade":"explosion", "art_rocket":"explosion", "art_vent":"overheat",
	"mech_turret":"device", "mech_beacon":"device", "mech_repair":"device", "mech_overdrive":"overheat", "mech_drone":"device",
	"rivet_shot":"muzzle", "valve_burst":"explosion", "overload":"explosion", "field_beacon":"device",
	"jefferson_rupture":"boss_rupture", "jefferson_lance":"boss_lance", "jefferson_channel":"boss_channel", "jefferson_interrupted":"interrupt",
	"shield_absorb":"holy_guard", "healing_received":"holy_heal"
}
const LOOP_ASSETS = ["shadow_cast","shadow_flight","corruption","agony","frost_cast","frost_flight","frost_armor","frost_field","storm_cast","storm_field","holy_cast","holy_guard","holy_ground","steel_charge","blood_dot","nature_cast","prey_mark","rocket_flight","overheat","device","boss_cast","steam"]
static var resources: Dictionary = {}
static var active_emitters := 0
static var total_started := 0
static var dropped := 0

var asset := ""
var looping := false
var playback_rate := 1.0
var priority := false
var emitter: Node3D
var reserved := false
var cycle := 0.0
var tier := ""
var running := true

static func available() -> bool:
	return DisplayServer.get_name() != "headless" and ClassDB.class_exists("EffekseerEmitter3D") and not OS.get_cmdline_user_args().has("--no-presentation-3d")

static func event_asset(skill: String, hero: String = "", spec: String = "") -> String:
	if skill == "impact" or skill == "critical_impact":
		if hero == "Jefferson":return "boss_lance"
		if spec == "storm":return "storm_hit"
		if spec == "blood":return "blood_hit"
		return {"Aurora":"shadow_hit","Gandalfalo":"frost_hit","Charger":"holy_burst","SirGura":"steel_hit","Tiagolas":"steel_hit","Lulu":"nature_hit","Teo":"muzzle"}.get(hero,"steel_hit")
	return EVENT_ASSETS.get(skill, "")

static func cast_asset(hero: String, spec: String = "") -> String:
	if hero=="Samira":return "steel_charge"
	if hero=="Rafaelton":return "holy_heal" if spec=="maestro" else "holy_cast"
	if spec == "storm":return "storm_cast"
	return {"Aurora":"shadow_cast","Gandalfalo":"frost_cast","Charger":"holy_cast","Lulu":"nature_cast","Teo":"device","Tiagolas":"steel_charge","SirGura":"steel_charge","Jefferson":"boss_cast"}.get(hero,"boss_cast")

static func resource_for(id: String, quality: String):
	var key = id + "_" + quality
	if resources.has(key):return resources[key]
	var path = BASE + key + ".efkefc"
	if not ResourceLoader.exists(path):return null
	var resource = load(path)
	resources[key] = resource
	return resource

static func attach(parent: Node3D, id: String, repeat: bool = false, size: float = 1.0, important: bool = false):
	if id.is_empty() or not available():return null
	var result = EffekseerVFX3D.new()
	result.asset = id
	result.looping = repeat
	result.priority = important
	result.scale = Vector3.ONE * size
	parent.add_child(result)
	return result

func _enter_tree() -> void:
	add_to_group("effekseer_vfx_3d")
	restart.call_deferred()

func _exit_tree() -> void:
	stop()

func restart() -> void:
	if not is_inside_tree() or not available() or is_queued_for_deletion():return
	running = true
	cycle = 0
	start_cycle()

func start_cycle() -> void:
	stop_emitter()
	if not running or not is_inside_tree() or not is_visible_in_tree():return
	var budget = int(BUDGETS[Quality.current])
	# Leave room for confirmed hits and major ability impacts during heavy fights.
	if active_emitters >= budget - (0 if priority else 6):
		dropped += 1
		return
	tier = Quality.current
	var effect = resource_for(asset, tier)
	if effect == null:return
	if emitter == null:
		emitter = ClassDB.instantiate("EffekseerEmitter3D")
		emitter.set("autoplay", false)
		emitter.set("autofree", false)
		add_child(emitter)
	emitter.set("effect", effect)
	emitter.set("speed", playback_rate)
	emitter.call("play")
	reserved = true
	active_emitters += 1
	total_started += 1

func stop_emitter() -> void:
	if is_instance_valid(emitter):emitter.call("stop")
	if reserved:
		active_emitters = maxi(0, active_emitters - 1)
		reserved = false

func stop() -> void:
	running = false
	stop_emitter()

func _process(delta: float) -> void:
	if not running:return
	if not is_visible_in_tree():
		stop_emitter()
		return
	if tier != Quality.current:
		cycle = 0
		start_cycle()
	elif looping and not reserved:
		start_cycle()
	cycle += delta * playback_rate
	# Finite authored clips make every effect bounded, including interrupted casts.
	if looping and cycle >= .8:
		cycle = 0
		if reserved:
			emitter.call("play")
			total_started+=1
		else:start_cycle()
	elif not looping and cycle > 1.8:
		stop()

static func field_asset(id: String) -> String:
	# These wide zones use legible horizontal runes; scaling the native holy
	# column to their radius would obscure the character and enemy telegraphs.
	if id in ["maestro_refrain","maestro_stage","jarl_oath","jarl_palisade","raider_banner"]:return ""
	if id in ["blizzard","frost_glacier"]:return "frost_field"
	if id in ["storm_tempest","storm_trail"]:return "storm_field"
	if id in ["consecration","prot_ground","prot_sanctuary","holy_communion","holy_afterglow","guard_wall"]:return "holy_ground"
	if id in ["arrow_rain","marks_rain"]:return "prey_mark"
	if id in ["art_shrapnel","art_barrage","overload"]:return "overheat"
	if id.begins_with("blood_"):return "blood_dot"
	return "device"
