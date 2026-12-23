extends Node3D

const SAVE := "user://save.cfg"
const Player := preload("res://player.gd")
const Ghost := preload("res://ghost.gd")
const Sfx := preload("res://sfx.gd")
const Mats := preload("res://scripts/core/materials.gd")

var player
var ghost
var sun: DirectionalLight3D
var env: Environment
var sky_mat: ProceduralSkyMaterial
var rain: CPUParticles3D
var ui: CanvasLayer
var post_rect: ColorRect
var post_mat: ShaderMaterial
var center: CenterContainer
var menu: VBoxContainer
var menu_backdrop: ColorRect
var menu_cam: Camera3D
var menu_music: AudioStreamPlayer
var ambient_snd: AudioStreamPlayer
var click_snd: AudioStreamPlayer
var pickup_diary_snd: AudioStreamPlayer
var pickup_bat_snd: AudioStreamPlayer
var escape_snd: AudioStreamPlayer
var hud: Label
var hud_panel: PanelContainer
var health_bar: ProgressBar
var battery_bar: ProgressBar
var stamina_bar: ProgressBar
var obj_label: Label
var prompt_label: Label
var compass_label: Label
var diary_popup: PanelContainer
var diary_popup_title: Label
var diary_popup_body: Label
var diary_popup_t := 0.0
var diary_data := {}
var heart: AudioStreamPlayer
var thunder: AudioStreamPlayer
var thunder_streams: Array[AudioStream] = []
var rain_snd: AudioStreamPlayer
var flicker_lights: Array[OmniLight3D] = []
var items: Array[Node3D] = []
var taken: Array = []
var clock := 19.0
var weather_t := 20.0
var flash_t := 0.0
var beat_t := 0.0
var damage_flash_t := 0.0
var menu_orbit_t := 0.0
var item_bob_t := 0.0
var world_built := false
var raining := false
var running := false
var paused := false
var high_quality := true
var gate_beacon_light: OmniLight3D

func _ready():
	_load_diary_data()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)

	# Fullscreen cinematic post-processing overlay (vignette, grain, aberration, damage pulse)
	var post_layer := CanvasLayer.new()
	post_layer.layer = 5
	add_child(post_layer)
	post_rect = ColorRect.new()
	post_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	post_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh_path := "res://shaders/cinematic_post.gdshader"
	if ResourceLoader.exists(sh_path):
		post_mat = ShaderMaterial.new()
		post_mat.shader = load(sh_path)
		post_rect.material = post_mat
	else:
		post_rect.color = Color(0, 0, 0, 0)
	post_layer.add_child(post_rect)

	menu_backdrop = ColorRect.new()
	menu_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_backdrop.color = Color(0.01, 0.012, 0.02, 0.42)
	menu_backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(menu_backdrop)

	center = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.add_child(center)
	menu = VBoxContainer.new()
	menu.add_theme_constant_override("separation", 18)
	center.add_child(menu)

	click_snd = sound(Sfx.load_wav("ui_click.wav"))
	click_snd.volume_db = -6.0
	menu_music = sound(Sfx.load_wav("menu_theme.wav", true))
	menu_music.volume_db = -8.0

	# Build live 3D world behind the cinematic intro!
	build_world()
	menu_cam = Camera3D.new()
	menu_cam.position = Vector3(-4.5, 2.6, 36.0)
	menu_cam.fov = 62.0
	add_child(menu_cam)
	menu_cam.look_at(Vector3(4.0, 2.2, -12.0))
	menu_cam.make_current()
	rain.emitting = true
	raining = true
	menu_music.play()

	screen("ADHINAN PRESENTS")
	await get_tree().create_timer(2.6).timeout
	_show_main_menu()

func _load_diary_data():
	var path := "res://resources/data/diaries.json"
	if FileAccess.file_exists(path):
		var txt := FileAccess.get_file_as_string(path)
		var parsed = JSON.parse_string(txt)
		if parsed is Dictionary:
			diary_data = parsed

