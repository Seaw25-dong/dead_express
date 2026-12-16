extends Node3D

# Final Phase 4 Photorealistic 4-Layer 2.5D Exterior World, 8 Location Biomes, Lighting & Weather (DEAD EXPRESS V0.5.3.2).
#
# Built directly on Phase 2's deterministic pooled 24m Layer-5 3D railway streamer:
# - Layer 1 (Far Background): Single OPAQUE unshaded seamless panoramic sky + ruined skyline + misty pine horizon
#   (p4_layer1_far_sky.png), tiling across full viewport & Full Train Overview and scrolling slower than the train.
# - Layer 2 (Modular Midground Spawner): 8 halo-free photorealistic alpha-cutout modular props (warehouse compound,
#   water tower, railway signal S-3, wrecked boxcar, utility pole/fence, dead oak, spruce, Scots pine + snag)
#   streamed via object pooling with weighted natural gaps (~60% nature/infra/open space, ~25-30% structures),
#   random flip_h, +/-13% scale variation, dual Z-depth atmospheric fog planes, and flush ground alignment.
# - Layer 3 (Photorealistic Ground Embankment & 3D Track): Seamless gravel + muddy puddles embankment & deep mud skirt
#   (p4_layer3_ground_embankment.png) + dry grass crest tufts (p4_layer3_ridge_tufts.png) beneath 3D dual steel rails
#   and MultiMesh sleepers (RAIL_TOP_Y = 0.24m), eliminating all bottom black voids.
# - Layer 4 (Foreground Parallax Silhouettes): Out-of-focus dark weeds & railway km posts (p4_layer4_foreground_weeds.png)
#   along the bottom edge in front of the train wheels, scrolling 1.18x faster than the railway without blocking gameplay.

const PropLibraryScript := preload("res://systems/exterior_prop_library.gd")
const CutoutShader := preload("res://shaders/photoreal_25d_cutout.gdshader")
const WeatheredRailShader := preload("res://shaders/weathered_rail.gdshader")
const WeatheredSleeperShader := preload("res://shaders/weathered_sleeper.gdshader")
const WeatheredGroundShader := preload("res://shaders/weathered_ground_embankment.gdshader")
const TrainContactShadowShader := preload("res://shaders/train_contact_shadow.gdshader")
const ForegroundSilhouetteShader := preload("res://shaders/foreground_silhouette.gdshader")

const RAIL_GAUGE := 1.54
const RAIL_TOP_Y := 0.24
const CHUNK_WIDTH := 24.0
const SLEEPERS_PER_CHUNK := 25
const SLEEPER_SPACING := 0.96
const RAIN_COUNT := 128
const DUST_COUNT := 20
const BIOME_SPAN_M := 260.0
const FG_WEED_REPEAT_M := 16.5
const FG_PARALLAX_SPEED_MUL := 1.22

