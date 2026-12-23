extends CharacterBody3D

const Sfx := preload("res://sfx.gd")

var main
var health := 100.0
var battery := 100.0
var stamina := 100.0
var noise := 0.0
var crouch := false
var cam := Camera3D.new()
var torch_pivot := Node3D.new()
var torch := SpotLight3D.new()
var steps := AudioStreamPlayer.new()
var torch_on_snd := AudioStreamPlayer.new()
var torch_off_snd := AudioStreamPlayer.new()
var step_t := 0.0
var bob_t := 0.0
var shake := 0.0
var stick := Vector2.ZERO
var origin := Vector2.ZERO
var move_finger := -1
var run_finger := -1
var pads := {}
var joy_base: Panel
var joy_knob: Panel

var step_sets := {}

func _ready():
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.35
	shape.height = 1.8
	col.shape = shape
	col.position.y = 0.9
	add_child(col)

	cam.position.y = 1.65
	cam.fov = 72.0
	cam.near = 0.08
	cam.far = 220.0
	add_child(cam)

	torch_pivot.position = Vector3(0.24, -0.18, -0.12)
	cam.add_child(torch_pivot)
	torch.spot_range = 28.0
	torch.spot_angle = 30.0
	torch.spot_attenuation = 1.15
	torch.light_color = Color(1.0, 0.94, 0.80)
	torch.light_energy = 5.2
	torch.shadow_enabled = true
	torch_pivot.add_child(torch)
	cam.make_current()

	step_sets["asphalt"] = Sfx.load_variations("step_asphalt", 3)
	step_sets["grass"] = Sfx.load_variations("step_grass", 3)
	step_sets["wood"] = Sfx.load_variations("step_wood", 3)
	step_sets["tile"] = Sfx.load_variations("step_tile", 3)
	steps.stream = step_sets["asphalt"][0]
	steps.volume_db = -5.0
	add_child(steps)

	torch_on_snd.stream = Sfx.load_wav("torch_on.wav")
	torch_off_snd.stream = Sfx.load_wav("torch_off.wav")
	add_child(torch_on_snd)
	add_child(torch_off_snd)

func trigger_damage_shake(amount := 0.55):
	shake = maxf(shake, amount)
	if main and main.has_method("flash_damage"):
		main.flash_damage(amount)

