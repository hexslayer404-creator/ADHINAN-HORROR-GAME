extends CharacterBody3D

const Sfx := preload("res://sfx.gd")

enum {PATROL, INVESTIGATE, CHASE}

var player
var main
var state := PATROL
var target := Vector3(0, 0, -20)
var lost_t := 0.0
var hit_t := 0.0
var dodge_t := 0.0
var bob_t := 0.0
var prev_state := PATROL
var sting_cd := 0.0

var visual_root: Node3D
var aura_light: OmniLight3D
var shroud_mat: ShaderMaterial
var sting_snd: AudioStreamPlayer
var hit_snd: AudioStreamPlayer

func _ready():
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = 0.4
	shape.height = 1.6
	col.shape = shape
	col.position.y = 1.0
	add_child(col)

	visual_root = Node3D.new()
	add_child(visual_root)

	# Load real procedural GLB revenant model, with fallback to original geometry
	var model_path := "res://assets/models/ghost_revenant.glb"
	var loaded_model := false
	if ResourceLoader.exists(model_path):
		var scene: Resource = load(model_path)
		if scene is PackedScene:
			var inst: Node = (scene as PackedScene).instantiate()
			visual_root.add_child(inst)
			_apply_shroud_shader(inst)
			loaded_model = true

	if not loaded_model:
		var robe := CylinderMesh.new()
		robe.top_radius = 0.18
		robe.bottom_radius = 0.55
		robe.height = 1.6
		add_part(robe, Vector3(0, 0.9, 0), Color(0.85, 0.88, 0.9), 0.12)
		var head := SphereMesh.new()
		head.radius = 0.2
		head.height = 0.4
		add_part(head, Vector3(0, 1.85, 0), Color(0.75, 0.78, 0.75), 0.12)
		var hair := BoxMesh.new()
		hair.size = Vector3(0.48, 0.9, 0.18)
		add_part(hair, Vector3(0, 1.6, 0.16), Color(0.01, 0.01, 0.01), 0.0)
		for x in [-0.07, 0.07]:
			var eye := SphereMesh.new()
			eye.radius = 0.03
			eye.height = 0.06
			add_part(eye, Vector3(x, 1.88, -0.19), Color.RED, 2.0)

	# Eerie rim aura light so silhouette reads in dark rain & fog
	aura_light = OmniLight3D.new()
	aura_light.position = Vector3(0, 1.55, -0.2)
	aura_light.light_color = Color(0.5, 0.72, 0.95)
	aura_light.light_energy = 1.1
	aura_light.omni_range = 7.5
	add_child(aura_light)

	sting_snd = AudioStreamPlayer.new()
	sting_snd.stream = Sfx.load_wav("horror_sting.wav")
	sting_snd.volume_db = -3.0
	add_child(sting_snd)

	hit_snd = AudioStreamPlayer.new()
	hit_snd.stream = Sfx.load_wav("damage_hit.wav")
	hit_snd.volume_db = -1.0
	add_child(hit_snd)

func _apply_shroud_shader(node: Node):
	if node is MeshInstance3D:
		var mat_name := ""
		if node.mesh and node.mesh.get_surface_count() > 0:
			var orig_mat: Material = node.mesh.surface_get_material(0)
			if orig_mat:
				mat_name = orig_mat.resource_name.to_lower()
		if "shroud" in mat_name:
			var sh_path := "res://shaders/ghost_shroud.gdshader"
			if ResourceLoader.exists(sh_path):
				shroud_mat = ShaderMaterial.new()
				shroud_mat.shader = load(sh_path)
				var tex_path := "res://assets/textures/ghost_cloth_albedo.png"
				if ResourceLoader.exists(tex_path):
					shroud_mat.set_shader_parameter("cloth_tex", load(tex_path))
				node.material_override = shroud_mat
	for c in node.get_children():
		_apply_shroud_shader(c)

func add_part(mesh: Mesh, pos: Vector3, color: Color, glow: float):
	var m := MeshInstance3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = glow
	m.mesh = mesh
	m.material_override = mat
	m.position = pos
	visual_root.add_child(m)

func sees() -> bool:
	var eye := global_position + Vector3.UP * 1.7
	var head_pos: Vector3 = player.cam.global_position
	var to := head_pos - eye
	var reach := 22.0 if player.torch.visible else 11.0
	if player.crouch:
		reach *= 0.5
	if to.length() > reach or (to.length() > 3.0 and (-basis.z).angle_to(to) > 1.2):
		return false
	var query := PhysicsRayQueryParameters3D.create(eye, head_pos, 0xFFFFFFFF, [get_rid()])
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(query)
	return hit.is_empty() or hit.collider == player

func random_point() -> Vector3:
	return Vector3(randf_range(-60, 60), 0, randf_range(-60, 60))

func _physics_process(delta):
	bob_t += delta
	sting_cd = maxf(sting_cd - delta, 0.0)
	prev_state = state

	if sees():
		state = CHASE
		lost_t = 4.0
		target = player.global_position
	elif state == CHASE:
		lost_t -= delta
		if lost_t > 2.0:
			target = player.global_position
		elif lost_t <= 0:
			state = PATROL
	elif global_position.distance_to(player.global_position) < player.noise:
		state = INVESTIGATE
		target = player.global_position

	# Trigger cinematic horror sting when first spotting the player
	if state == CHASE and prev_state != CHASE and sting_cd <= 0.0:
		sting_snd.play()
		sting_cd = 12.0

	var to := target - global_position
	to.y = 0
	if to.length() < 1.0 and state != CHASE:
		state = PATROL
		target = random_point()
	var dir := to.normalized()
	if dodge_t > 0:
		dodge_t -= delta
		dir = dir.rotated(Vector3.UP, 1.5)
	var speeds := [1.8, 2.8, 4.6]
	var speed: float = speeds[state]
	velocity = dir * speed
	move_and_slide()
	position.y = 0

	var dist: float = global_position.distance_to(player.global_position)
	if get_slide_collision_count() > 0 and dodge_t <= 0 and dist > 2.0:
		dodge_t = 0.6
		if state == PATROL and randf() < 0.3:
			target = random_point()
	if dir.length() > 0.1:
		look_at(global_position + dir)

	# Cinematic haunting float & aura intensity shift
	var anger := 1.0 if state == CHASE else (0.45 if state == INVESTIGATE else 0.0)
	visual_root.position.y = sin(bob_t * (2.2 + anger * 2.5)) * 0.12 + 0.08
	visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.18 if state == CHASE else 0.04, delta * 3.0)
	if shroud_mat:
		shroud_mat.set_shader_parameter("anger", lerpf(float(shroud_mat.get_shader_parameter("anger")), anger, delta * 2.5))
	aura_light.light_color = aura_light.light_color.lerp(
		Color(0.95, 0.16, 0.12) if state == CHASE else Color(0.50, 0.72, 0.95),
		delta * 3.0
	)
	aura_light.light_energy = lerpf(aura_light.light_energy, 2.1 if state == CHASE else 0.95, delta * 3.0)

	hit_t -= delta
	if hit_t <= 0 and dist < 1.4:
		player.health -= 35
		hit_snd.play()
		if player.has_method("trigger_damage_shake"):
			player.trigger_damage_shake(0.65)
		hit_t = 1.5