func _show_main_menu():
	var buttons := {"NEW GAME": start.bind(false)}
	if FileAccess.file_exists(SAVE):
		buttons["CONTINUE"] = start.bind(true)
	buttons["GRAPHICS: " + ("HIGH" if high_quality else "LOW")] = _toggle_quality
	screen("ADHINAN HORROR GAME", buttons)

func _toggle_quality():
	click_snd.play()
	high_quality = not high_quality
	if sun:
		sun.shadow_enabled = high_quality
	if env:
		env.glow_enabled = high_quality
	if rain:
		rain.amount = 1100 if high_quality else 380
	_show_main_menu()

func _btn_style(hover := false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.28, 0.05, 0.05, 0.85) if hover else Color(0.06, 0.06, 0.09, 0.72)
	sb.border_color = Color(0.95, 0.35, 0.25, 0.9) if hover else Color(0.72, 0.65, 0.56, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(6)
	sb.content_margin_left = 34
	sb.content_margin_right = 34
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	return sb

func screen(text: String, buttons := {}):
	for c in menu.get_children():
		c.queue_free()
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 52)
	label.add_theme_color_override("font_color", Color(0.93, 0.89, 0.83))
	label.add_theme_color_override("font_shadow_color", Color(0.35, 0.02, 0.02, 0.85))
	label.add_theme_constant_override("shadow_offset_y", 3)
	menu.add_child(label)

	if buttons.size() > 0:
		var sub := Label.new()
		sub.text = "SURVIVAL HORROR  •  FIND 3 DIARIES  •  REACH THE RED GATE"
		sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sub.add_theme_font_size_override("font_size", 15)
		sub.add_theme_color_override("font_color", Color(0.72, 0.66, 0.60, 0.85))
		menu.add_child(sub)

	for key in buttons:
		var b := Button.new()
		b.text = key
		b.add_theme_font_size_override("font_size", 24)
		b.add_theme_color_override("font_color", Color(0.95, 0.92, 0.88))
		b.add_theme_stylebox_override("normal", _btn_style(false))
		b.add_theme_stylebox_override("hover", _btn_style(true))
		b.add_theme_stylebox_override("pressed", _btn_style(true))
		b.pressed.connect(_on_menu_button.bind(buttons[key]))
		menu.add_child(b)
	menu_backdrop.show()
	center.show()

func start(resume: bool):
	menu_music.stop()
	center.hide()
	menu_backdrop.hide()
	paused = false
	get_tree().paused = false

	var cfg := ConfigFile.new()
	if resume and cfg.load(SAVE) == OK:
		taken = cfg.get_value("g", "taken", [])
		clock = cfg.get_value("g", "clock", 19.0)
	else:
		taken = []
		clock = 19.0

	# Rebuild cleanly if resuming skipped items or restarting
	_clear_dynamic_items()
	_spawn_world_items()
	if menu_cam:
		menu_cam.queue_free()
		menu_cam = null

	player = Player.new()
	player.main = self
	player.position = cfg.get_value("g", "pos", Vector3(0, 0.1, 30)) if resume else Vector3(0, 0.1, 30)
	add_child(player)
	player.health = cfg.get_value("g", "health", 100.0) if resume else 100.0
	player.battery = cfg.get_value("g", "battery", 100.0) if resume else 100.0

	ghost = Ghost.new()
	ghost.player = player
	ghost.main = self
	ghost.position = Vector3(0, 0, -45)
	add_child(ghost)

	_build_hud()

	heart = sound(Sfx.load_wav("heartbeat.wav"))
	heart.volume_db = -2.0
	thunder_streams.clear()
	thunder_streams.append(Sfx.load_wav("thunder_1.wav"))
	thunder_streams.append(Sfx.load_wav("thunder_2.wav"))
	thunder_streams.append(Sfx.load_wav("thunder_3.wav"))
	thunder = sound(thunder_streams[0])
	thunder.volume_db = -3.0
	rain_snd = sound(Sfx.load_wav("rain_loop.wav", true))
	rain_snd.volume_db = -7.0
	ambient_snd = sound(Sfx.load_wav("ambient_horror_drone.wav", true))
	ambient_snd.volume_db = -8.0
	pickup_diary_snd = sound(Sfx.load_wav("pickup_diary.wav"))
	pickup_bat_snd = sound(Sfx.load_wav("pickup_battery.wav"))
	escape_snd = sound(Sfx.load_wav("escape_chord.wav"))

	ambient_snd.play()
	if raining:
		rain_snd.play()

	if DisplayServer.is_touchscreen_available():
		player.add_pads(ui)
	else:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	running = true