func _make_touch_style(bg: Color, border: Color, radius := 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	return sb

func add_pads(ui: CanvasLayer):
	var s := get_viewport().get_visible_rect().size
	var names := ["LIGHT", "USE", "RUN", "CROUCH"]
	for i in names.size():
		var p := Label.new()
		p.text = names[i]
		p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		p.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_theme_font_size_override("font_size", 22)
		p.add_theme_color_override("font_color", Color(0.95, 0.92, 0.88))
		p.add_theme_stylebox_override("normal", _make_touch_style(Color(0.06, 0.06, 0.09, 0.52), Color(0.75, 0.68, 0.58, 0.45), 18))
		p.position = Vector2(s.x - 165, s.y - 340 + i * 78)
		p.size = Vector2(138, 64)
		p.custom_minimum_size = Vector2(138, 64)
		ui.add_child(p)
		pads[names[i]] = p

	# Subtle virtual joystick ring (shows while dragging left side)
	joy_base = Panel.new()
	joy_base.size = Vector2(130, 130)
	joy_base.add_theme_stylebox_override("panel", _make_touch_style(Color(0.05, 0.05, 0.08, 0.28), Color(0.85, 0.82, 0.78, 0.35), 65))
	joy_base.visible = false
	ui.add_child(joy_base)

	joy_knob = Panel.new()
	joy_knob.size = Vector2(54, 54)
	joy_knob.add_theme_stylebox_override("panel", _make_touch_style(Color(0.85, 0.80, 0.72, 0.45), Color(1.0, 0.96, 0.90, 0.65), 27))
	joy_knob.visible = false
	ui.add_child(joy_knob)

func look(rel: Vector2):
	rotate_y(-rel.x * 0.004)
	cam.rotation.x = clampf(cam.rotation.x - rel.y * 0.004, -1.4, 1.4)
	# Subtle flashlight lag for grounded feel
	torch_pivot.rotation.y = clampf(torch_pivot.rotation.y - rel.x * 0.0012, -0.18, 0.18)
	torch_pivot.rotation.x = clampf(torch_pivot.rotation.x - rel.y * 0.0012, -0.14, 0.14)

func press(key: String, finger: int):
	match key:
		"LIGHT":
			if battery > 0.0 or torch.visible:
				torch.visible = not torch.visible
				if torch.visible:
					torch_on_snd.play()
				else:
					torch_off_snd.play()
		"USE":
			main.interact()
		"RUN":
			run_finger = finger
		"CROUCH":
			crouch = not crouch

func _unhandled_input(e):
	if main and main.paused:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		look(e.relative)
	elif e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F:
				press("LIGHT", -1)
			KEY_E:
				press("USE", -1)
			KEY_C:
				press("CROUCH", -1)
			KEY_ESCAPE:
				if main and main.has_method("toggle_pause"):
					main.toggle_pause()
				else:
					Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and pads.is_empty():
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif e is InputEventScreenTouch:
		if not e.pressed:
			if e.index == move_finger:
				move_finger = -1
				stick = Vector2.ZERO
				if joy_base:
					joy_base.visible = false
					joy_knob.visible = false
			if e.index == run_finger:
				run_finger = -1
			return
		for key in pads:
			if pads[key].get_global_rect().has_point(e.position):
				press(key, e.index)
				return
		if e.position.x < get_viewport().get_visible_rect().size.x * 0.45:
			move_finger = e.index
			origin = e.position
			if joy_base:
				joy_base.position = origin - joy_base.size * 0.5
				joy_knob.position = origin - joy_knob.size * 0.5
				joy_base.visible = true
				joy_knob.visible = true
	elif e is InputEventScreenDrag:
		if e.index == move_finger:
			stick = ((e.position - origin) / 90.0).limit_length()
			if joy_knob:
				joy_knob.position = origin + stick * 45.0 - joy_knob.size * 0.5
		elif e.index != run_finger:
			look(e.relative)

func _current_surface() -> String:
	var p := global_position
	# Inside hospital floor
	if p.x > 8.0 and p.x < 28.0 and p.z > -43.0 and p.z < -27.0:
		return "tile"
	# Road strip
	if absf(p.x) < 2.8:
		return "asphalt"
	# Inside village houses
	for h in [Vector3(-10, 0, 15), Vector3(10, 0, 5), Vector3(-10, 0, -8)]:
		if absf(p.x - h.x) < 4.0 and absf(p.z - h.z) < 3.5:
			return "wood"
	return "grass"

func _physics_process(delta):
	var d := stick
	if Input.is_physical_key_pressed(KEY_W):
		d.y -= 1
	if Input.is_physical_key_pressed(KEY_S):
		d.y += 1
	if Input.is_physical_key_pressed(KEY_A):
		d.x -= 1
	if Input.is_physical_key_pressed(KEY_D):
		d.x += 1
	d = d.limit_length()

	var moving := d != Vector2.ZERO
	var run := moving and not crouch and stamina > 1 and (run_finger >= 0 or Input.is_physical_key_pressed(KEY_SHIFT))
	stamina = clampf(stamina + (-20.0 if run else 10.0) * delta, 0.0, 100.0)
	var speed := 6.0 if run else (1.6 if crouch else 3.5)
	var v := basis * Vector3(d.x, 0, d.y) * speed
	velocity.x = move_toward(velocity.x, v.x, 30 * delta)
	velocity.z = move_toward(velocity.z, v.z, 30 * delta)
	if not is_on_floor():
		velocity.y -= 9.8 * delta
	elif Input.is_physical_key_pressed(KEY_SPACE):
		velocity.y = 4.5
	move_and_slide()

	# Cinematic head-bob, breathing, strafe roll, FOV kick & damage shake
	var target_h := 1.0 if crouch else 1.65
	if moving and is_on_floor():
		bob_t += delta * speed * 2.15
	else:
		bob_t += delta * 1.4
	var bob_amp := 0.065 if run else (0.028 if moving else 0.012)
	var bob_y := sin(bob_t) * bob_amp
	cam.position.y = move_toward(cam.position.y, target_h, 3.0 * delta) + bob_y * 0.35
	cam.position.x = lerpf(cam.position.x, cos(bob_t * 0.5) * bob_amp * 0.35, delta * 8.0)
	cam.rotation.z = lerpf(cam.rotation.z, -d.x * 0.028, delta * 7.0)
	cam.fov = lerpf(cam.fov, 78.0 if run else (68.0 if crouch else 72.0), delta * 6.0)

	if shake > 0.0:
		shake = maxf(shake - delta * 1.6, 0.0)
		cam.h_offset = randf_range(-1.0, 1.0) * shake * 0.14
		cam.v_offset = randf_range(-1.0, 1.0) * shake * 0.14
	else:
		cam.h_offset = 0.0
		cam.v_offset = 0.0

	# Flashlight inertia return + low-battery flicker
	torch_pivot.rotation.y = lerpf(torch_pivot.rotation.y, 0.0, delta * 8.0)
	torch_pivot.rotation.x = lerpf(torch_pivot.rotation.x, 0.0, delta * 8.0)

	noise = 0.0
	if moving:
		noise = 16.0 if run else (2.0 if crouch else 7.0)
		step_t -= delta * speed
		if step_t <= 0:
			step_t = 2.0
			var surf := _current_surface()
			var list: Array = step_sets.get(surf, step_sets["asphalt"])
			if list.size() > 0:
				steps.stream = list[randi() % list.size()]
				steps.pitch_scale = randf_range(0.88, 1.12)
				steps.play()

	if torch.visible:
		battery = maxf(battery - delta * 0.6, 0.0)
		if battery < 20.0:
			torch.light_energy = 5.2 * (0.45 + 0.55 * float(randf() > 0.14))
		else:
			torch.light_energy = lerpf(torch.light_energy, 5.2, delta * 10.0)
		if battery <= 0:
			torch.visible = false
			torch_off_snd.play()
