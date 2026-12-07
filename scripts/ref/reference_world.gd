extends Node3D


func _ready() -> void:
	_environment()
	_sun()
	var level := $Megastructure
	var body := $Player as ReferenceBody
	body.spawn_point = level.get_node("Spawn").position
	body.look_target = level.get_node("LookTarget").position
	body.reset_to_spawn()
	body._aim_at_target()
	var hud := $HUD
	hud.player = body
	hud.load_settings(body)
	body.refill_fuel()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _process(_delta: float) -> void:
	var body := $Player as ReferenceBody
	var spawn: Node3D = $Megastructure.get_node_or_null("Spawn")
	if spawn == null:
		return
	if absf(body.sim_pos.y - spawn.position.y) > 4.5:
		return
	if Vector2(body.sim_pos.x - spawn.position.x, body.sim_pos.z - spawn.position.z).length() <= 7.0:
		body.refill_fuel()


func _environment() -> void:
	var environment := Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.045, 0.06, 0.09)
	sky_mat.sky_horizon_color = Color(0.36, 0.3, 0.24)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.03, 0.03, 0.035)
	sky_mat.ground_horizon_color = Color(0.16, 0.14, 0.12)
	sky_mat.sun_angle_max = 12.0
	sky.sky_material = sky_mat
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	environment.ambient_light_energy = 0.85
	environment.tonemap_mode = 2
	environment.tonemap_exposure = 0.92
	environment.fog_enabled = true
	environment.fog_mode = Environment.FOG_MODE_EXPONENTIAL
	environment.fog_light_color = Color(0.5, 0.53, 0.58)
	environment.fog_density = 0.0032
	environment.fog_aerial_perspective = 0.35
	environment.fog_sky_affect = 0.45
	environment.ssao_enabled = true
	environment.ssao_radius = 1.4
	environment.ssao_intensity = 1.05
	environment.glow_enabled = true
	environment.glow_intensity = 0.35
	environment.glow_strength = 0.55
	environment.glow_bloom = 0.06
	$WorldEnvironment.environment = environment


func _sun() -> void:
	var sun := $Sun as DirectionalLight3D
	sun.rotation_degrees = Vector3(-28, 52, 0)
	sun.light_color = Color(1.0, 0.9, 0.78)
	sun.light_energy = 0.95
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance = 160.0
	sun.shadow_bias = 0.04
	sun.shadow_normal_bias = 1.15
	sun.shadow_opacity = 0.82
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-12, -140, 0)
	fill.light_color = Color(0.62, 0.72, 0.85)
	fill.light_energy = 0.22
	fill.shadow_enabled = false
	add_child(fill)