func _build_hud():
	hud_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.03, 0.035, 0.05, 0.52)
	sb.border_color = Color(0.75, 0.68, 0.58, 0.25)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	hud_panel.add_theme_stylebox_override("panel", sb)
	hud_panel.position = Vector2(20, 18)
	ui.add_child(hud_panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	hud_panel.add_child(v)

	health_bar = _make_bar(v, "HP", Color(0.78, 0.16, 0.14))
	battery_bar = _make_bar(v, "TORCH", Color(0.92, 0.72, 0.24))
	stamina_bar = _make_bar(v, "STAM", Color(0.32, 0.70, 0.66))

	hud = Label.new()
	hud.add_theme_font_size_override("font_size", 15)
	hud.add_theme_color_override("font_color", Color(0.88, 0.85, 0.80))
	v.add_child(hud)

	compass_label = Label.new()
	compass_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	compass_label.position = Vector2(0, 14)
	compass_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	compass_label.add_theme_font_size_override("font_size", 17)
	compass_label.add_theme_color_override("font_color", Color(0.86, 0.80, 0.72, 0.82))
	ui.add_child(compass_label)

	obj_label = Label.new()
	obj_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	obj_label.position = Vector2(0, 42)
	obj_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	obj_label.add_theme_font_size_override("font_size", 14)
	obj_label.add_theme_color_override("font_color", Color(0.95, 0.78, 0.42, 0.90))
	ui.add_child(obj_label)

	prompt_label = Label.new()
	prompt_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	prompt_label.position = Vector2(0, -110)
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.add_theme_font_size_override("font_size", 22)
	prompt_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.68))
	prompt_label.visible = false
	ui.add_child(prompt_label)

	# Atmospheric diary lore popup card
	diary_popup = PanelContainer.new()
	var dsb := StyleBoxFlat.new()
	dsb.bg_color = Color(0.06, 0.045, 0.035, 0.88)
	dsb.border_color = Color(0.82, 0.66, 0.36, 0.75)
	dsb.set_border_width_all(2)
	dsb.set_corner_radius_all(8)
	dsb.content_margin_left = 20
	dsb.content_margin_right = 20
	dsb.content_margin_top = 14
	dsb.content_margin_bottom = 14
	diary_popup.add_theme_stylebox_override("panel", dsb)
	diary_popup.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	diary_popup.custom_minimum_size = Vector2(560, 0)
	diary_popup.position = Vector2(-280, -210)
	diary_popup.visible = false
	ui.add_child(diary_popup)

	var dv := VBoxContainer.new()
	dv.add_theme_constant_override("separation", 6)
	diary_popup.add_child(dv)
	diary_popup_title = Label.new()
	diary_popup_title.add_theme_font_size_override("font_size", 18)
	diary_popup_title.add_theme_color_override("font_color", Color(0.96, 0.80, 0.42))
	dv.add_child(diary_popup_title)
	diary_popup_body = Label.new()
	diary_popup_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	diary_popup_body.add_theme_font_size_override("font_size", 14)
	diary_popup_body.add_theme_color_override("font_color", Color(0.90, 0.86, 0.78))
	dv.add_child(diary_popup_body)

func _make_bar(parent: Control, label_text: String, fill_col: Color) -> ProgressBar:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	var lbl := Label.new()
	lbl.text = label_text
	lbl.custom_minimum_size = Vector2(54, 0)
	lbl.add_theme_font_size_override("font_size", 13)
	lbl.add_theme_color_override("font_color", Color(0.84, 0.80, 0.75))
	row.add_child(lbl)

	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(150, 11)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.12, 0.12, 0.14, 0.85)
	bg.set_corner_radius_all(4)
	var fg := StyleBoxFlat.new()
	fg.bg_color = fill_col
	fg.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("background", bg)
	bar.add_theme_stylebox_override("fill", fg)
	row.add_child(bar)
	return bar

