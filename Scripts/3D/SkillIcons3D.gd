extends RefCounted

const DIRECTORY = "res://Art3D/UI/Skills/"
static var textures: Dictionary = {}
const SPECIALIZATION_ART = {
	"raider":"raider_cut","jarl":"jarl_wall","virtuoso":"virt_note","maestro":"maestro_mend",
	"affliction":"aff_corruption","destruction":"dest_bolt",
	"berserker":"fury_storm","guardian":"guard_block",
	"protection":"prot_throw","vengeance":"venge_reckoning","holy":"holy_mend",
	"duelist":"duel_cross","blood":"blood_hemorrhage",
	"precision":"marks_aim","pack":"pack_hunt",
	"frost":"blizzard","storm":"storm_tempest",
	"artillery":"art_grenade","mechanist":"mech_turret"
}

static func specialization(spec: String) -> Texture2D:
	return icon(SPECIALIZATION_ART[spec])

# Retain each affected skill's artwork; vector badges distinguish its modifiers.
const TALENT_ART = {
	"raider":[["raider_cut","attack"],["raider_axe","spread"],["raider_axe","clock"],["raider_cut","speed"]],
	"jarl":[["jarl_strike","guard"],["jarl_strike","attack"],["jarl_wall","speed"],["jarl_wall","attack"]],
	"virtuoso":[["virt_note","attack"],["virt_chord","spread"],["virt_crescendo","speed"],["virt_chord","clock"]],
	"maestro":[["maestro_mend","heal"],["maestro_guard","guard"],["maestro_mend","speed"],["maestro_refrain","speed"]],
	"affliction":[["aff_corruption","attack"],["aff_haunt","attack"],["aff_haunt","speed"],["aff_haunt","clock"],["aff_epidemic","ultimate"],["aff_epidemic","clock"]],
	"destruction":[["dest_chaos","attack"],["dest_bolt","attack"],["dest_bolt","speed"],["dest_veil","guard"],["dest_cataclysm","ultimate"],["dest_cataclysm","speed"]],
	"berserker":[["fury_execute","attack"],["fury_cleave","spread"],["fury_rage","speed"],["fury_rage","heal"]],
	"guardian":[["guard_bash","spread"],["guard_bash","heal"],["guard_taunt","spread"],["guard_block","guard"]],
	"protection":[["prot_throw","spread"],["prot_throw","attack"],["prot_ground","speed"],["prot_ground","guard"]],
	"vengeance":[["venge_penance","guard"],["venge_reckoning","speed"],["venge_reckoning","heal"],["venge_reckoning","spread"]],
	"holy":[["holy_mend","heal"],["holy_mend","speed"],["holy_beacon","spread"],["holy_pulse","heal"]],
	"duelist":[["duel_cross","speed"],["duel_cross","spread"],["duel_step","attack"],["duel_step","guard"]],
	"blood":[["blood_rend","attack"],["blood_rend","spread"],["blood_leech","heal"],["blood_step","speed"]],
	"precision":[["marks_aim","speed"],["marks_aim","attack"],["marks_disengage","guard"],["marks_disengage","speed"]],
	"pack":[["pack_mark","speed"],["pack_recall","guard"],["pack_bite","attack"],["pack_recall","heal"]],
	"frost":[["frost_lance","spread"],["ice_shatter","attack"],["glacial_armor","guard"],["glacial_armor","speed"]],
	"storm":[["storm_chain","spread"],["storm_chain","attack"],["storm_step","guard"],["storm_step","speed"]],
	"artillery":[["art_repeater","speed"],["art_grenade","spread"],["art_vent","speed"],["art_vent","guard"]],
	"mechanist":[["mech_turret","spread"],["mech_turret","speed"],["mech_repair","heal"],["mech_beacon","guard"]]
}

static func talent(spec: String,tier: int,option: int) -> Dictionary:
	var row: Array=TALENT_ART[spec][tier*2+option] if tier<2 or TALENT_ART[spec].size()==6 else [TalentTree3D.TREES[spec].skills[3] if option==0 else TalentTree3D.TREES[spec].alternate,"ultimate"]
	return {"texture":icon(row[0]),"skill":row[0],"glyph":row[1]}

static func icon(id: String) -> Texture2D:
	if textures.has(id):return textures[id]
	var spec_skill=TalentTree3D.ability(id)
	if not spec_skill.is_empty():
		var source=spec_skill.icon.split(":")
		return cell(id,source[0],int(source[1]))
	for hero in HeroCatalog3D.ORDER:
		var index=HeroCatalog3D.HEROES[hero].skills.find(id)
		if index>=0:return cell(id,hero,index)
	var actions={"basic_melee":0,"interrupt":1,"basic_ranged":2,"ground_aim":3}
	return cell(id,"Actions",actions[id]) if actions.has(id) else null

static func cell(id: String, sheet: String, index: int) -> Texture2D:
	var path=DIRECTORY+sheet+".png"
	if not ResourceLoader.exists(path):return null
	var atlas=load(path) as Texture2D
	var result=AtlasTexture.new()
	result.atlas=atlas
	var dimensions=Vector2(atlas.get_width(),atlas.get_height())*.5
	result.region=Rect2(Vector2(index%2,index/2)*dimensions,dimensions)
	result.filter_clip=true
	textures[id]=result
	return result

static func basic(hero: String,build: Dictionary = {}) -> Texture2D:
	return icon("basic_ranged" if hero in ["Aurora","Lulu","Teo","Gandalfalo","Rafaelton"] or build.get("spec","")=="holy" else "basic_melee")
