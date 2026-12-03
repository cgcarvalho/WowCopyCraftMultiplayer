extends RefCounted

const DIRECTORY = "res://Art3D/UI/Skills/"
static var textures: Dictionary = {}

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

static func basic(hero: String) -> Texture2D:
	return icon("basic_ranged" if hero in ["Aurora","Lulu","Teo","Gandalfalo"] else "basic_melee")