func toggle_pause():
	if not running:
		return
	paused = not paused
	if paused:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		player.set_physics_process(false)
		ghost.set_physics_process(false)
		screen("PAUSED", {
			"RESUME": toggle_pause,
			"SAVE GAME": _pause_save,
			"MAIN MENU": _pause_main_menu,
		})
	else:
		center.hide()
		menu_backdrop.hide()
		player.set_physics_process(true)
		ghost.set_physics_process(true)
		if player.pads.is_empty():
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _on_menu_button(cb: Callable):
	click_snd.play()
	cb.call()

func _pause_save():
	save_game()
	toggle_pause()

func _pause_main_menu():
	paused = false
	get_tree().reload_current_scene()

func flash_damage(amount := 0.6):
	damage_flash_t = maxf(damage_flash_t, amount)

func sound(stream: AudioStream) -> AudioStreamPlayer:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	add_child(p)
	return p

func part(mesh: Mesh, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.mesh = mesh
	m.material_override = mat
	return m

func _spawn_glb(file_name: String, pos: Vector3, rot_y := 0.0, scale_vec := Vector3.ONE) -> Node3D:
	var path := "res://assets/models/" + file_name
	if ResourceLoader.exists(path):
		var sc: Resource = load(path)
		if sc is PackedScene:
			var inst: Node3D = (sc as PackedScene).instantiate()
			inst.position = pos
			inst.rotation.y = rot_y
			inst.scale = scale_vec
			add_child(inst)
			return inst
	return null

func box(pos: Vector3, size: Vector3, color: Color, mat_override: Material = null):
	var body := StaticBody3D.new()
	body.position = pos
	var mesh := BoxMesh.new()
	mesh.size = size
	var m := part(mesh, color)
	if mat_override != null:
		m.material_override = mat_override
	body.add_child(m)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	col.shape = shape
	body.add_child(col)
	add_child(body)

func house(c: Vector3, w: float, d: float, color: Color):
	var is_hosp := w > 12.0
	var wall_mat := Mats.pbr("hospital_wall" if is_hosp else "village_wall", Vector3(2.0 if is_hosp else 1.5, 1.0, 1.0), color)
	var roof_mat := Mats.pbr("roof_tiles", Vector3(3.0, 2.5, 1.0), Color(0.25, 0.1, 0.08))
	var floor_mat := Mats.pbr("hospital_floor" if is_hosp else "wood", Vector3(4.0 if is_hosp else 2.5, 4.0 if is_hosp else 2.5, 1.0), Color(0.2, 0.16, 0.12))

	box(c + Vector3(0, 0.04, 0), Vector3(w, 0.08, d), Color(0.2, 0.16, 0.12), floor_mat)
	box(c + Vector3(0, 1.5, -d / 2), Vector3(w, 3, 0.3), color, wall_mat)
	box(c + Vector3(-w / 2, 1.5, 0), Vector3(0.3, 3, d), color, wall_mat)
	box(c + Vector3(w / 2, 1.5, 0), Vector3(0.3, 3, d), color, wall_mat)
	var side := (w - 2.0) / 2.0
	box(c + Vector3(-1.0 - side / 2, 1.5, d / 2), Vector3(side, 3, 0.3), color, wall_mat)
	box(c + Vector3(1.0 + side / 2, 1.5, d / 2), Vector3(side, 3, 0.3), color, wall_mat)
	box(c + Vector3(0, 3.15, 0), Vector3(w + 0.8, 0.32, d + 0.8), Color(0.25, 0.1, 0.08), roof_mat)

	# Warm dim doorway lantern to create cinematic leading lines
	var porch_light := OmniLight3D.new()
	porch_light.position = c + Vector3(0, 2.45, d / 2 + 0.65)
	porch_light.light_color = Color(0.75, 0.92, 0.88) if is_hosp else Color(1.0, 0.68, 0.36)
	porch_light.light_energy = 1.65 if is_hosp else 1.25
	porch_light.omni_range = 10.0 if is_hosp else 8.0
	add_child(porch_light)
	flicker_lights.append(porch_light)

func _clear_dynamic_items():
	for m in items:
		if is_instance_valid(m):
			m.queue_free()
	items.clear()

func item(id: String, pos: Vector3):
	if id in taken:
		return
	var is_diary := id.begins_with("diary")
	var model_name := "diary_book.glb" if is_diary else "battery_cell.glb"
	var holder := Node3D.new()
	holder.position = pos
	holder.set_meta("id", id)
	holder.set_meta("base_y", pos.y)

	var sc_path := "res://assets/models/" + model_name
	var added_model := false
	if ResourceLoader.exists(sc_path):
		var sc: Resource = load(sc_path)
		if sc is PackedScene:
			var inst: Node3D = (sc as PackedScene).instantiate()
			inst.scale = Vector3.ONE * (1.25 if is_diary else 1.35)
			holder.add_child(inst)
			added_model = true

	if not added_model:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(0.4, 0.15, 0.3)
		var m := part(mesh, Color.GOLD if is_diary else Color.GREEN)
		var mat: StandardMaterial3D = m.material_override
		mat.emission_enabled = true
		mat.emission = mat.albedo_color
		holder.add_child(m)

	# Subtle diegetic beacon glow so clues remain findable in heavy fog
	var glow := OmniLight3D.new()
	glow.position = Vector3(0, 0.25, 0)
	glow.light_color = Color(1.0, 0.78, 0.30) if is_diary else Color(0.25, 0.95, 0.45)
	glow.light_energy = 1.3
	glow.omni_range = 4.2
	holder.add_child(glow)

	add_child(holder)
	items.append(holder)

func _spawn_world_items():
	item("diary1", Vector3(-11, 0.6, 13))
	item("diary2", Vector3(10, 0.6, -36))
	item("diary3", Vector3(-45, 0.6, -20))
	item("battery1", Vector3(10, 0.6, 3))
	item("battery2", Vector3(-18, 0.6, 30))

func build_world():
	if world_built:
		return
	world_built = true

	var we := WorldEnvironment.new()
	env = Environment.new()
	sky_mat = ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.015, 0.024, 0.055)
	sky_mat.sky_horizon_color = Color(0.04, 0.06, 0.11)
	sky_mat.ground_bottom_color = Color(0.01, 0.012, 0.018)
	sky_mat.ground_horizon_color = Color(0.03, 0.04, 0.06)
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.40, 0.56)
	env.ambient_light_energy = 0.24
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.1
	env.glow_enabled = high_quality
	env.glow_intensity = 0.55
	env.glow_bloom = 0.18
	env.fog_enabled = true
	env.fog_density = 0.032
	env.fog_light_color = Color(0.03, 0.045, 0.08)
	env.fog_aerial_perspective = 0.45
	we.environment = env
	add_child(we)

	sun = DirectionalLight3D.new()
	sun.shadow_enabled = high_quality
	sun.light_color = Color(0.68, 0.78, 1.0)
	sun.rotation_degrees = Vector3(-28, 35, 0)
	add_child(sun)

	# Ground & wet asphalt road with seamless PBR maps
	var ground_mat := Mats.pbr("forest_ground", Vector3(26, 26, 1), Color(0.1, 0.14, 0.08))
	var road_mat := Mats.pbr("asphalt", Vector3(1, 24, 1), Color(0.08, 0.08, 0.09), 0.52)
	var border_mat := Mats.pbr("rust_metal", Vector3(24, 1, 1), Color(0.06, 0.06, 0.06))

	box(Vector3(0, -0.5, 0), Vector3(160, 1, 160), Color(0.1, 0.14, 0.08), ground_mat)
	box(Vector3(0, 0, 0), Vector3(5, 0.02, 160), Color(0.08, 0.08, 0.09), road_mat)
	for side in [-1, 1]:
		box(Vector3(side * 80, 2, 0), Vector3(1, 4, 160), Color(0.06, 0.06, 0.06), border_mat)
		box(Vector3(0, 2, side * 80), Vector3(160, 4, 1), Color(0.06, 0.06, 0.06), border_mat)

	# Village houses
	for p in [Vector3(-10, 0, 15), Vector3(10, 0, 5), Vector3(-10, 0, -8)]:
		house(p, 8.0, 7.0, Color(0.5, 0.4, 0.3))

	# Abandoned Hospital
	house(Vector3(18, 0, -35), 20.0, 16.0, Color(0.55, 0.6, 0.58))
	var hosp_wall := Mats.pbr("hospital_wall", Vector3(2.0, 1.0, 1.0), Color(0.45, 0.5, 0.48))
	for z in [-39, -32]:
		box(Vector3(13, 1.5, z), Vector3(10, 3, 0.3), Color(0.45, 0.5, 0.48), hosp_wall)
	for i in 4:
		var bed_pos := Vector3(24, 0, -41 + i * 4)
		if _spawn_glb("hospital_bed.glb", bed_pos, -PI * 0.5) == null:
			box(bed_pos + Vector3(0, 0.4, 0), Vector3(2.2, 0.8, 1.1), Color(0.7, 0.7, 0.72))

	# Environmental storytelling: abandoned car wreck near the road
	_spawn_glb("abandoned_car.glb", Vector3(-3.8, 0, 1.5), 0.38)
	_spawn_glb("rock_cluster.glb", Vector3(-22, 0, -8), 0.7, Vector3.ONE * 1.4)
	_spawn_glb("rock_cluster.glb", Vector3(-36, 0, -18), 1.9, Vector3.ONE * 1.8)
	_spawn_glb("rock_cluster.glb", Vector3(29, 0, -14), 2.4, Vector3.ONE * 1.3)

	# Forest trees using real pine_tree.glb + wind shader
	var tree_sc: PackedScene = load("res://assets/models/pine_tree.glb") if ResourceLoader.exists("res://assets/models/pine_tree.glb") else null
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 220:
		var tree := StaticBody3D.new()
		var x := rng.randf_range(-76, -20) if i < 170 else rng.randf_range(35, 76)
		tree.position = Vector3(x, 0, rng.randf_range(-76, 76))
		if tree_sc != null:
			var inst: Node3D = tree_sc.instantiate()
			var sc := rng.randf_range(0.88, 1.35)
			inst.scale = Vector3.ONE * sc
			inst.rotation.y = rng.randf_range(0.0, TAU)
			tree.add_child(inst)
		else:
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.2
			trunk.bottom_radius = 0.3
			trunk.height = 3.0
			var leaves := CylinderMesh.new()
			leaves.top_radius = 0.0
			leaves.bottom_radius = 1.8
			leaves.height = 4.0
			var a := part(trunk, Color(0.18, 0.11, 0.06))
			a.position.y = 1.5
			var b := part(leaves, Color(0.04, 0.12, 0.06))
			b.position.y = 4.5
			tree.add_child(a)
			tree.add_child(b)
		var col := CollisionShape3D.new()
		var shape := CylinderShape3D.new()
		shape.radius = 0.32
		shape.height = 3.0
		col.shape = shape
		col.position.y = 1.5
		tree.add_child(col)
		add_child(tree)

	# Ornate street lamps along the road
	for z in [35, 10, -15, -55]:
		if _spawn_glb("street_lamp.glb", Vector3(3.5, 0, z)) == null:
			box(Vector3(3.5, 2, z), Vector3(0.15, 4, 0.15), Color.BLACK)
		var lamp := OmniLight3D.new()
		lamp.position = Vector3(2.88, 3.95, z)
		lamp.light_color = Color(1, 0.72, 0.36)
		lamp.light_energy = 2.2
		lamp.omni_range = 12.0
		add_child(lamp)
		flicker_lights.append(lamp)

	# Subtle guiding lanterns toward forest diary3
	for pos in [Vector3(-24, 0.3, -12), Vector3(-35, 0.3, -16)]:
		var lt := OmniLight3D.new()
		lt.position = pos + Vector3(0, 0.6, 0)
		lt.light_color = Color(1.0, 0.62, 0.25)
		lt.light_energy = 1.15
		lt.omni_range = 8.0
		add_child(lt)
		flicker_lights.append(lt)

	_spawn_world_items()

	# Red Gate exit landmark
	if _spawn_glb("red_gate.glb", Vector3(0, 0, -74)) == null:
		for x in [-3, 3]:
			box(Vector3(x, 2.5, -74), Vector3(0.6, 5, 0.6), Color.DARK_RED)
	gate_beacon_light = OmniLight3D.new()
	gate_beacon_light.position = Vector3(0, 5.2, -73.2)
	gate_beacon_light.light_color = Color(1.0, 0.14, 0.10)
	gate_beacon_light.light_energy = 3.2
	gate_beacon_light.omni_range = 22.0
	add_child(gate_beacon_light)

	# Rain streaks
	rain = CPUParticles3D.new()
	var drop := BoxMesh.new()
	drop.size = Vector3(0.012, 0.55, 0.012)
	var drop_mat := StandardMaterial3D.new()
	drop_mat.albedo_color = Color(0.75, 0.84, 0.96, 0.42)
	drop_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	drop_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	drop.material = drop_mat
	rain.mesh = drop
	rain.amount = 1100 if high_quality else 380
	rain.lifetime = 0.65
	rain.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	rain.emission_box_extents = Vector3(14, 0.2, 14)
	rain.direction = Vector3(0.06, -1.0, 0.02)
	rain.spread = 2.0
	rain.initial_velocity_min = 16.0
	rain.initial_velocity_max = 20.0
	rain.emitting = false
	add_child(rain)

