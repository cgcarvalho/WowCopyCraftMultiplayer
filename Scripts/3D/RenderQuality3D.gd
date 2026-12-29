extends RefCounted

# Scoped to the 3D arena: leaving the arena restores the caller's viewport settings.
const VIEWPORT_PROPERTIES = ["msaa_3d", "screen_space_aa", "use_taa", "anisotropic_filtering_level", "mesh_lod_threshold"]
const PROFILE_PATH = "user://graphics_3d.cfg"
const IDS = ["low","balanced","high"]
const LABELS = ["Gráficos: Leve","Gráficos: Equilibrado","Gráficos: Alto"]
const PRESETS = {
	"low":{"msaa":Viewport.MSAA_DISABLED,"anisotropy":Viewport.ANISOTROPY_4X,"lod":3.0,"ssao":false,"glow":false,"shadow_steps":28,"effects":64},
	"balanced":{"msaa":Viewport.MSAA_2X,"anisotropy":Viewport.ANISOTROPY_8X,"lod":1.5,"ssao":true,"glow":true,"shadow_steps":40,"effects":128},
	"high":{"msaa":Viewport.MSAA_4X,"anisotropy":Viewport.ANISOTROPY_16X,"lod":0.7,"ssao":true,"glow":true,"shadow_steps":52,"effects":256}
}
static var current = "high"

static func settings() -> Dictionary:
	return PRESETS[current]

static func select(viewport: Viewport, id: String, persist: bool = true) -> bool:
	if not PRESETS.has(id):return false
	current=id
	configure(viewport)
	if persist:
		var config=ConfigFile.new()
		config.set_value("graphics","quality",id)
		config.save(PROFILE_PATH)
	return true

static func configure(viewport: Viewport) -> void:
	viewport.msaa_3d=settings().msaa
	viewport.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa=false
	viewport.anisotropic_filtering_level=settings().anisotropy
	viewport.mesh_lod_threshold=settings().lod

static func configure_environment(value: Environment) -> void:
	value.ssao_enabled=settings().ssao
	value.glow_enabled=settings().glow

static func apply(viewport: Viewport) -> Dictionary:
	var previous = {}
	for property in VIEWPORT_PROPERTIES:
		previous[property] = viewport.get(property)
	var config=ConfigFile.new()
	if config.load(PROFILE_PATH)==OK:
		var id=config.get_value("graphics","quality","high")
		if id is String and PRESETS.has(id):current=id
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--graphics=") and PRESETS.has(arg.trim_prefix("--graphics=")):current=arg.trim_prefix("--graphics=")
	configure(viewport)
	return previous

static func restore(viewport: Viewport, previous: Dictionary) -> void:
	for property in previous:
		viewport.set(property, previous[property])

static func environment() -> Environment:
	var result = Environment.new()
	result.background_mode = Environment.BG_COLOR
	result.background_color = Color("111a25")
	var sky = Sky.new()
	var material = ProceduralSkyMaterial.new()
	material.sky_top_color = Color("98acc5")
	material.sky_horizon_color = Color("c6d0dc")
	material.ground_bottom_color = Color("303741")
	material.ground_horizon_color = Color("78899b")
	material.sky_energy_multiplier = 0.65
	material.ground_energy_multiplier = 0.45
	sky.sky_material = material
	result.sky = sky
	result.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	result.ambient_light_color = Color("c1cbd6")
	result.ambient_light_energy = 0.65
	result.ambient_light_sky_contribution = 0.65
	result.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	result.tonemap_mode = Environment.TONE_MAPPER_ACES
	result.ssao_enabled = settings().ssao
	result.ssao_radius = 0.22
	result.ssao_intensity = 1.0
	result.ssao_power = 1.2
	result.ssao_detail = 0.35
	result.ssao_sharpness = 0.75
	result.glow_enabled = settings().glow
	result.glow_intensity = 0.35
	return result