# 8 Deterministic Location-Based Biomes with Photorealistic Prop Weights & Atmospheric Grading
const ENV_CONFIGS: Dictionary = {
	"forest_railway": {
		"id": "forest_railway",
		"biome_idx": 0,
		"tr_key": "BIOME_DEAD_FOREST",
		"ground_tint": Color(0.76, 0.77, 0.72),
		"embank_tint": Color(0.78, 0.79, 0.74),
		"ballast_tint": Color(0.76, 0.75, 0.71),
		"horizon_tint": Color(0.84, 0.88, 0.86, 1.0),
		"prop_tint": Color(0.88, 0.90, 0.87, 1.0),
		"fog_mul": Color(0.95, 0.99, 1.01),
		"default_weather": "rain",
		"landmark": "rail_signal_s3",
		"structures": ["boxcar_wreck", "water_tower_rust"],
		"infra": ["utility_pole_fence", "rail_signal_s3"],
		"nature": ["spruce_cluster", "dead_oak_cluster", "pine_snag_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.20,
		"infra_chance": 0.24,
		"nature_chance": 0.68,
	},
	"abandoned_station": {
		"id": "abandoned_station",
		"biome_idx": 1,
		"tr_key": "BIOME_COUNTRYSIDE",
		"ground_tint": Color(0.80, 0.78, 0.73),
		"embank_tint": Color(0.82, 0.80, 0.75),
		"ballast_tint": Color(0.80, 0.78, 0.74),
		"horizon_tint": Color(0.88, 0.87, 0.83, 1.0),
		"prop_tint": Color(0.92, 0.90, 0.86, 1.0),
		"fog_mul": Color(1.01, 1.00, 0.96),
		"default_weather": "fog",
		"landmark": "water_tower_rust",
		"structures": ["warehouse_compound", "water_tower_rust", "boxcar_wreck"],
		"infra": ["rail_signal_s3", "utility_pole_fence"],
		"nature": ["dead_oak_cluster", "spruce_cluster", "pine_snag_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.34,
		"infra_chance": 0.36,
		"nature_chance": 0.48,
	},
	"industrial_district": {
		"id": "industrial_district",
		"biome_idx": 2,
		"tr_key": "BIOME_INDUSTRIAL",
		"ground_tint": Color(0.72, 0.71, 0.70),
		"embank_tint": Color(0.74, 0.73, 0.72),
		"ballast_tint": Color(0.72, 0.70, 0.68),
		"horizon_tint": Color(0.82, 0.81, 0.83, 1.0),
		"prop_tint": Color(0.90, 0.88, 0.86, 1.0),
		"fog_mul": Color(1.01, 0.97, 0.93),
		"default_weather": "fog",
		"landmark": "warehouse_compound",
		"structures": ["warehouse_compound", "boxcar_wreck", "water_tower_rust"],
		"infra": ["utility_pole_fence", "rail_signal_s3"],
		"nature": ["dead_oak_cluster", "pine_snag_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.42,
		"infra_chance": 0.36,
		"nature_chance": 0.32,
	},
	"flooded_railway_yard": {
		"id": "flooded_railway_yard",
		"biome_idx": 0,
		"tr_key": "BIOME_DEAD_FOREST",
		"ground_tint": Color(0.72, 0.76, 0.75),
		"embank_tint": Color(0.76, 0.80, 0.79),
		"ballast_tint": Color(0.72, 0.73, 0.72),
		"horizon_tint": Color(0.82, 0.87, 0.90, 1.0),
		"prop_tint": Color(0.86, 0.90, 0.91, 1.0),
		"fog_mul": Color(0.94, 0.99, 1.03),
		"default_weather": "rain",
		"landmark": "water_tower_rust",
		"structures": ["boxcar_wreck", "water_tower_rust", "warehouse_compound"],
		"infra": ["rail_signal_s3", "utility_pole_fence"],
		"nature": ["dead_oak_cluster", "pine_snag_cluster", "spruce_cluster"],
		"has_marsh_water": true,
		"structure_chance": 0.30,
		"infra_chance": 0.34,
		"nature_chance": 0.56,
	},
	"countryside": {
		"id": "countryside",
		"biome_idx": 1,
		"tr_key": "BIOME_COUNTRYSIDE",
		"ground_tint": Color(0.84, 0.80, 0.72),
		"embank_tint": Color(0.86, 0.82, 0.74),
		"ballast_tint": Color(0.82, 0.79, 0.74),
		"horizon_tint": Color(0.92, 0.90, 0.84, 1.0),
		"prop_tint": Color(0.94, 0.91, 0.85, 1.0),
		"fog_mul": Color(1.02, 1.00, 0.95),
		"default_weather": "clear",
		"landmark": "water_tower_rust",
		"structures": ["water_tower_rust", "boxcar_wreck"],
		"infra": ["utility_pole_fence", "rail_signal_s3"],
		"nature": ["dead_oak_cluster", "pine_snag_cluster", "spruce_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.18,
		"infra_chance": 0.28,
		"nature_chance": 0.52,
	},
	"ruined_city": {
		"id": "ruined_city",
		"biome_idx": 3,
		"tr_key": "BIOME_RUINED_URBAN",
		"ground_tint": Color(0.70, 0.71, 0.74),
		"embank_tint": Color(0.72, 0.73, 0.76),
		"ballast_tint": Color(0.73, 0.73, 0.74),
		"horizon_tint": Color(0.80, 0.82, 0.87, 1.0),
		"prop_tint": Color(0.86, 0.87, 0.91, 1.0),
		"fog_mul": Color(0.94, 0.96, 1.02),
		"default_weather": "storm",
		"landmark": "warehouse_compound",
		"structures": ["warehouse_compound", "boxcar_wreck", "water_tower_rust"],
		"infra": ["utility_pole_fence", "rail_signal_s3"],
		"nature": ["dead_oak_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.44,
		"infra_chance": 0.34,
		"nature_chance": 0.28,
	},
	"fuel_depot": {
		"id": "fuel_depot",
		"biome_idx": 2,
		"tr_key": "BIOME_INDUSTRIAL",
		"ground_tint": Color(0.72, 0.70, 0.67),
		"embank_tint": Color(0.74, 0.71, 0.68),
		"ballast_tint": Color(0.72, 0.69, 0.66),
		"horizon_tint": Color(0.84, 0.82, 0.79, 1.0),
		"prop_tint": Color(0.91, 0.88, 0.84, 1.0),
		"fog_mul": Color(1.02, 0.97, 0.91),
		"default_weather": "fog",
		"landmark": "water_tower_rust",
		"structures": ["water_tower_rust", "warehouse_compound", "boxcar_wreck"],
		"infra": ["rail_signal_s3", "utility_pole_fence"],
		"nature": ["dead_oak_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.38,
		"infra_chance": 0.36,
		"nature_chance": 0.26,
	},
	"winter_landscape": {
		"id": "winter_landscape",
		"biome_idx": 4,
		"tr_key": "BIOME_RAIL_INFRA",
		"ground_tint": Color(0.96, 0.99, 1.04),
		"embank_tint": Color(0.94, 0.98, 1.04),
		"ballast_tint": Color(0.88, 0.91, 0.96),
		"horizon_tint": Color(0.92, 0.96, 1.02, 1.0),
		"prop_tint": Color(0.92, 0.96, 1.02, 1.0),
		"fog_mul": Color(0.95, 0.99, 1.05),
		"default_weather": "snow",
		"landmark": "rail_signal_s3",
		"structures": ["water_tower_rust", "boxcar_wreck"],
		"infra": ["rail_signal_s3", "utility_pole_fence"],
		"nature": ["spruce_cluster", "pine_snag_cluster", "dead_oak_cluster"],
		"has_marsh_water": false,
		"structure_chance": 0.20,
		"infra_chance": 0.26,
		"nature_chance": 0.64,
	},
}

const BIOME_ORDER: Array[String] = [
	"forest_railway",
	"countryside",
	"industrial_district",
	"ruined_city",
	"winter_landscape",
]

var motion_enabled: bool = true
var speed_mps: float = 12.0
var rain_enabled: bool = true
var weather_mode: String = "rain"  # "clear", "rain", "fog", "storm", "snow"
var weather_quality: int = 1
var graphics_preset: int = 1       # 0=Performance, 1=Balanced (default), 2=Quality
var train_exclusion_bounds: AABB = AABB(Vector3(-115.0, 0.2, -2.2), Vector3(135.0, 5.2, 4.4))
var current_biome_index: int = 0
var current_environment_id: String = "flooded_railway_yard"
var lock_biome_to_route: bool = false
var current_station_type: String = "forest_siding"
var current_location_id: String = "starting_siding"
var station_docked_visible: bool = true
var active_background_path: String = "res://assets/textures/p4_layer1_far_sky.png"
var route_seed: int = 53204

var _travel_x: float = 0.0
var _camera_x: float = 0.0
var _visible_half_w: float = 14.0
var _last_cam_x_synced: float = 1e9
var _last_half_w_synced: float = -1.0
var _sway_time: float = 0.0
var _brightness_exposure: float = 1.06
var _last_rain_wet_state: bool = false
var _day_light_factor: Color = Color(0.90, 0.90, 0.94, 1.0)
var _current_fog_color: Color = Color(0.22, 0.24, 0.27, 1.0)
var _current_fog_scale: float = 1.0
var _target_ground_tint: Color = Color(0.72, 0.76, 0.75)
var _target_embank_tint: Color = Color(0.76, 0.80, 0.79)
var _target_ballast_tint: Color = Color(0.72, 0.73, 0.72)
var _target_horizon_tint: Color = Color(0.82, 0.87, 0.90, 1.0)
var _target_prop_tint: Color = Color(0.86, 0.90, 0.91, 1.0)
var _cur_prop_tint: Color = Color(0.86, 0.90, 0.91, 1.0)
var _atmo_dirty: bool = true
var _max_active_interior_lights: int = 6
var _prop_density_scale: float = 0.85
var _headlights_requested: bool = false
var _is_dark_phase: bool = false
var _rain_step_toggle: bool = false
var _living_car_center_x: float = -7.8

# Layer 3/5 Chunk Pool + Layer 2 Prop Pool
var _prop_lib: RefCounted
var _chunk_stream_root: Node3D
var _chunk_pool_holder: Node3D
var _prop_pool_holder: Node3D
var _chunk_pool: Array[Node3D] = []
var _prop_pools: Dictionary = {}       # prop_id -> Array[MeshInstance3D]
var _active_chunks: Dictionary = {}    # chunk_idx -> Node3D
var _chunk_props: Dictionary = {}      # chunk_idx -> Array[{id, node, flipped, scale, depth_band}]
var _chunk_env_history: Dictionary = {}
var _total_allocated_chunks: int = 0
var _total_allocated_props: int = 0
var _recycle_count: int = 0
var _prop_recycle_count: int = 0

# Shared Layer 3/5 Ground & Railway Meshes + Materials
var _ground_mesh: PlaneMesh
var _embank_upper_mesh: ArrayMesh
var _embank_lower_mesh: QuadMesh
var _ridge_tuft_mesh: ArrayMesh
var _ballast_mesh: ArrayMesh
var _rails_mesh: ArrayMesh
var _sleeper_mm_template: MultiMesh

var _ground_mat: StandardMaterial3D
var _embankment_mat: ShaderMaterial
var _embank_skirt_mat: ShaderMaterial
var _ridge_tuft_mat: ShaderMaterial
var _ballast_mat: ShaderMaterial
var _rail_mat: ShaderMaterial
var _sleeper_mat: ShaderMaterial
var _cur_embank_tint: Color = Color(0.76, 0.80, 0.79)
var _cur_ballast_tint: Color = Color(0.46, 0.45, 0.43)

# Under-Train Contact Shadow (Ambient Occlusion strip beneath all 8 units)
var _contact_shadow_mesh: MeshInstance3D
var _contact_shadow_mat: ShaderMaterial

# Layer 1 Far Background (1 opaque unshaded draw call!)
var _horizon_plane: MeshInstance3D
var _horizon_mat: StandardMaterial3D

# Layer 4 Foreground Silhouettes (1 scrolling alpha-blended quad strictly in front of embankment & train wheels!)
var _foreground_plane: MeshInstance3D
var _foreground_mat: ShaderMaterial

var _station_lamp: OmniLight3D
var _env: Environment
var _sky_mat: ProceduralSkyMaterial
var _sun_light: DirectionalLight3D
var _fill_light: DirectionalLight3D
var _headlight_spot: SpotLight3D
var _headlight_glow: OmniLight3D
var _interior_lights: Array[Dictionary] = []

var _rain_mm: MultiMeshInstance3D
var _rain_mat: StandardMaterial3D
var _rain_pos: PackedVector3Array = PackedVector3Array()
var _rain_speed: PackedFloat32Array = PackedFloat32Array()
var _rain_len: PackedFloat32Array = PackedFloat32Array()
var _rain_zone: PackedInt32Array = PackedInt32Array()
var _dust_mm: MultiMeshInstance3D


func _ready() -> void:
	_prop_lib = PropLibraryScript.new()
	_prop_lib.build_library()

	_build_atmosphere_and_lighting()
	_init_layer3_ground_and_railway_assets()
	_build_layer1_far_sky()
	_build_under_train_contact_shadow()
	_build_layer4_foreground_silhouettes()
	_build_chunk_streamer()
	_build_rain_system()
	_build_interior_dust_motes()
	_apply_wetness_state(true)
	_apply_environment_profile("flooded_railway_yard", true)
	_update_chunk_streaming(true)


# =============================================================================
# LAYER 1: PHOTOREALISTIC FAR BACKGROUND (OPAQUE SEAMLESS SKY + HORIZON)
# =============================================================================

func _build_layer1_far_sky() -> void:
	var htex := load("res://assets/textures/p4_layer1_far_sky.png") as Texture2D
	_horizon_plane = MeshInstance3D.new()
	_horizon_plane.name = "DistantHorizonBand"
	var hmesh := QuadMesh.new()
	# Wide & tall enough to cover entire Full Train Overview and max zoom-out with zero sky gap
	hmesh.size = Vector2(560.0, 62.0)
	_horizon_plane.mesh = hmesh

	_horizon_mat = StandardMaterial3D.new()
	_horizon_mat.albedo_texture = htex
	# OPAQUE + UNSHADED = zero overdraw, zero dynamic lighting pass on background sky -> huge mobile FPS win!
	_horizon_mat.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_horizon_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_horizon_mat.albedo_color = Color(0.84, 0.87, 0.90, 1.0)
	_horizon_mat.uv1_scale = Vector3(5.2, 1.0, 1.0)
	_horizon_mat.uv1_offset = Vector3(0.0, 0.0, 0.0)
	_horizon_mat.texture_repeat = true
	_horizon_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_horizon_plane.material_override = _horizon_mat
	_horizon_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Misty forest horizon band sits naturally behind midground at y ~ 0..14m, overcast sky fills top viewport
	_horizon_plane.position = Vector3(0.0, 17.5, -48.0)
	add_child(_horizon_plane)


# =============================================================================
# UNDER-TRAIN CONTACT SHADOW (SOFT FEATHERED AO GROUNDING ALL 8 UNITS)
# =============================================================================

func _build_under_train_contact_shadow() -> void:
	_contact_shadow_mat = ShaderMaterial.new()
	_contact_shadow_mat.shader = TrainContactShadowShader
	_contact_shadow_mat.set_shader_parameter("core_opacity", 0.78)
	_contact_shadow_mat.set_shader_parameter("shadow_color", Color(0.02, 0.022, 0.026))
	_contact_shadow_mat.set_shader_parameter("unit_count", 8.0)

	_contact_shadow_mesh = MeshInstance3D.new()
	_contact_shadow_mesh.name = "UnderTrainContactShadow"
	_contact_shadow_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact_shadow_mesh.sorting_offset = 0.05
	add_child(_contact_shadow_mesh)
	_rebuild_contact_shadow_mesh(train_exclusion_bounds.position.x + 0.25, train_exclusion_bounds.end.x - 0.25, 8.0)


func _rebuild_contact_shadow_mesh(min_x: float, max_x: float, units: float) -> void:
	if _contact_shadow_mesh == null:
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Contoured 2-strip AO shadow hugging ballast top (y=0.174m, just below RAIL_TOP_Y=0.24m) and front ballast shoulder!
	# Rear-to-front top strip (z = -1.75 .. +1.50, y = 0.174m) -> UV.y maps 0.0 .. 0.78
	_add_quad_st(
		st,
		Vector3(min_x, 0.174, 1.50), Vector3(max_x, 0.174, 1.50),
		Vector3(max_x, 0.174, -1.75), Vector3(min_x, 0.174, -1.75),
		Vector3.UP, 0.0, 1.0, 0.0, 0.78
	)
	# Front sloped ballast spill strip (z = +1.50 -> +2.55, y = 0.174 -> -0.02m) -> UV.y maps 0.78 .. 1.0
	var fn := Vector3(0.0, 1.05, 0.194).normalized()
	_add_quad_st(
		st,
		Vector3(min_x, -0.02, 2.55), Vector3(max_x, -0.02, 2.55),
		Vector3(max_x, 0.174, 1.50), Vector3(min_x, 0.174, 1.50),
		fn, 0.0, 1.0, 0.78, 1.0
	)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, _contact_shadow_mat)
	_contact_shadow_mesh.mesh = mesh
	if _contact_shadow_mat != null:
		_contact_shadow_mat.set_shader_parameter("unit_count", maxf(1.0, units))


# =============================================================================
# LAYER 4: PHOTOREALISTIC FOREGROUND SILHOUETTES (WEEDS & KM POSTS)
# =============================================================================

func _build_layer4_foreground_silhouettes() -> void:
	var fg_tex := load("res://assets/textures/p4_layer4_foreground_weeds.png") as Texture2D
	_foreground_plane = MeshInstance3D.new()
	_foreground_plane.name = "ForegroundSilhouetteBand"
	var fmesh := QuadMesh.new()
	# Placed at z = +8.50m (strictly IN FRONT of foreground embankment slope z<=6.45m -> ZERO Z-buffer clipping!).
	# Accounting for 4.645-deg downward camera pitch (dz*tan=0.691m), y=-0.34m with height=3.35m projects:
	# - Dense weed base & km posts along bottom 14-18% of screen (y_proj ~ -2.10 .. -0.10m)
	# - Wispy grass tips & km-post tops overlapping lower ballast & bottom train wheel edge (y_proj ~ +0.24 .. +0.46m)
	# - Strictly below all carriage interiors (y >= 0.72m) and behind 2D HUD CanvasLayer buttons!
	fmesh.size = Vector2(150.0, 3.35)
	_foreground_plane.mesh = fmesh

	_foreground_mat = ShaderMaterial.new()
	_foreground_mat.shader = ForegroundSilhouetteShader
	if fg_tex != null:
		_foreground_mat.set_shader_parameter("albedo_tex", fg_tex)
	_foreground_mat.set_shader_parameter("uv_scale", Vector2(150.0 / FG_WEED_REPEAT_M, 1.0))
	_foreground_mat.set_shader_parameter("uv_offset", Vector2(0.0, 0.0))
	_foreground_mat.set_shader_parameter("tint_color", Color(0.32, 0.34, 0.36, 0.92))
	_foreground_mat.set_shader_parameter("bottom_fade_start", 0.78)
	_foreground_mat.set_shader_parameter("visibility_fade", 1.0)
	_foreground_plane.material_override = _foreground_mat
	_foreground_plane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_foreground_plane.sorting_offset = 0.20
	_foreground_plane.position = Vector3(0.0, -0.34, 8.50)
	add_child(_foreground_plane)


func _sync_parallax_layers() -> void:
	# Layer 1 scrolls significantly slower than railway tracks (camera-pan independent travel offset)
	if _horizon_mat != null:
		_horizon_mat.uv1_offset.x = fposmod(_travel_x * 0.00085 + _camera_x * 0.00022, 1.0)
	# Layer 4 foreground weeds scroll 1.22x FASTER than railway tracks to ground the 3D train!
	if _foreground_mat != null:
		var fg_u := fposmod((_travel_x * FG_PARALLAX_SPEED_MUL + _camera_x) / FG_WEED_REPEAT_M, 1.0)
		_foreground_mat.set_shader_parameter("uv_offset", Vector2(fg_u, 0.0))
		# Smoothly fade out as camera zooms out into Full Train Overview so overview remains unobstructed
		var vis_fade := clampf(1.0 - (_visible_half_w - 19.0) / 8.0, 0.0, 1.0)
		_foreground_mat.set_shader_parameter("visibility_fade", vis_fade)
		if _foreground_plane != null:
			_foreground_plane.visible = (vis_fade > 0.02)
	_sync_world_travel_shaders()


func _sync_world_travel_shaders() -> void:
	if _rail_mat != null:
		_rail_mat.set_shader_parameter("world_travel_x", _travel_x)
	if _sleeper_mat != null:
		_sleeper_mat.set_shader_parameter("world_travel_x", _travel_x)
	if _ballast_mat != null:
		_ballast_mat.set_shader_parameter("world_travel_x", _travel_x)
	if _embankment_mat != null:
		_embankment_mat.set_shader_parameter("world_travel_x", _travel_x)
	if _embank_skirt_mat != null:
		_embank_skirt_mat.set_shader_parameter("world_travel_x", _travel_x)


# =============================================================================
# LAYER 3 & 5: PHOTOREALISTIC GROUND EMBANKMENT + 3D RAILWAY CHUNK ASSETS
# =============================================================================

func _init_layer3_ground_and_railway_assets() -> void:
	var embank_tex := load("res://assets/textures/p4_layer3_ground_embankment.png") as Texture2D
	var ridge_tex := load("res://assets/textures/p4_layer3_ridge_tufts.png") as Texture2D
	var ballast_tex := load("res://assets/textures/track_ballast.png") as Texture2D

	# Rear ground plane behind tracks (matte dark soil/gravel blending into misty horizon)
	_ground_mat = StandardMaterial3D.new()
	_ground_mat.albedo_texture = embank_tex
	_ground_mat.albedo_color = Color(0.76, 0.77, 0.74)
	_ground_mat.roughness = 0.94
	_ground_mat.metallic = 0.0
	_ground_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	_ground_mat.uv1_scale = Vector3(1.5, 4.5, 1.0)
	_ground_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

	# Upper sculpted foreground embankment: world-locked noise/grunge breakup + bottom darkening gradient + seamless ballast transition
	_embankment_mat = ShaderMaterial.new()
	_embankment_mat.shader = WeatheredGroundShader
	if embank_tex != null:
		_embankment_mat.set_shader_parameter("albedo_tex", embank_tex)
	_embankment_mat.set_shader_parameter("tint_color", Color(0.76, 0.78, 0.76, 1.0))
	_embankment_mat.set_shader_parameter("uv_scale", Vector3(1.5, 1.0, 1.0))
	_embankment_mat.set_shader_parameter("uv_offset", Vector2(0.0, 0.0))
	_embankment_mat.set_shader_parameter("roughness_val", 0.90)
	_embankment_mat.set_shader_parameter("bottom_darken_strength", 0.46)
	_embankment_mat.set_shader_parameter("grunge_strength", 0.24)
	_embankment_mat.set_shader_parameter("top_shoulder_darken", 0.28)
	_embankment_mat.set_shader_parameter("is_ballast_bed", 0.0)

	# Continuous deep muddy soil skirt extending all the way to bottom viewport edge (zero tiling seams, zero black void)
	_embank_skirt_mat = ShaderMaterial.new()
	_embank_skirt_mat.shader = WeatheredGroundShader
	if embank_tex != null:
		_embank_skirt_mat.set_shader_parameter("albedo_tex", embank_tex)
	_embank_skirt_mat.set_shader_parameter("tint_color", Color(0.70, 0.72, 0.70, 1.0))
	_embank_skirt_mat.set_shader_parameter("uv_scale", Vector3(1.5, 0.46, 1.0))
	_embank_skirt_mat.set_shader_parameter("uv_offset", Vector2(0.0, 0.52))
	_embank_skirt_mat.set_shader_parameter("roughness_val", 0.95)
	_embank_skirt_mat.set_shader_parameter("bottom_darken_strength", 0.48)
	_embank_skirt_mat.set_shader_parameter("grunge_strength", 0.24)
	_embank_skirt_mat.set_shader_parameter("top_shoulder_darken", 0.0)
	_embank_skirt_mat.set_shader_parameter("is_ballast_bed", 0.0)

	# Crisp dry grass tufts along track/embankment rear crest (seamless bridge into midground)
	_ridge_tuft_mat = ShaderMaterial.new()
	_ridge_tuft_mat.shader = CutoutShader
	if ridge_tex != null:
		_ridge_tuft_mat.set_shader_parameter("albedo_tex", ridge_tex)
	_ridge_tuft_mat.set_shader_parameter("tint_color", Color(0.86, 0.88, 0.86, 1.0))
	_ridge_tuft_mat.set_shader_parameter("fog_color", Color(0.24, 0.27, 0.30, 1.0))
	_ridge_tuft_mat.set_shader_parameter("fog_blend", 0.08)
	_ridge_tuft_mat.set_shader_parameter("alpha_cutout", 0.28)
	_ridge_tuft_mat.set_shader_parameter("ground_contact_darken", 0.14)

	# Dark weathered crushed-stone ballast bed embedding the sleepers & sloping smoothly into the embankment
	_ballast_mat = ShaderMaterial.new()
	_ballast_mat.shader = WeatheredGroundShader
	if ballast_tex != null:
		_ballast_mat.set_shader_parameter("albedo_tex", ballast_tex)
	_ballast_mat.set_shader_parameter("tint_color", Color(0.42, 0.41, 0.39, 1.0))
	_ballast_mat.set_shader_parameter("uv_scale", Vector3(6.0, 1.0, 1.0))
	_ballast_mat.set_shader_parameter("uv_offset", Vector2(0.0, 0.0))
	_ballast_mat.set_shader_parameter("roughness_val", 0.92)
	_ballast_mat.set_shader_parameter("bottom_darken_strength", 0.0)
	_ballast_mat.set_shader_parameter("grunge_strength", 0.22)
	_ballast_mat.set_shader_parameter("top_shoulder_darken", 0.0)
	_ballast_mat.set_shader_parameter("is_ballast_bed", 1.0)

	# Weathered rusted steel rails: #3a2e28 iron-brown sides + subtle dull-metallic polished running head on top
	_rail_mat = ShaderMaterial.new()
	_rail_mat.shader = WeatheredRailShader
	_rail_mat.set_shader_parameter("rust_side_color", Color(0.227, 0.180, 0.157))  # #3a2e28
	_rail_mat.set_shader_parameter("rail_head_color", Color(0.41, 0.395, 0.38))
	_rail_mat.set_shader_parameter("wetness", 0.35)

	# Weathered dark timber / stained concrete sleepers (#2b2623 base) with world-locked per-tie color & roughness variation!
	_sleeper_mat = ShaderMaterial.new()
	_sleeper_mat.shader = WeatheredSleeperShader
	if embank_tex != null:
		_sleeper_mat.set_shader_parameter("grain_tex", embank_tex)
	_sleeper_mat.set_shader_parameter("base_tie_color", Color(0.169, 0.149, 0.137))  # #2b2623
	_sleeper_mat.set_shader_parameter("wetness", 0.35)

	# 1. Rear ground plane behind tracks (z in [-56 .. +2.6], y = -0.04m)
	_ground_mesh = PlaneMesh.new()
	_ground_mesh.size = Vector2(CHUNK_WIDTH, 58.6)
	_ground_mesh.material = _ground_mat

	# 2A. Sculpted Photorealistic Upper Embankment Slope (z = +2.05 -> +6.45, y = 0.02 -> -2.35)
	_embank_upper_mesh = _build_upper_embankment_mesh(CHUNK_WIDTH, _embankment_mat)

	# 2B. Continuous Deep Mud Embankment Skirt (y = -2.30 -> -78.0, covers 100% of lower screen at any zoom!)
	_embank_lower_mesh = QuadMesh.new()
	_embank_lower_mesh.size = Vector2(CHUNK_WIDTH, 77.0)
	_embank_lower_mesh.material = _embank_skirt_mat

	# 2C. Seamless Dry Grass Crest Strip along rear ballast shoulder (z = -2.35, y = -0.05 -> +1.18)
	_ridge_tuft_mesh = _build_ridge_tuft_mesh(CHUNK_WIDTH, _ridge_tuft_mat)

	# 3. Raised Dark Crushed-Stone Ballast Bed (y_top=0.146m embeds sleepers, naturally sloped into embankment!)
	_ballast_mesh = _build_trapezoid_prism_mesh(CHUNK_WIDTH, -0.06, 0.146, 5.6, 3.05, _ballast_mat)

	# 4. Seamless Dual 3D Weathered Steel Rails (top strictly flush at RAIL_TOP_Y = 0.240m)
	_rails_mesh = _build_dual_rails_mesh(CHUNK_WIDTH, RAIL_TOP_Y, 0.125, 0.085, RAIL_GAUGE * 0.5, _rail_mat)

	# 5. MultiMesh Sleepers Template: thicker dark weathered ties (#2b2623) partially sunk into ballast with organic variation
	var sleeper_box := BoxMesh.new()
	sleeper_box.size = Vector3(0.27, 0.115, 2.52)
	sleeper_box.material = _sleeper_mat
	_sleeper_mm_template = MultiMesh.new()
	_sleeper_mm_template.transform_format = MultiMesh.TRANSFORM_3D
	_sleeper_mm_template.use_colors = true
	_sleeper_mm_template.mesh = sleeper_box
	_sleeper_mm_template.instance_count = SLEEPERS_PER_CHUNK
	var sl_rng := RandomNumberGenerator.new()
	sl_rng.seed = 20260532
	var base_tie := Color(0.169, 0.149, 0.137)  # #2b2623 weathered dark timber/stained concrete
	for i in range(SLEEPERS_PER_CHUNK):
		var sx := (float(i) + 0.5) * SLEEPER_SPACING + sl_rng.randf_range(-0.015, 0.015)
		# Lower ~0.085m sunk physically inside raised ballast (y_top=0.146m), top peeks cleanly at ~0.162m under rail foot!
		var sy := 0.105 + sl_rng.randf_range(-0.008, 0.007)
		var sz := sl_rng.randf_range(-0.022, 0.022)
		var yaw := deg_to_rad(sl_rng.randf_range(-1.3, 1.3))
		var sc_x := sl_rng.randf_range(0.94, 1.07)
		_sleeper_mm_template.set_instance_transform(
			i, Transform3D(Basis.from_euler(Vector3(0.0, yaw, 0.0)).scaled(Vector3(sc_x, 1.0, 1.0)), Vector3(sx, sy, sz))
		)
		# Subtle per-sleeper weathered color & oil/concrete stain variation (eliminates uniform black dashes!)
		var lum := sl_rng.randf_range(0.82, 1.28)
		var warm := sl_rng.randf_range(-0.022, 0.024)
		var tie_col := Color(
			clampf(base_tie.r * lum + warm, 0.08, 0.34),
			clampf(base_tie.g * lum + warm * 0.4, 0.07, 0.32),
			clampf(base_tie.b * lum - warm * 0.5, 0.07, 0.31),
			1.0
		)
		_sleeper_mm_template.set_instance_color(i, tie_col)


func _add_quad_st(st: SurfaceTool, p0: Vector3, p1: Vector3, p2: Vector3, p3: Vector3, n: Vector3, u0: float, u1: float, v0: float, v1: float) -> void:
	st.set_normal(n)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(p0)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(p2)
	st.set_uv(Vector2(u1, v1)); st.add_vertex(p1)
	st.set_uv(Vector2(u0, v1)); st.add_vertex(p0)
	st.set_uv(Vector2(u0, v0)); st.add_vertex(p3)
	st.set_uv(Vector2(u1, v0)); st.add_vertex(p2)


func _build_upper_embankment_mesh(span_x: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Maps top half of p4_layer3_ground_embankment.png (gravel + muddy puddles) seamlessly tucked under the sloped ballast shoulder!
	var n := Vector3(0.0, 4.40, 2.37).normalized()
	_add_quad_st(st, Vector3(0.0, -2.35, 6.45), Vector3(span_x, -2.35, 6.45), Vector3(span_x, 0.02, 2.05), Vector3(0.0, 0.02, 2.05), n, 0.0, 1.0, 0.0, 0.54)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_ridge_tuft_mesh(span_x: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_quad_st(st, Vector3(0.0, -0.06, -2.35), Vector3(span_x, -0.06, -2.35), Vector3(span_x, 1.24, -2.35), Vector3(0.0, 1.24, -2.35), Vector3.BACK, 0.0, 1.5, 0.0, 1.0)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_trapezoid_prism_mesh(span_x: float, y_bot: float, y_top: float, bot_w: float, top_w: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hb := bot_w * 0.5; var ht := top_w * 0.5
	var slope_dy := y_top - y_bot; var slope_dz := hb - ht
	var fn := Vector3(0.0, slope_dz, slope_dy).normalized()
	_add_quad_st(st, Vector3(0.0, y_bot, hb), Vector3(span_x, y_bot, hb), Vector3(span_x, y_top, ht), Vector3(0.0, y_top, ht), fn, 0.0, 1.0, 0.72, 1.0)
	_add_quad_st(st, Vector3(0.0, y_top, ht), Vector3(span_x, y_top, ht), Vector3(span_x, y_top, -ht), Vector3(0.0, y_top, -ht), Vector3.UP, 0.0, 1.0, 0.14, 0.86)
	var rn := Vector3(0.0, slope_dz, -slope_dy).normalized()
	_add_quad_st(st, Vector3(span_x, y_bot, -hb), Vector3(0.0, y_bot, -hb), Vector3(0.0, y_top, -ht), Vector3(span_x, y_top, -ht), rn, 0.0, 1.0, 0.0, 0.28)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


func _build_dual_rails_mesh(span_x: float, top_y: float, rail_h: float, rail_w: float, half_gauge: float, mat: Material) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var y0 := top_y - rail_h; var y1 := top_y; var hw := rail_w * 0.5
	for side in [-1.0, 1.0]:
		var cz: float = float(side) * half_gauge
		var zf := cz + hw; var zb := cz - hw
		_add_quad_st(st, Vector3(0.0, y0, zf), Vector3(span_x, y0, zf), Vector3(span_x, y1, zf), Vector3(0.0, y1, zf), Vector3.BACK, 0.0, 1.0, 0.0, 1.0)
		_add_quad_st(st, Vector3(0.0, y1, zf), Vector3(span_x, y1, zf), Vector3(span_x, y1, zb), Vector3(0.0, y1, zb), Vector3.UP, 0.0, 1.0, 0.0, 1.0)
		_add_quad_st(st, Vector3(span_x, y0, zb), Vector3(0.0, y0, zb), Vector3(0.0, y1, zb), Vector3(span_x, y1, zb), Vector3.FORWARD, 0.0, 1.0, 0.0, 1.0)
	var mesh := st.commit()
	if mesh.get_surface_count() > 0:
		mesh.surface_set_material(0, mat)
	return mesh


# =============================================================================
# DETERMINISTIC POOLED CHUNK + LAYER 2 PHOTOREALISTIC MIDGROUND SPAWNER
# =============================================================================

func _build_chunk_streamer() -> void:
	_chunk_pool_holder = Node3D.new()
	_chunk_pool_holder.name = "RailwayChunkPool"
	_chunk_pool_holder.visible = false
	add_child(_chunk_pool_holder)

	_prop_pool_holder = Node3D.new()
	_prop_pool_holder.name = "SceneryPropPool"
	_prop_pool_holder.visible = false
	add_child(_prop_pool_holder)

	_chunk_stream_root = Node3D.new()
	_chunk_stream_root.name = "RailwayChunkStream"
	add_child(_chunk_stream_root)

	_station_lamp = OmniLight3D.new()
	_station_lamp.name = "StationPlatformLamp"
	_station_lamp.light_color = Color(0.95, 0.78, 0.52)
	_station_lamp.light_energy = 1.15
	_station_lamp.omni_range = 8.0
	_station_lamp.shadow_enabled = false
	_station_lamp.visible = false
	_station_lamp.position = Vector3(_living_car_center_x, 3.3, -3.4)
	add_child(_station_lamp)


func _create_pooled_chunk_node() -> Node3D:
	var croot := Node3D.new()
	croot.name = "RailwayChunkTemplate_%d" % _total_allocated_chunks
	_total_allocated_chunks += 1

	var ground := MeshInstance3D.new()
	ground.name = "WeatheredGround"
	ground.mesh = _ground_mesh
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ground.position = Vector3(CHUNK_WIDTH * 0.5, -0.04, -26.7)
	croot.add_child(ground)

	var embank_up := MeshInstance3D.new()
	embank_up.name = "ForegroundEmbankmentSlope"
	embank_up.mesh = _embank_upper_mesh
	embank_up.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	croot.add_child(embank_up)

	var embank := MeshInstance3D.new()
	embank.name = "ForegroundEmbankment"
	embank.mesh = _embank_lower_mesh
	embank.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Meets ForegroundEmbankmentSlope cleanly at (y=-2.20, z=+6.40) -> drops to y=-78.0 (zero black void!)
	embank.position = Vector3(CHUNK_WIDTH * 0.5, -40.10, 13.08)
	embank.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	croot.add_child(embank)

	var ridge := MeshInstance3D.new()
	ridge.name = "EmbankmentRidgeTufts"
	ridge.mesh = _ridge_tuft_mesh
	ridge.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	croot.add_child(ridge)

	var ballast := MeshInstance3D.new()
	ballast.name = "TrackBallast"
	ballast.mesh = _ballast_mesh
	ballast.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	croot.add_child(ballast)

	var sleepers := MultiMeshInstance3D.new()
	sleepers.name = "RailwaySleepers"
	sleepers.multimesh = _sleeper_mm_template
	sleepers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	croot.add_child(sleepers)

	var rails := MeshInstance3D.new()
	rails.name = "SteelRails"
	rails.mesh = _rails_mesh
	rails.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	croot.add_child(rails)

	var props_root := Node3D.new()
	props_root.name = "BiomeProps"
	croot.add_child(props_root)

	return croot


func _acquire_prop(mesh_key: String) -> MeshInstance3D:
	if _prop_pools.has(mesh_key):
		var pool: Array = _prop_pools[mesh_key]
		if not pool.is_empty():
			var reused: MeshInstance3D = pool.pop_back()
			if reused.get_parent() != null:
				reused.get_parent().remove_child(reused)
			reused.visible = true
			return reused
	var mesh: ArrayMesh = _prop_lib.get_mesh(mesh_key)
	if mesh == null:
		return null
	var mi := MeshInstance3D.new()
	mi.name = "Prop_%s_%d" % [mesh_key, _total_allocated_props]
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_total_allocated_props += 1
	return mi


func _spawn_chunk_prop(
	proot: Node3D,
	props_out: Array,
	base_prop_id: String,
	pos: Vector3,
	sc: float = 1.0,
	flip_h: bool = false,
	far_depth: bool = false
) -> void:
	var mesh_key := (base_prop_id + "_far") if (far_depth and _prop_lib.get_mesh(base_prop_id + "_far") != null) else base_prop_id
	var mi := _acquire_prop(mesh_key)
	if mi == null:
		return
	var eff_flip := flip_h and bool(_prop_lib.is_flip_allowed(base_prop_id))
	var sx := -sc if eff_flip else sc
	# Bottom edge strictly aligned to pos.y (ground plane) regardless of scale or flip_h!
	mi.transform = Transform3D(Basis.from_scale(Vector3(sx, sc, sc)), pos)
	proot.add_child(mi)
	props_out.append({
		"id": base_prop_id,
		"mesh_key": mesh_key,
		"node": mi,
		"flipped": eff_flip,
		"scale": sc,
		"far": far_depth,
	})


func _hash_chunk_seed(chunk_idx: int, env_id: String) -> int:
	var h := int(route_seed) * 73856093
	h = h ^ (chunk_idx * 19349663)
	h = h ^ (env_id.hash() * 83492791)
	return absi(h) + 29


func _populate_chunk_scenery(chunk_idx: int, croot: Node3D) -> void:
	var proot: Node3D = croot.get_node_or_null("BiomeProps") as Node3D
	if proot == null:
		return
	var env_id: String = str(_chunk_env_history.get(chunk_idx, current_environment_id))
	if not _chunk_env_history.has(chunk_idx):
		_chunk_env_history[chunk_idx] = env_id
	var cfg: Dictionary = ENV_CONFIGS.get(env_id, ENV_CONFIGS["forest_railway"])

	var rng := RandomNumberGenerator.new()
	rng.seed = _hash_chunk_seed(chunk_idx, env_id)
	var props_out: Array = []

	var chunk_world_start := float(chunk_idx) * CHUNK_WIDTH - _travel_x
	var is_arrival_chunk := station_docked_visible and (chunk_world_start <= _living_car_center_x + 4.0 and chunk_world_start + CHUNK_WIDTH >= _living_car_center_x - 4.0)

	var structures: Array = cfg.get("structures", [])
	var infras: Array = cfg.get("infra", [])
	var natures: Array = cfg.get("nature", [])

	var dens := _prop_density_scale
	var ground_y := -0.05

	# 1. Arrival Landmark & Station Platform when docked at a railway map location
	if is_arrival_chunk:
		var lm_id := str(cfg.get("landmark", "water_tower_rust"))
		if env_id in ["abandoned_station", "industrial_district", "ruined_city", "fuel_depot"]:
			_spawn_chunk_prop(proot, props_out, "station_platform", Vector3(12.0, -0.04, -3.55), 1.0, false, false)
		_spawn_chunk_prop(proot, props_out, lm_id, Vector3(12.0, ground_y, -6.2), 1.0, false, false)
		if not infras.is_empty():
			_spawn_chunk_prop(proot, props_out, "rail_signal_s3", Vector3(21.5, ground_y, -4.5), 0.96, false, false)
		if bool(cfg.get("has_marsh_water", false)):
			_spawn_chunk_prop(proot, props_out, "marsh_water_patch", Vector3(5.5, -0.02, -4.4), 1.0, false, false)
		_chunk_props[chunk_idx] = props_out
		return

	# 2. Weighted Anti-Repetition Midground Distribution (leaving natural breathing gaps!)
	#    ~25-30% structures (preventing adjacent warehouse clutter via chunk_idx gating)
	#    ~60% trees, utility poles, signals & open breathing space
	var struct_roll := rng.randf()
	var struct_chance := float(cfg.get("structure_chance", 0.28)) * (0.72 if dens < 0.70 else (1.15 if graphics_preset >= 2 else 1.0))
	var spawned_large_struct := false

	if not structures.is_empty() and struct_roll < struct_chance and (posmod(chunk_idx, 2) == 0 or struct_roll < struct_chance * 0.50):
		var sid := str(structures[rng.randi() % structures.size()])
		var s_sc := rng.randf_range(0.88, 1.12)
		var s_flip := rng.randf() < 0.50
		var s_far := rng.randf() < 0.35
		var s_z := rng.randf_range(-10.5, -13.6) if s_far else rng.randf_range(-5.8, -7.8)
		var s_x := rng.randf_range(7.0, 17.0)
		_spawn_chunk_prop(proot, props_out, sid, Vector3(s_x, ground_y, s_z), s_sc, s_flip, s_far)
		spawned_large_struct = (sid == "warehouse_compound")

	# 3. Railway Infrastructure (utility poles + torn chainlink fences or signal S-3)
	if not infras.is_empty() and rng.randf() < minf(0.85, float(cfg.get("infra_chance", 0.34)) * (0.80 if dens < 0.70 else (1.20 if graphics_preset >= 2 else 1.05))):
		var iid := str(infras[rng.randi() % infras.size()])
		var i_sc := rng.randf_range(0.90, 1.10)
		var i_flip := rng.randf() < 0.50
		var i_x := rng.randf_range(2.2, 6.2) if spawned_large_struct else rng.randf_range(3.0, 21.0)
		var i_z := rng.randf_range(-4.5, -5.8)
		_spawn_chunk_prop(proot, props_out, iid, Vector3(i_x, ground_y, i_z), i_sc, i_flip, false)

	# 4. Natural Photorealistic Tree Clusters (dead oak, spruce, Scots pine + snag)
	#    Includes both Near-Midground and Far-Midground depth planes with stronger fog on farther props!
	if not natures.is_empty():
		var nat_chance := minf(0.92, float(cfg.get("nature_chance", 0.58)) * (0.78 if dens < 0.70 else (1.22 if graphics_preset >= 2 else 1.05)))
		if rng.randf() < nat_chance:
			var nid1 := str(natures[rng.randi() % natures.size()])
			var n1_sc := rng.randf_range(0.87, 1.14)
			var n1_flip := rng.randf() < 0.50
			var n1_x := rng.randf_range(1.8, 7.5) if spawned_large_struct else rng.randf_range(2.0, 12.0)
			var n1_z := rng.randf_range(-4.9, -6.9)
			_spawn_chunk_prop(proot, props_out, nid1, Vector3(n1_x, ground_y, n1_z), n1_sc, n1_flip, false)

		# Secondary far-midground silhouette cluster (adds rich 2.5D parallax depth on Balanced & Quality!)
		if dens >= 0.75 and rng.randf() < minf(0.88, nat_chance * (0.95 if graphics_preset >= 2 else 0.72)):
			var nid2 := str(natures[rng.randi() % natures.size()])
			var n2_sc := rng.randf_range(0.92, 1.15)
			var n2_flip := rng.randf() < 0.50
			var n2_x := rng.randf_range(12.5, 22.2)
			var n2_z := rng.randf_range(-10.2, -14.8)
			_spawn_chunk_prop(proot, props_out, nid2, Vector3(n2_x, ground_y, n2_z), n2_sc, n2_flip, true)

		# Quality preset adds an extra far-depth silhouette cluster for dense atmospheric horizon layering
		if graphics_preset >= 2 and not spawned_large_struct and rng.randf() < minf(0.85, nat_chance * 0.78 + 0.18):
			var nid3 := str(natures[rng.randi() % natures.size()])
			_spawn_chunk_prop(
				proot, props_out, nid3,
				Vector3(rng.randf_range(5.0, 19.0), ground_y, rng.randf_range(-12.5, -16.2)),
				rng.randf_range(0.95, 1.15), rng.randf() < 0.50, true
			)

	# Keep natural breathing gaps (~25% open chunks), but prevent consecutive 48m empty voids!
	if props_out.is_empty() and posmod(chunk_idx, 2) == 0:
		var fallback_pool: Array = natures if not natures.is_empty() else infras
		if not fallback_pool.is_empty():
			var fid := str(fallback_pool[rng.randi() % fallback_pool.size()])
			_spawn_chunk_prop(
				proot, props_out, fid,
				Vector3(rng.randf_range(5.0, 19.0), ground_y, rng.randf_range(-6.2, -11.8)),
				rng.randf_range(0.90, 1.12), rng.randf() < 0.50, dens >= 0.75
			)

	# 5. Flooded Railway Yard Reflective Marsh Water Puddles
	if bool(cfg.get("has_marsh_water", false)) and rng.randf() < 0.78:
		_spawn_chunk_prop(
			proot, props_out, "marsh_water_patch",
			Vector3(rng.randf_range(4.0, 20.0), -0.02, rng.randf_range(-4.2, -7.8)),
			rng.randf_range(0.85, 1.25), false, false
		)

	_chunk_props[chunk_idx] = props_out


func _release_chunk_props(chunk_idx: int) -> void:
	if not _chunk_props.has(chunk_idx):
		return
	var props: Array = _chunk_props[chunk_idx]
	for entry in props:
		var mkey := str(entry["mesh_key"])
		var mi: MeshInstance3D = entry["node"]
		if is_instance_valid(mi):
			if mi.get_parent() != null:
				mi.get_parent().remove_child(mi)
			mi.visible = false
			_prop_pool_holder.add_child(mi)
			if not _prop_pools.has(mkey):
				_prop_pools[mkey] = []
			(_prop_pools[mkey] as Array).append(mi)
			_prop_recycle_count += 1
	_chunk_props.erase(chunk_idx)


func _acquire_chunk(chunk_idx: int) -> Node3D:
	var croot: Node3D
	if _chunk_pool.is_empty():
		croot = _create_pooled_chunk_node()
	else:
		croot = _chunk_pool.pop_back()
		if croot.get_parent() != null:
			croot.get_parent().remove_child(croot)
	croot.name = "RailwayChunk_%d" % chunk_idx
	croot.position = Vector3(float(chunk_idx) * CHUNK_WIDTH - _travel_x, 0.0, 0.0)
	croot.visible = true
	_chunk_stream_root.add_child(croot)
	_populate_chunk_scenery(chunk_idx, croot)
	return croot


func _release_chunk(chunk_idx: int) -> void:
	if not _active_chunks.has(chunk_idx):
		return
	_release_chunk_props(chunk_idx)
	var croot: Node3D = _active_chunks[chunk_idx]
	_active_chunks.erase(chunk_idx)
	if is_instance_valid(croot):
		if croot.get_parent() != null:
			croot.get_parent().remove_child(croot)
		croot.visible = false
		_chunk_pool_holder.add_child(croot)
		_chunk_pool.append(croot)
		_recycle_count += 1


func _clear_all_chunks(clear_history: bool = false) -> void:
	var keys := _active_chunks.keys().duplicate()
	for k in keys:
		_release_chunk(int(k))
	if clear_history:
		_chunk_env_history.clear()


func _update_chunk_streaming(force_rebuild: bool = false) -> void:
	if _chunk_stream_root == null:
		return
	if force_rebuild:
		_clear_all_chunks(false)

	var train_min_x := train_exclusion_bounds.position.x - 24.0
	var train_max_x := train_exclusion_bounds.end.x + 28.0
	var cam_min_x := _camera_x - _visible_half_w - 30.0
	var cam_max_x := _camera_x + _visible_half_w + 36.0
	var win_min_local := minf(train_min_x, cam_min_x)
	var win_max_local := maxf(train_max_x, cam_max_x)

	var min_idx := int(floor((win_min_local + _travel_x) / CHUNK_WIDTH))
	var max_idx := int(floor((win_max_local + _travel_x) / CHUNK_WIDTH))

	var existing := _active_chunks.keys().duplicate()
	for k in existing:
		var cidx := int(k)
		if cidx < min_idx - 1 or cidx > max_idx + 1:
			_release_chunk(cidx)

	for cidx in range(min_idx, max_idx + 1):
		if not _active_chunks.has(cidx):
			_active_chunks[cidx] = _acquire_chunk(cidx)

	for ck in _active_chunks.keys():
		var cidx := int(ck)
		var croot: Node3D = _active_chunks[ck]
		croot.position.x = float(cidx) * CHUNK_WIDTH - _travel_x


func get_streaming_stats() -> Dictionary:
	var min_wx := 1e9
	var max_wx := -1e9
	var active_props := 0
	var flipped_props := 0
	var far_props := 0
	var struct_props := 0
	for ck in _active_chunks.keys():
		var croot: Node3D = _active_chunks[ck]
		min_wx = minf(min_wx, croot.position.x)
		max_wx = maxf(max_wx, croot.position.x + CHUNK_WIDTH)
		if _chunk_props.has(ck):
			for pe in (_chunk_props[ck] as Array):
				active_props += 1
				if bool(pe.get("flipped", false)):
					flipped_props += 1
				if bool(pe.get("far", false)):
					far_props += 1
				var pid := str(pe.get("id", ""))
				if pid in ["warehouse_compound", "water_tower_rust", "boxcar_wreck"]:
					struct_props += 1
	return {
		"active_chunks": _active_chunks.size(),
		"pooled_idle_chunks": _chunk_pool.size(),
		"total_allocated_chunks": _total_allocated_chunks,
		"recycle_count": _recycle_count,
		"active_props": active_props,
		"flipped_props": flipped_props,
		"far_props": far_props,
		"struct_props": struct_props,
		"prop_recycle_count": _prop_recycle_count,
		"environment_id": current_environment_id,
		"graphics_preset": graphics_preset,
		"travel_x": _travel_x,
		"coverage_min_x": min_wx if not _active_chunks.is_empty() else 0.0,
		"coverage_max_x": max_wx if not _active_chunks.is_empty() else 0.0,
	}


# =============================================================================
# 8 LOCATION-BASED BIOME RESOLVER & SAVE/LOAD CONTINUITY
# =============================================================================

func resolve_environment_id(location_id: String, location_type: String, biome_id: String, is_docked: bool) -> String:
	if is_docked:
		match location_id:
			"starting_siding": return "flooded_railway_yard"
			"ashford_station": return "abandoned_station"
			"pinecrest_overpass": return "forest_railway"
			"industrial_freight_depot": return "industrial_district"
			"rural_farming_settlement": return "countryside"
			"diesel_fuel_depot": return "fuel_depot"
			"abandoned_hospital", "blackwood_town", "evacuation_center": return "ruined_city"
		match location_type:
			"fuel_storage": return "fuel_depot"
			"industrial_depot": return "industrial_district"
			"abandoned_station": return "abandoned_station"
			"rural_settlement": return "countryside"
			"hospital_district", "urban_outskirts", "evacuation_center": return "ruined_city"
			"mountain_pass", "winter_outpost": return "winter_landscape"
			"forest_siding": return "flooded_railway_yard" if biome_id == "rail_infra" else "forest_railway"

	match biome_id:
		"dead_forest": return "forest_railway"
		"countryside": return "countryside"
		"industrial": return "industrial_district"
		"ruined_urban": return "ruined_city"
		"rail_infra": return "winter_landscape"
	if ENV_CONFIGS.has(biome_id):
		return biome_id
	return "forest_railway"


func set_station_environment(location_type: String, biome_id: String, is_docked: bool, location_id: String = "") -> void:
	lock_biome_to_route = true
	current_station_type = location_type
	if location_id != "":
		current_location_id = location_id
	var was_docked := station_docked_visible
	station_docked_visible = is_docked
	var target_env := resolve_environment_id(location_id, location_type, biome_id, is_docked)
	var env_changed := (target_env != current_environment_id)
	_apply_environment_profile(target_env, is_docked)

	if is_docked:
		route_seed = absi((location_id if location_id != "" else (location_type + "_" + target_env)).hash()) % 100000 + 101
		_chunk_env_history.clear()
		_update_chunk_streaming(true)
	elif was_docked and not is_docked:
		_update_chunk_streaming(false)
	elif env_changed:
		_update_chunk_streaming(false)

	if _station_lamp != null:
		_station_lamp.position.x = _living_car_center_x
		_station_lamp.visible = is_docked and _is_dark_phase and (target_env in ["abandoned_station", "industrial_district", "ruined_city", "fuel_depot"])


func _apply_environment_profile(env_id: String, immediate: bool = false) -> void:
	if not ENV_CONFIGS.has(env_id):
		env_id = "forest_railway"
	current_environment_id = env_id
	var cfg: Dictionary = ENV_CONFIGS[env_id]
	current_biome_index = int(cfg.get("biome_idx", 0))
	_target_ground_tint = cfg["ground_tint"]
	_target_embank_tint = cfg["embank_tint"]
	_target_ballast_tint = cfg["ballast_tint"]
	_target_horizon_tint = cfg["horizon_tint"]
	_target_prop_tint = cfg.get("prop_tint", Color(0.90, 0.90, 0.90, 1.0))
	_atmo_dirty = true
	if immediate:
		if _ground_mat != null: _ground_mat.albedo_color = _target_ground_tint
		_cur_embank_tint = _target_embank_tint
		_cur_ballast_tint = _target_ballast_tint * 0.58
		_push_ground_shader_tints()
		if _horizon_mat != null:
			_horizon_mat.albedo_color = Color(_target_horizon_tint.r * _day_light_factor.r, _target_horizon_tint.g * _day_light_factor.g, _target_horizon_tint.b * _day_light_factor.b, 1.0)
		_cur_prop_tint = _target_prop_tint
		_push_cutout_atmosphere()


func _push_ground_shader_tints() -> void:
	if _embankment_mat != null:
		_embankment_mat.set_shader_parameter("tint_color", Color(_cur_embank_tint.r, _cur_embank_tint.g, _cur_embank_tint.b, 1.0))
	if _embank_skirt_mat != null:
		_embank_skirt_mat.set_shader_parameter("tint_color", Color(_cur_embank_tint.r * 0.90, _cur_embank_tint.g * 0.90, _cur_embank_tint.b * 0.90, 1.0))
	if _ballast_mat != null:
		_ballast_mat.set_shader_parameter("tint_color", Color(_cur_ballast_tint.r, _cur_ballast_tint.g, _cur_ballast_tint.b, 1.0))


func _push_cutout_atmosphere() -> void:
	var eff_tint := Color(
		_cur_prop_tint.r * _day_light_factor.r,
		_cur_prop_tint.g * _day_light_factor.g,
		_cur_prop_tint.b * _day_light_factor.b,
		1.0
	)
	if _prop_lib != null:
		_prop_lib.update_atmosphere(eff_tint, _current_fog_color, _current_fog_scale)
	if _ridge_tuft_mat != null:
		_ridge_tuft_mat.set_shader_parameter("tint_color", eff_tint)
		_ridge_tuft_mat.set_shader_parameter("fog_color", _current_fog_color)
	if _foreground_mat != null:
		# Moody dark desaturated foreground silhouette tint adapting cleanly across Dawn/Day/Sunset/Night
		var fg_lum := clampf(0.18 + _day_light_factor.g * 0.24, 0.15, 0.42)
		_foreground_mat.set_shader_parameter("tint_color", Color(fg_lum * 0.94, fg_lum * 0.97, fg_lum * 1.02, 0.92))


func export_travel_state() -> Dictionary:
	return {
		"travel_x": _travel_x,
		"environment_id": current_environment_id,
		"route_seed": route_seed,
		"weather_mode": weather_mode,
		"rain_enabled": rain_enabled,
		"station_type": current_station_type,
		"location_id": current_location_id,
		"is_docked": station_docked_visible,
	}


func import_travel_state(data: Dictionary) -> void:
	if data.is_empty():
		return
	_travel_x = maxf(0.0, float(data.get("travel_x", _travel_x)))
	route_seed = int(data.get("route_seed", route_seed))
	current_station_type = str(data.get("station_type", current_station_type))
	current_location_id = str(data.get("location_id", current_location_id))
	station_docked_visible = bool(data.get("is_docked", station_docked_visible))
	var eid := str(data.get("environment_id", current_environment_id))
	if ENV_CONFIGS.has(eid):
		_apply_environment_profile(eid, true)
	if data.has("weather_mode"):
		set_weather_profile(str(data["weather_mode"]))
	if data.has("rain_enabled"):
		rain_enabled = bool(data["rain_enabled"])
	_chunk_env_history.clear()
	_sync_parallax_layers()
	_update_chunk_streaming(true)


# =============================================================================
# TRAIN CONFIGURATION, CAMERA SYNC, LIGHTING, PRESETS & WEATHER
# =============================================================================

func configure_for_train_assembly(train_assembly: Node) -> void:
	if train_assembly == null:
		return
	var combined: AABB = train_assembly.get_combined_bounds()
	train_exclusion_bounds = combined.grow(0.32)
	var living_b: AABB = train_assembly.get_car_bounds("living_double_decker")
	if living_b.size.length() > 0.1:
		_living_car_center_x = living_b.get_center().x

	for item in _interior_lights:
		var l: Node = item["light"]
		if is_instance_valid(l):
			l.queue_free()
	_interior_lights.clear()

	var order: Array = train_assembly.get_car_order()
	var idx := 0
	for cid in order:
		var car_id := str(cid)
		var info: Dictionary = train_assembly.get_car_info(car_id)
		if info.is_empty():
			continue
		var b: AABB = info["bounds"]
		var cx := b.get_center().x; var clen := b.size.x; var y0 := b.position.y; var ch := b.size.y
		if car_id == "locomotive":
			_add_interior_lamp("Loco_EngineLamp", Vector3(cx - clen * 0.08, y0 + ch * 0.68, 0.72), Color(0.98, 0.80, 0.56), 1.95, 7.2, 6.2, 0.025, idx); idx += 1
			_add_interior_lamp("Loco_CabinLamp", Vector3(cx + clen * 0.32, y0 + ch * 0.72, 0.72), Color(0.97, 0.86, 0.68), 1.75, 5.8, 2.4, 0.015, idx); idx += 1
		elif car_id == "living_double_decker":
			_add_interior_lamp("DD_LowerWestLamp", Vector3(cx - clen * 0.22, y0 + ch * 0.40, 0.68), Color(0.98, 0.80, 0.58), 1.72, 6.8, 5.4, 0.025, idx); idx += 1
			_add_interior_lamp("DD_LowerEastLamp", Vector3(cx + clen * 0.24, y0 + ch * 0.42, 0.68), Color(0.96, 0.85, 0.68), 1.66, 6.8, 3.2, 0.018, idx); idx += 1
			_add_interior_lamp("DD_UpperWestLamp", Vector3(cx - clen * 0.16, y0 + ch * 0.79, 0.68), Color(0.97, 0.84, 0.64), 1.65, 6.8, 3.6, 0.018, idx); idx += 1
			_add_interior_lamp("DD_UpperEastLamp", Vector3(cx + clen * 0.24, y0 + ch * 0.79, 0.68), Color(0.95, 0.85, 0.68), 1.58, 6.4, 4.2, 0.016, idx); idx += 1
		else:
			_add_interior_lamp("%s_UtilityLamp" % car_id, Vector3(cx, y0 + ch * 0.54, 0.92), Color(0.94, 0.85, 0.72), 1.78, 9.6, 3.0, 0.015, idx); idx += 1

	for i in range(order.size() - 1):
		var lb: AABB = train_assembly.get_car_bounds(str(order[i]))
		var rb: AABB = train_assembly.get_car_bounds(str(order[i + 1]))
		var gx := (lb.end.x + rb.position.x) * 0.5
		var gy := maxf(lb.position.y + lb.size.y * 0.36, rb.position.y + rb.size.y * 0.36)
		_add_interior_lamp("GangwayLamp_%d" % i, Vector3(gx, gy, 0.88), Color(0.96, 0.80, 0.54), 1.20, 3.6, 2.0, 0.012, idx, true); idx += 1

	var headlight_pos: Vector3 = train_assembly.locomotive_headlight_pos
	if _headlight_spot != null:
		_headlight_spot.position = headlight_pos
		_headlight_spot.rotation_degrees = Vector3(-9.0, -90.0, 0.0)
	if _headlight_glow != null:
		_headlight_glow.position = headlight_pos + Vector3(0.25, 0.0, 0.15)
	if _station_lamp != null:
		_station_lamp.position.x = _living_car_center_x
	_rebuild_contact_shadow_mesh(combined.position.x - 0.35, combined.end.x + 0.35, float(order.size()))
	_enforce_rain_exclusion()
	_update_chunk_streaming(true)


func configure_for_train(dd_bounds: AABB, loco_bounds: AABB, headlight_pos: Vector3) -> void:
	train_exclusion_bounds = dd_bounds.merge(loco_bounds).grow(0.32)
	_living_car_center_x = dd_bounds.get_center().x
	for item in _interior_lights:
		var l: Node = item["light"]
		if is_instance_valid(l):
			l.queue_free()
	_interior_lights.clear()
	var dd_cx := dd_bounds.get_center().x; var dd_len := dd_bounds.size.x; var dd_y0 := dd_bounds.position.y; var dd_h := dd_bounds.size.y
	var loco_cx := loco_bounds.get_center().x; var loco_len := loco_bounds.size.x; var loco_y0 := loco_bounds.position.y; var loco_h := loco_bounds.size.y
	_add_interior_lamp("DD_LowerWestLamp", Vector3(dd_cx - dd_len * 0.22, dd_y0 + dd_h * 0.40, 0.68), Color(0.98, 0.80, 0.58), 1.72, 6.8, 5.4, 0.025, 0)
	_add_interior_lamp("DD_LowerEastLamp", Vector3(dd_cx + dd_len * 0.24, dd_y0 + dd_h * 0.42, 0.68), Color(0.96, 0.85, 0.68), 1.66, 6.8, 3.2, 0.018, 1)
	_add_interior_lamp("DD_UpperWestLamp", Vector3(dd_cx - dd_len * 0.16, dd_y0 + dd_h * 0.79, 0.68), Color(0.97, 0.84, 0.64), 1.65, 6.8, 3.6, 0.018, 2)
	_add_interior_lamp("DD_UpperEastLamp", Vector3(dd_cx + dd_len * 0.24, dd_y0 + dd_h * 0.79, 0.68), Color(0.95, 0.85, 0.68), 1.58, 6.4, 4.2, 0.016, 3)
	_add_interior_lamp("Loco_EngineLamp", Vector3(loco_cx - loco_len * 0.08, loco_y0 + loco_h * 0.68, 0.72), Color(0.98, 0.80, 0.56), 1.95, 7.2, 6.2, 0.025, 4)
	_add_interior_lamp("Loco_CabinLamp", Vector3(loco_cx + loco_len * 0.32, loco_y0 + loco_h * 0.72, 0.72), Color(0.97, 0.86, 0.68), 1.75, 5.8, 2.4, 0.015, 5)
	if _headlight_spot != null:
		_headlight_spot.position = headlight_pos
		_headlight_spot.rotation_degrees = Vector3(-9.0, -90.0, 0.0)
	if _headlight_glow != null:
		_headlight_glow.position = headlight_pos + Vector3(0.25, 0.0, 0.15)
	var comb2 := dd_bounds.merge(loco_bounds)
	_rebuild_contact_shadow_mesh(comb2.position.x - 0.35, comb2.end.x + 0.35, 2.0)
	_update_chunk_streaming(true)


func _enforce_rain_exclusion() -> void:
	var min_z := train_exclusion_bounds.position.z - 0.65
	var min_roof_y := train_exclusion_bounds.end.y + 0.35
	for i in range(_rain_pos.size()):
		var p: Vector3 = _rain_pos[i]
		if _rain_zone[i] == 0:
			if p.z > min_z: p.z = min_z - 0.25
		else:
			if p.y < min_roof_y: p.y = min_roof_y + 1.5
		_rain_pos[i] = p


func _add_interior_lamp(lname: String, pos: Vector3, col: Color, energy: float, rng_m: float, hz: float, amp: float, idx: int, is_gangway: bool = false) -> void:
	var omni := OmniLight3D.new()
	omni.name = lname
	omni.position = pos
	omni.light_color = col
	omni.light_energy = energy
	omni.omni_range = rng_m
	omni.omni_attenuation = 1.65
	omni.shadow_enabled = false
	add_child(omni)
	_interior_lights.append({
		"light": omni, "base_energy": energy, "flicker_hz": hz,
		"flicker_amp": amp, "phase": float(idx) * 1.4, "is_gangway": is_gangway,
	})


func set_graphics_preset(preset_level: int) -> void:
	var clamped := clampi(preset_level, 0, 2)
	var changed := (clamped != graphics_preset)
	graphics_preset = clamped
	match clamped:
		0:
			# Performance: reduced midground prop density, lighter fog, max 4 lights, no fill light
			_max_active_interior_lights = 4
			_prop_density_scale = 0.55
			if _fill_light != null: _fill_light.visible = false
			if _env != null:
				_env.fog_enabled = true
				_env.adjustment_enabled = false
		1:
			# Balanced (Default): full photorealistic 4-layer parallax, native zero-copy color grading, locked 60 FPS!
			_max_active_interior_lights = 6
			_prop_density_scale = 0.85
			if _fill_light != null: _fill_light.visible = true
			if _env != null:
				_env.fog_enabled = true
				_env.adjustment_enabled = true
		_:
			# Quality: highest prop density, extra far-mid depth clusters, full atmosphere & directional shadows
			_max_active_interior_lights = 8
			_prop_density_scale = 1.00
			if _fill_light != null: _fill_light.visible = true
			if _env != null:
				_env.fog_enabled = true
				_env.adjustment_enabled = true
	if changed and _chunk_stream_root != null:
		_update_chunk_streaming(true)


func set_camera_view(cam_x: float, half_visible_w: float) -> void:
	var clamped_hw := maxf(6.0, half_visible_w)
	if absf(cam_x - _last_cam_x_synced) < 0.002 and absf(clamped_hw - _last_half_w_synced) < 0.05:
		return
	_camera_x = cam_x
	_visible_half_w = clamped_hw
	_last_cam_x_synced = cam_x
	_last_half_w_synced = clamped_hw
	if _horizon_plane != null:
		_horizon_plane.position.x = cam_x
	if _foreground_plane != null:
		_foreground_plane.position.x = cam_x
	_sync_parallax_layers()
	_update_chunk_streaming(false)


func set_camera_x(cam_x: float) -> void:
	set_camera_view(cam_x, _visible_half_w)


func get_active_background_path() -> String:
	return active_background_path


func get_travel_offset_x() -> float:
	return _travel_x


func get_current_biome_tr_key() -> String:
	var cfg: Dictionary = ENV_CONFIGS.get(current_environment_id, ENV_CONFIGS["forest_railway"])
	return str(cfg["tr_key"])


func set_biome_index(idx: int) -> void:
	var norm := posmod(idx, BIOME_ORDER.size())
	current_biome_index = norm
	var eid := BIOME_ORDER[norm]
	if current_environment_id != eid:
		_apply_environment_profile(eid, false)
		_update_chunk_streaming(false)


func set_biome_by_id(biome_id: String, immediate: bool = false) -> void:
	var eid := resolve_environment_id("", "", biome_id, false)
	_apply_environment_profile(eid, immediate)
	_update_chunk_streaming(immediate)


func set_weather_profile(mode: String) -> void:
	weather_mode = mode
	match mode:
		"clear":
			rain_enabled = false
			_current_fog_scale = 0.72
			if _env != null: _env.fog_density = 0.008
		"fog":
			rain_enabled = false
			_current_fog_scale = 1.42
			if _env != null: _env.fog_density = 0.020
		"storm":
			rain_enabled = true
			_current_fog_scale = 1.32
			if _env != null: _env.fog_density = 0.018
			if _rain_mat != null: _rain_mat.albedo_color = Color(0.68, 0.76, 0.86, 0.35)
		"snow":
			rain_enabled = true
			_current_fog_scale = 1.18
			if _env != null: _env.fog_density = 0.015
			if _rain_mat != null: _rain_mat.albedo_color = Color(0.92, 0.95, 1.00, 0.42)
		_:
			weather_mode = "rain"
			rain_enabled = true
			_current_fog_scale = 1.05
			if _env != null: _env.fog_density = 0.013
			if _rain_mat != null: _rain_mat.albedo_color = Color(0.72, 0.78, 0.86, 0.28)
	_atmo_dirty = true
	_push_cutout_atmosphere()


func set_headlights_enabled(enabled: bool) -> void:
	_headlights_requested = enabled
	_refresh_headlight_visibility()


func _refresh_headlight_visibility() -> void:
	var show_beam := _headlights_requested and (_is_dark_phase or speed_mps > 0.2)
	if _headlight_spot != null: _headlight_spot.visible = show_beam
	if _headlight_glow != null: _headlight_glow.visible = _headlights_requested


func set_synced_speed(new_speed_mps: float) -> void:
	speed_mps = maxf(0.0, new_speed_mps)


func set_brightness_exposure(exposure: float) -> void:
	_brightness_exposure = clampf(exposure, 0.75, 1.45)
	if _env != null: _env.tonemap_exposure = _brightness_exposure


func set_shadow_quality(level: int) -> void:
	if _sun_light != null:
		_sun_light.shadow_enabled = (level >= 2)
		_sun_light.directional_shadow_max_distance = 52.0 if level >= 2 else 36.0


func set_weather_quality(level: int) -> void:
	weather_quality = clampi(level, 0, 2)
	if _rain_mm != null and _rain_mm.multimesh != null:
		var counts := [42, 68, RAIN_COUNT]
		_rain_mm.multimesh.visible_instance_count = counts[weather_quality]
	if _dust_mm != null:
		_dust_mm.visible = (weather_quality >= 2)


func apply_day_night_lighting(state: Dictionary) -> void:
	var cfg: Dictionary = ENV_CONFIGS.get(current_environment_id, ENV_CONFIGS["forest_railway"])
	var bm: Color = cfg["fog_mul"]
	var fcol: Color = state["fog_color"]
	var tuned_fog := Color(fcol.r * bm.r, fcol.g * bm.g, fcol.b * bm.b, 1.0)
	_current_fog_color = tuned_fog
	if _sky_mat != null:
		_sky_mat.sky_top_color = state["sky_top"]
		_sky_mat.sky_horizon_color = state["sky_horizon"]
		_sky_mat.ground_horizon_color = tuned_fog
		_sky_mat.ground_bottom_color = tuned_fog * 0.55
	if _env != null:
		_env.fog_light_color = tuned_fog
		_env.ambient_light_energy = maxf(0.36, float(state["ambient_energy"]))
	if _sun_light != null:
		_sun_light.light_color = state["sun_color"]
		_sun_light.light_energy = float(state["sun_energy"])
		_sun_light.rotation_degrees = Vector3(float(state["sun_pitch_deg"]), -28.0, 0.0)

	var sun_e := clampf(float(state.get("sun_energy", 0.7)), 0.08, 1.25)
	_is_dark_phase = sun_e < 0.42
	_refresh_headlight_visibility()
	if _station_lamp != null:
		_station_lamp.visible = station_docked_visible and _is_dark_phase and (current_environment_id in ["abandoned_station", "industrial_district", "ruined_city", "fuel_depot"])

	var sc: Color = state.get("sun_color", Color(0.85, 0.85, 0.88))
	var day_lum := clampf(0.38 + sun_e * 0.64, 0.38, 1.04)
	var new_dlf := Color(lerpf(0.78, sc.r, 0.55) * day_lum, lerpf(0.81, sc.g, 0.55) * day_lum, lerpf(0.92, sc.b, 0.55) * day_lum, 1.0)
	if absf(new_dlf.r - _day_light_factor.r) + absf(new_dlf.g - _day_light_factor.g) + absf(new_dlf.b - _day_light_factor.b) > 0.004:
		_day_light_factor = new_dlf
		_atmo_dirty = true
		_push_cutout_atmosphere()

	var lamp_scale := float(state["interior_lamp_scale"])
	for item in _interior_lights:
		var light: OmniLight3D = item["light"]
		if not light.visible: continue
		var base_e := float(item["base_energy"])
		var flicker := 1.0 + sin(_sway_time * float(item["flicker_hz"]) + float(item["phase"])) * float(item["flicker_amp"])
		light.light_energy = base_e * lamp_scale * flicker
	if _headlight_spot != null and _headlight_spot.visible:
		_headlight_spot.light_energy = 4.0 * lamp_scale


func cull_lights_for_camera(cam_x: float, half_visible_width: float) -> void:
	_visible_half_w = maxf(6.0, half_visible_width)
	var margin := half_visible_width + 2.8
	var candidates: Array[Dictionary] = []
	for item in _interior_lights:
		var light: OmniLight3D = item["light"]
		var d := absf(light.position.x - cam_x)
		if d <= margin:
			var score := d + (4.5 if bool(item.get("is_gangway", false)) else 0.0)
			candidates.append({"light": light, "score": score})
		elif light.visible:
			light.visible = false
	if candidates.size() <= _max_active_interior_lights:
		for c in candidates:
			var l: OmniLight3D = c["light"]
			if not l.visible: l.visible = true
		return
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["score"]) < float(b["score"]))
	for i in range(candidates.size()):
		var l: OmniLight3D = candidates[i]["light"]
		var show := i < _max_active_interior_lights
		if l.visible != show: l.visible = show


func get_carriage_sway() -> Dictionary:
	if not motion_enabled or speed_mps <= 0.05:
		return {"offset": Vector3.ZERO, "rot": Vector3.ZERO}
	var speed_ratio := clampf(speed_mps / 14.0, 0.0, 1.5)
	return {
		"offset": Vector3(0.0, absf(sin(_sway_time * 7.2)) * 0.006 * speed_ratio, 0.0),
		"rot": Vector3(sin(_sway_time * 2.1) * 0.0022 * speed_ratio, 0.0, sin(_sway_time * 4.5) * 0.0010 * speed_ratio),
	}


func _apply_wetness_state(force: bool = false) -> void:
	if not force and rain_enabled == _last_rain_wet_state:
		return
	_last_rain_wet_state = rain_enabled
	var wet := rain_enabled and weather_mode != "snow"
	if _ballast_mat != null: _ballast_mat.set_shader_parameter("roughness_val", 0.82 if wet else 0.94)
	if _ground_mat != null: _ground_mat.roughness = 0.82 if wet else 0.94
	if _embankment_mat != null: _embankment_mat.set_shader_parameter("roughness_val", 0.82 if wet else 0.92)
	if _rail_mat != null: _rail_mat.set_shader_parameter("wetness", 0.72 if wet else 0.25)
	if _sleeper_mat != null: _sleeper_mat.set_shader_parameter("wetness", 0.72 if wet else 0.25)


func _color_delta(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _process(delta: float) -> void:
	_sway_time += delta
	_apply_wetness_state(false)

	var moving := motion_enabled and speed_mps > 0.05
	if moving:
		_travel_x += speed_mps * delta
		_update_chunk_streaming(false)
		_sync_parallax_layers()
		if not lock_biome_to_route:
			var target_idx := int(floor(_travel_x / BIOME_SPAN_M)) % BIOME_ORDER.size()
			if target_idx != current_biome_index:
				set_biome_index(target_idx)

	# Only mutate materials when converging toward a new biome/lighting tint (saves CPU/GPU uniform uploads at 60 FPS!)
	if _atmo_dirty:
		var blend_t := clampf(delta * 2.4, 0.0, 1.0)
		var rem := 0.0
		if _ground_mat != null:
			_ground_mat.albedo_color = _ground_mat.albedo_color.lerp(_target_ground_tint, blend_t)
			rem += _color_delta(_ground_mat.albedo_color, _target_ground_tint)
		_cur_embank_tint = _cur_embank_tint.lerp(_target_embank_tint, blend_t)
		rem += _color_delta(_cur_embank_tint, _target_embank_tint)
		var dark_ballast_t := _target_ballast_tint * 0.58
		_cur_ballast_tint = _cur_ballast_tint.lerp(dark_ballast_t, blend_t)
		rem += _color_delta(_cur_ballast_tint, dark_ballast_t)
		_push_ground_shader_tints()
		if _horizon_mat != null:
			var dh := Color(_target_horizon_tint.r * _day_light_factor.r, _target_horizon_tint.g * _day_light_factor.g, _target_horizon_tint.b * _day_light_factor.b, 1.0)
			_horizon_mat.albedo_color = _horizon_mat.albedo_color.lerp(dh, blend_t)
			rem += _color_delta(_horizon_mat.albedo_color, dh)
		_cur_prop_tint = _cur_prop_tint.lerp(_target_prop_tint, blend_t)
		rem += _color_delta(_cur_prop_tint, _target_prop_tint)
		_push_cutout_atmosphere()
		if rem < 0.004:
			_atmo_dirty = false

	_update_rain(delta)
	if _dust_mm != null and _dust_mm.visible:
		_dust_mm.position = Vector3(_camera_x + sin(_sway_time * 0.35) * 0.14, cos(_sway_time * 0.27) * 0.08, 0.0)


func _build_atmosphere_and_lighting() -> void:
	_env = Environment.new()
	var sky := Sky.new()
	_sky_mat = ProceduralSkyMaterial.new()
	_sky_mat.sky_top_color = Color(0.11, 0.135, 0.165)
	_sky_mat.sky_horizon_color = Color(0.26, 0.285, 0.31)
	_sky_mat.ground_bottom_color = Color(0.14, 0.145, 0.15)
	_sky_mat.ground_horizon_color = Color(0.21, 0.225, 0.24)
	_sky_mat.sun_angle_max = 18.0
	sky.sky_material = _sky_mat

	_env.background_mode = Environment.BG_SKY
	_env.sky = sky
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	_env.ambient_light_energy = 0.58
	_env.tonemap_mode = Environment.TONE_MAPPER_ACES
	_env.tonemap_exposure = _brightness_exposure
	# Native zero-copy This War of Mine gritty desaturated color grading (unifies 3D train + 2.5D layers!)
	_env.adjustment_enabled = true
	_env.adjustment_brightness = 1.00
	_env.adjustment_contrast = 1.06
	_env.adjustment_saturation = 0.80
	_env.fog_enabled = true
	_env.fog_light_color = Color(0.21, 0.225, 0.245)
	_env.fog_density = 0.013
	_env.fog_sky_affect = 0.42

	var we := WorldEnvironment.new()
	we.name = "WorldEnvironment"
	we.environment = _env
	add_child(we)

	_sun_light = DirectionalLight3D.new()
	_sun_light.name = "AtmosphereSun"
	_sun_light.light_color = Color(0.84, 0.82, 0.78)
	_sun_light.light_energy = 0.80
	_sun_light.shadow_enabled = false
	_sun_light.shadow_bias = 0.04
	_sun_light.directional_shadow_max_distance = 52.0
	_sun_light.rotation_degrees = Vector3(-24.0, -28.0, 0.0)
	add_child(_sun_light)

	_fill_light = DirectionalLight3D.new()
	_fill_light.name = "ColdSkyFill"
	_fill_light.light_color = Color(0.62, 0.70, 0.82)
	_fill_light.light_energy = 0.36
	_fill_light.shadow_enabled = false
	_fill_light.rotation_degrees = Vector3(-12.0, 22.0, 0.0)
	add_child(_fill_light)

	_headlight_spot = SpotLight3D.new()
	_headlight_spot.name = "LocomotiveHeadlightBeam"
	_headlight_spot.light_color = Color(1.0, 0.88, 0.68)
	_headlight_spot.light_energy = 4.0
	_headlight_spot.spot_range = 30.0
	_headlight_spot.spot_angle = 26.0
	_headlight_spot.spot_attenuation = 1.4
	_headlight_spot.shadow_enabled = false
	_headlight_spot.visible = false
	_headlight_spot.position = Vector3(15.0, 3.85, 0.0)
	_headlight_spot.rotation_degrees = Vector3(-9.0, -90.0, 0.0)
	add_child(_headlight_spot)

	_headlight_glow = OmniLight3D.new()
	_headlight_glow.name = "LocomotiveHeadlightHalo"
	_headlight_glow.light_color = Color(1.0, 0.86, 0.62)
	_headlight_glow.light_energy = 1.10
	_headlight_glow.omni_range = 3.6
	_headlight_glow.shadow_enabled = false
	_headlight_glow.visible = false
	add_child(_headlight_glow)


func _build_rain_system() -> void:
	var streak := QuadMesh.new()
	streak.size = Vector2(0.015, 0.40)
	_rain_mat = StandardMaterial3D.new()
	_rain_mat.albedo_color = Color(0.72, 0.78, 0.86, 0.28)
	_rain_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_rain_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_rain_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	streak.material = _rain_mat

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = streak
	mm.instance_count = RAIN_COUNT

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261214
	_rain_pos.resize(RAIN_COUNT); _rain_speed.resize(RAIN_COUNT)
	_rain_len.resize(RAIN_COUNT); _rain_zone.resize(RAIN_COUNT)
	for i in range(RAIN_COUNT):
		if i % 10 < 8:
			_rain_zone[i] = 0
			_rain_pos[i] = Vector3(rng.randf_range(-34.0, 34.0), rng.randf_range(0.0, 15.0), rng.randf_range(-15.5, -3.6))
		else:
			_rain_zone[i] = 1
			_rain_pos[i] = Vector3(rng.randf_range(-30.0, 30.0), rng.randf_range(6.6, 16.5), rng.randf_range(-2.2, 2.2))
		_rain_speed[i] = rng.randf_range(11.5, 16.5)
		_rain_len[i] = rng.randf_range(0.75, 1.20)

	_rain_mm = MultiMeshInstance3D.new()
	_rain_mm.name = "RainStreaks"
	_rain_mm.multimesh = mm
	_rain_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_rain_mm)
	set_weather_quality(weather_quality)
	_update_rain(0.016)


func _update_rain(delta: float) -> void:
	if _rain_mm == null: return
	_rain_mm.visible = rain_enabled
	if not rain_enabled: return
	if weather_quality == 0:
		_rain_step_toggle = not _rain_step_toggle
		if _rain_step_toggle: return
		delta *= 2.0
	var mm := _rain_mm.multimesh
	var active_count := mm.visible_instance_count if mm.visible_instance_count > 0 else RAIN_COUNT
	var is_snow := (weather_mode == "snow")
	var fall_mul := 0.24 if is_snow else (1.28 if weather_mode == "storm" else 1.0)
	var wind_x := ((-speed_mps * 0.40) if (motion_enabled and speed_mps > 0.1) else (-3.8 if weather_mode == "storm" else -2.0)) * (0.45 if is_snow else 1.0)
	var slant_rad := atan2(-wind_x, 14.5 * fall_mul)
	var base_rot := Basis.from_euler(Vector3(0.0, 0.0, slant_rad))
	var snow_basis := base_rot.scaled(Vector3(2.4, 0.16, 1.0))
	var dx := wind_x * delta
	var roof_y := train_exclusion_bounds.end.y + 0.30
	var rear_z := train_exclusion_bounds.position.z - 0.55
	var win_min := _camera_x - 36.0
	var win_max := _camera_x + 36.0

	for i in range(active_count):
		var pos: Vector3 = _rain_pos[i]
		pos.x += dx
		pos.y -= _rain_speed[i] * fall_mul * delta
		if _rain_zone[i] == 0:
			if pos.z > rear_z: pos.z = rear_z - 0.2
			if pos.y < 0.0: pos.y += 15.0
		else:
			if pos.y < roof_y: pos.y = maxf(15.8, roof_y + 9.5)
		if pos.x < win_min:
			pos.x = win_max - fposmod(win_min - pos.x, 72.0)
		elif pos.x > win_max:
			pos.x = win_min + fposmod(pos.x - win_max, 72.0)
		_rain_pos[i] = pos
		mm.set_instance_transform(i, Transform3D(snow_basis if is_snow else base_rot.scaled(Vector3(1.0, _rain_len[i], 1.0)), pos))


func get_rain_interior_overlap_count() -> int:
	var count := 0
	var inner := train_exclusion_bounds.grow(-0.2)
	for i in range(_rain_pos.size()):
		if inner.has_point(_rain_pos[i]):
			count += 1
	return count


func _build_interior_dust_motes() -> void:
	var mote := QuadMesh.new()
	mote.size = Vector2(0.020, 0.020)
	var dmat := StandardMaterial3D.new()
	dmat.albedo_color = Color(0.92, 0.86, 0.74, 0.18)
	dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mote.material = dmat
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mote
	mm.instance_count = DUST_COUNT
	var rng := RandomNumberGenerator.new()
	rng.seed = 42042
	for i in range(DUST_COUNT):
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY, Vector3(rng.randf_range(-10.0, 10.0), rng.randf_range(1.4, 4.3), rng.randf_range(0.5, 1.35))))
	_dust_mm = MultiMeshInstance3D.new()
	_dust_mm.name = "InteriorDustMotes"
	_dust_mm.multimesh = mm
	_dust_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_dust_mm)
