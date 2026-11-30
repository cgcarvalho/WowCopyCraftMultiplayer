extends RefCounted

# Scoped to the 3D arena: returning to 2D restores the caller's viewport settings.
const VIEWPORT_PROPERTIES = ["msaa_3d", "screen_space_aa", "use_taa", "anisotropic_filtering_level", "mesh_lod_threshold"]

static func apply(viewport: Viewport) -> Dictionary:
	var previous = {}
	for property in VIEWPORT_PROPERTIES:
		previous[property] = viewport.get(property)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa = false
	viewport.anisotropic_filtering_level = Viewport.ANISOTROPY_16X
	viewport.mesh_lod_threshold = 0.7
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
	result.ssao_enabled = true
	result.ssao_radius = 0.22
	result.ssao_intensity = 1.0
	result.ssao_power = 1.2
	result.ssao_detail = 0.35
	result.ssao_sharpness = 0.75
	result.glow_enabled = true
	result.glow_intensity = 0.35
	return result