func interact():
	for m in items:
		if player.global_position.distance_to(m.global_position) < 2.5:
			var id: String = m.get_meta("id")
			taken.append(id)
			if id.begins_with("battery"):
				player.battery = 100.0
				pickup_bat_snd.play()
			else:
				pickup_diary_snd.play()
				_show_diary_popup(id)
			items.erase(m)
			m.queue_free()
			save_game()
			return

func _show_diary_popup(id: String):
	if not diary_popup or not diary_data.has(id):
		return
	var entry: Dictionary = diary_data[id]
	diary_popup_title.text = str(entry.get("title", "DIARY FOUND"))
	diary_popup_body.text = str(entry.get("entry", ""))
	diary_popup.visible = true
	diary_popup_t = 7.0

func diaries() -> int:
	return taken.filter(func(id): return id.begins_with("diary")).size()

func save_game():
	var cfg := ConfigFile.new()
	cfg.set_value("g", "pos", player.global_position)
	cfg.set_value("g", "health", player.health)
	cfg.set_value("g", "battery", player.battery)
	cfg.set_value("g", "taken", taken)
	cfg.set_value("g", "clock", clock)
	cfg.save(SAVE)

func _compass_text(yaw: float) -> String:
	var deg := fposmod(rad_to_deg(-yaw), 360.0)
	var dirs := ["N", "NE", "E", "SE", "S", "SW", "W", "NW"]
	var idx := int(round(deg / 45.0)) % 8
	return "— %s (%03d°) —" % [dirs[idx], int(deg)]

func _process(delta):
	item_bob_t += delta
	# Floating gentle rotation on remaining collectibles
	for m in items:
		if is_instance_valid(m):
			var by: float = float(m.get_meta("base_y", 0.6))
			m.position.y = by + sin(item_bob_t * 2.2) * 0.08
			m.rotation.y += delta * 0.9

	# Subtle horror lamp flicker & gate beacon pulse
	for lt in flicker_lights:
		if is_instance_valid(lt) and randf() < delta * 1.4:
			lt.light_energy = randf_range(0.85, 2.2)
	if gate_beacon_light:
		var pulse := 0.5 + 0.5 * sin(item_bob_t * (5.5 if diaries() == 3 else 2.2))
		gate_beacon_light.light_energy = 1.5 + pulse * (4.0 if diaries() == 3 else 2.0)

	# Cinematic slow camera sweep on title screen
	if not running:
		if menu_cam:
			menu_orbit_t += delta * 0.14
			menu_cam.position = Vector3(sin(menu_orbit_t) * 6.0 - 2.0, 2.6 + sin(menu_orbit_t * 0.6) * 0.35, 34.0 - cos(menu_orbit_t * 0.5) * 3.0)
			menu_cam.look_at(Vector3(3.0, 2.0, -14.0))
			rain.position = menu_cam.position + Vector3(0, 9, -8)
		return

	if paused:
		return

	clock = fmod(clock + delta / 30.0, 24.0)
	var day := clampf(sin((clock - 6.0) / 12.0 * PI), 0.0, 1.0)
	sun.rotation_degrees.x = -(clock - 6.0) * 15.0
	sun.light_energy = lerpf(0.08, 1.15, day)
	sky_mat.sky_top_color = Color(0.012, 0.02, 0.048).lerp(Color(0.28, 0.44, 0.66), day)
	sky_mat.sky_horizon_color = Color(0.032, 0.046, 0.082).lerp(Color(0.55, 0.64, 0.72), day)

	weather_t -= delta
	if weather_t < 0:
		weather_t = randf_range(30, 60)
		raining = not raining
		rain.emitting = raining
		if raining:
			rain_snd.play()
		else:
			rain_snd.stop()

	if raining and randf() < delta * 0.07:
		flash_t = 0.16
		if thunder_streams.size() > 0:
			thunder.stream = thunder_streams[randi() % thunder_streams.size()]
			thunder.play()

	flash_t = maxf(flash_t - delta, 0.0)
	env.ambient_light_energy = 3.2 if flash_t > 0 else lerpf(0.18, 0.78, day)
	env.fog_density = move_toward(env.fog_density, 0.058 if raining else 0.026, delta * 0.005)
	rain.position = player.position + Vector3(0, 9, 0)

	var dist: float = ghost.global_position.distance_to(player.global_position)
	beat_t -= delta
	if dist < 20.0 and beat_t <= 0:
		heart.play()
		beat_t = clampf(dist / 13.0, 0.32, 1.2)

	damage_flash_t = maxf(damage_flash_t - delta * 1.4, 0.0)
	if post_mat:
		var danger := clampf(1.0 - (dist / 18.0), 0.0, 1.0)
		if ghost.state == 2:
			danger = maxf(danger, 0.65)
		post_mat.set_shader_parameter("danger", danger)
		post_mat.set_shader_parameter("damage_flash", damage_flash_t)

	health_bar.value = player.health
	battery_bar.value = player.battery
	stamina_bar.value = player.stamina
	hud.text = "DIARIES %d/3   •   %02d:00" % [diaries(), int(clock)]
	compass_label.text = _compass_text(player.rotation.y)
	obj_label.text = "REACH THE RED GATE AT THE NORTH END OF THE ROAD" if diaries() == 3 else "FIND ALL 3 DIARIES (VILLAGE • HOSPITAL • FOREST)"

	var near_item := false
	for m in items:
		if player.global_position.distance_to(m.global_position) < 2.5:
			near_item = true
			break
	prompt_label.visible = near_item
	if near_item:
		prompt_label.text = "[ E / USE ]  PICK UP"

	if diary_popup_t > 0.0:
		diary_popup_t -= delta
		if diary_popup_t <= 0.0 and diary_popup:
			diary_popup.visible = false

	if player.health <= 0:
		finish("YOU DIED")
	elif diaries() == 3 and player.position.distance_to(Vector3(0, 0, -74)) < 4.5:
		escape_snd.play()
		finish("YOU ESCAPED")

func finish(text: String):
	running = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if player:
		player.set_physics_process(false)
	if ghost:
		ghost.set_physics_process(false)
	if ambient_snd:
		ambient_snd.stop()
	if rain_snd:
		rain_snd.stop()
	if hud_panel:
		hud_panel.visible = false
	if prompt_label:
		prompt_label.visible = false
	if compass_label:
		compass_label.visible = false
	if obj_label:
		obj_label.visible = false
	if diary_popup:
		diary_popup.visible = false
	screen(text, {"MAIN MENU": get_tree().reload_current_scene})
