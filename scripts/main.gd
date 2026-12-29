extends Node3D

const SAVE_PATH := "user://eclipse_hunter_save.cfg"
const WORLD_LIMIT := 27.0
const WALK_SPEED := 7.2
const GRAVITY := 18.0

var player: CharacterBody3D
var camera: Camera3D
var hud: CanvasLayer
var objective_label: Label
var status_label: Label
var level_label: Label
var title_layer: Control
var pause_layer: Control
var move_vector := Vector2.ZERO
var seals: Array[Node3D] = []
var seal_active: Array[bool] = [false, false, false]
var companion: Node3D
var altar: Node3D
var guardian: Node3D
var started := false
var completed := false
var paused := false
var shadow_mode := false
var shadow_time := 0.0
var pulse_cooldown := 0.0
var xp := 0
var level := 1
var crystals := 0
var mission_count := 0
var save_config := ConfigFile.new()
var ui_font: SystemFont

func _ready() -> void:
	_setup_environment()
	_build_world()
	_build_player()
	_build_camera()
	_build_ui()
	_load_game()
	_update_hud()

func _process(delta: float) -> void:
	if pulse_cooldown > 0.0:
		pulse_cooldown = maxf(0.0, pulse_cooldown - delta)
	if shadow_time > 0.0:
		shadow_time = maxf(0.0, shadow_time - delta)
		if shadow_time == 0.0:
			shadow_mode = false
	if companion and is_instance_valid(companion):
		_update_companion(delta)
	if camera and player:
		var desired := player.global_position + Vector3(0, 7.5, 11.5)
		camera.global_position = camera.global_position.lerp(desired, minf(1.0, delta * 4.0))
		camera.look_at(player.global_position + Vector3(0, 1.1, 0), Vector3.UP)
	if started and not paused:
		_update_hud()

func _physics_process(delta: float) -> void:
	if not player or not started or paused or completed:
		return
	var axis := move_vector
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
		axis.x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		axis.x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
		axis.y -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		axis.y += 1.0
	axis = axis.limit_length(1.0)
	var direction := Vector3(axis.x, 0.0, axis.y)
	var speed := WALK_SPEED * (1.65 if shadow_mode else 1.0)
	if direction.length_squared() > 0.01:
		player.velocity.x = direction.x * speed
		player.velocity.z = direction.z * speed
		player.rotation.y = lerp_angle(player.rotation.y, atan2(-direction.x, -direction.z), delta * 10.0)
	else:
		player.velocity.x = move_toward(player.velocity.x, 0.0, WALK_SPEED * 7.0 * delta)
		player.velocity.z = move_toward(player.velocity.z, 0.0, WALK_SPEED * 7.0 * delta)
	if not player.is_on_floor():
		player.velocity.y -= GRAVITY * delta
	else:
		player.velocity.y = 0.0
	player.move_and_slide()
	player.global_position.x = clampf(player.global_position.x, -WORLD_LIMIT, WORLD_LIMIT)
	player.global_position.z = clampf(player.global_position.z, -WORLD_LIMIT, WORLD_LIMIT)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_toggle_pause()
		elif event.keycode == KEY_E:
			_interact()
		elif event.keycode == KEY_Q:
			_summon_shadow()
		elif event.keycode == KEY_SPACE:
			_shadow_shift()
		elif event.keycode == KEY_F:
			_magic_pulse()

func _setup_environment() -> void:
	var world_env := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.018, 0.025, 0.075)
	sky_mat.sky_horizon_color = Color(0.16, 0.10, 0.20)
	sky_mat.ground_bottom_color = Color(0.018, 0.025, 0.04)
	sky_mat.ground_horizon_color = Color(0.09, 0.08, 0.14)
	sky.sky_material = sky_mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.42, 0.62)
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	world_env.environment = env
	add_child(world_env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48, -28, 0)
	sun.light_color = Color(0.62, 0.67, 1.0)
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	add_child(sun)

func _build_world() -> void:
	_add_box(self, Vector3(0, -0.55, 0), Vector3(62, 1, 62), Color(0.075, 0.10, 0.12), true)
	_add_box(self, Vector3(0, -0.02, 0), Vector3(11, 0.08, 42), Color(0.16, 0.15, 0.19), false)
	for i in range(18):
		var side := -1.0 if i % 2 == 0 else 1.0
		var z := -22.0 + float(i) * 2.55
		_add_tree(Vector3(side * (8.0 + float(i % 3)), 0, z), 0.8 + float(i % 4) * 0.15)
	for i in range(10):
		var x := -23.0 + float(i) * 5.1
		_add_pillar(Vector3(x, 0, -24.0), 2.0 + float(i % 3) * 0.5)
		_add_pillar(Vector3(x, 0, 24.0), 1.8 + float((i + 1) % 3) * 0.4)
	for i in range(12):
		var angle := TAU * float(i) / 12.0
		_add_crystal(Vector3(cos(angle) * 16.0, 0.0, sin(angle) * 16.0))
	_add_rune(Vector3(-10, 0, -10), 0)
	_add_rune(Vector3(10, 0, -8), 1)
	_add_rune(Vector3(0, 0, 12), 2)
	_build_altar()
	_add_ruin_arch(Vector3(0, 0, -23))
	for i in range(7):
		_add_rock(Vector3(randf_range(-24, 24), 0, randf_range(-24, 24)), randf_range(0.5, 1.3))

func _build_player() -> void:
	player = CharacterBody3D.new()
	player.name = "Wayfarer"
	player.position = Vector3(0, 0.2, 4)
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.48
	capsule.height = 1.9
	shape.shape = capsule
	shape.position.y = 0.95
	player.add_child(shape)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = 0.48
	mesh.height = 1.9
	body.mesh = mesh
	body.position.y = 0.95
	body.material_override = _mat(Color(0.10, 0.13, 0.23), 0.15)
	player.add_child(body)
	var mantle := MeshInstance3D.new()
	var mantle_mesh := BoxMesh.new()
	mantle_mesh.size = Vector3(0.85, 0.95, 0.18)
	mantle.mesh = mantle_mesh
	mantle.position = Vector3(0, 1.1, 0.28)
	mantle.material_override = _mat(Color(0.26, 0.12, 0.34), 0.25)
	player.add_child(mantle)
	var aura := OmniLight3D.new()
	aura.light_color = Color(0.24, 0.56, 1.0)
	aura.light_energy = 0.8
	aura.omni_range = 4.5
	aura.position.y = 1.2
	player.add_child(aura)
	add_child(player)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.position = Vector3(0, 7.5, 15.5)
	camera.current = true
	camera.fov = 68.0
	add_child(camera)
	camera.look_at(player.global_position + Vector3(0, 1, 0), Vector3.UP)

func _add_rune(pos: Vector3, index: int) -> void:
	var rune := Node3D.new()
	rune.position = pos
	rune.name = "AncientSeal_%d" % index
	var base := MeshInstance3D.new()
	var cylinder := CylinderMesh.new()
	cylinder.top_radius = 1.0
	cylinder.bottom_radius = 1.15
	cylinder.height = 0.22
	base.mesh = cylinder
	base.position.y = 0.12
	base.material_override = _mat(Color(0.12, 0.16, 0.25))
	rune.add_child(base)
	var ring := MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.86
	torus.outer_radius = 0.96
	ring.mesh = torus
	ring.position.y = 0.28
	ring.material_override = _mat(Color(0.12, 0.55, 0.95), 0.4, true)
	rune.add_child(ring)
	var glyph := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.18, 1.25, 0.18)
	glyph.mesh = box
	glyph.position.y = 0.95
	glyph.material_override = _mat(Color(0.25, 0.75, 1.0), 0.8, true)
	rune.add_child(glyph)
	var light := OmniLight3D.new()
	light.light_color = Color(0.15, 0.55, 1.0)
	light.light_energy = 0.45
	light.omni_range = 4.0
	light.position.y = 1.0
	rune.add_child(light)
	add_child(rune)
	seals.append(rune)

func _build_altar() -> void:
	altar = Node3D.new()
	altar.position = Vector3(0, 0, -17)
	altar.name = "EclipseAltar"
	_add_box(altar, Vector3(0, 0.7, 0), Vector3(4.0, 1.4, 3.0), Color(0.12, 0.13, 0.21), false)
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 1.0
	sphere.height = 2.0
	orb.mesh = sphere
	orb.position.y = 3.2
	orb.material_override = _mat(Color(0.10, 0.35, 0.8), 0.8, true)
	orb.name = "EclipseCore"
	altar.add_child(orb)
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.12, 0.35, 1.0)
	glow.light_energy = 1.2
	glow.omni_range = 9.0
	glow.position.y = 3.0
	altar.add_child(glow)
	guardian = Node3D.new()
	guardian.name = "SleepingWarden"
	guardian.position = Vector3(0, 1.0, -22)
	var statue := MeshInstance3D.new()
	var statue_mesh := CapsuleMesh.new()
	statue_mesh.radius = 1.3
	statue_mesh.height = 5.2
	statue.mesh = statue_mesh
	statue.material_override = _mat(Color(0.09, 0.11, 0.18), 0.2)
	statue.position.y = 2.5
	guardian.add_child(statue)
	altar.add_child(guardian)
	add_child(altar)

func _add_tree(pos: Vector3, scale_factor: float) -> void:
	var tree := Node3D.new()
	tree.position = pos
	var trunk := MeshInstance3D.new()
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.22 * scale_factor
	trunk_mesh.bottom_radius = 0.38 * scale_factor
	trunk_mesh.height = 3.2 * scale_factor
	trunk.mesh = trunk_mesh
	trunk.position.y = 1.6 * scale_factor
	trunk.material_override = _mat(Color(0.12, 0.09, 0.12))
	tree.add_child(trunk)
	for j in range(3):
		var crown := MeshInstance3D.new()
		var crown_mesh := SphereMesh.new()
		crown_mesh.radius = (1.35 - float(j) * 0.18) * scale_factor
		crown_mesh.height = crown_mesh.radius * 1.8
		crown.mesh = crown_mesh
		crown.position = Vector3(0, (3.0 + float(j) * 0.75) * scale_factor, 0)
		crown.material_override = _mat(Color(0.045 + float(j) * 0.01, 0.12, 0.105))
		tree.add_child(crown)
	add_child(tree)

func _add_pillar(pos: Vector3, height: float) -> void:
	var pillar := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.42
	mesh.bottom_radius = 0.58
	mesh.height = height
	pillar.mesh = mesh
	pillar.position = pos + Vector3(0, height * 0.5, 0)
	pillar.material_override = _mat(Color(0.17, 0.18, 0.25))
	add_child(pillar)
	var cap := MeshInstance3D.new()
	var cap_mesh := BoxMesh.new()
	cap_mesh.size = Vector3(1.4, 0.22, 1.4)
	cap.mesh = cap_mesh
	cap.position = pos + Vector3(0, height, 0)
	cap.material_override = _mat(Color(0.28, 0.25, 0.34))
	add_child(cap)

func _add_crystal(pos: Vector3) -> void:
	var crystal := MeshInstance3D.new()
	var mesh := PrismMesh.new()
	mesh.size = Vector3(0.65, 1.8, 0.65)
	crystal.mesh = mesh
	crystal.position = pos + Vector3(0, 0.9, 0)
	crystal.rotation_degrees = Vector3(0, randf_range(0, 360), 0)
	crystal.material_override = _mat(Color(0.12, 0.38, 0.68), 0.65, true)
	add_child(crystal)

func _add_rock(pos: Vector3, size: float) -> void:
	var rock := MeshInstance3D.new()
	var mesh := SphereMesh.new()
	mesh.radius = size
	mesh.height = size * 1.2
	rock.mesh = mesh
	rock.position = pos + Vector3(0, size * 0.42, 0)
	rock.scale = Vector3(1.0, 0.7, 1.15)
	rock.material_override = _mat(Color(0.16, 0.16, 0.21))
	add_child(rock)

func _add_ruin_arch(pos: Vector3) -> void:
	for side in [-1.0, 1.0]:
		_add_box(self, pos + Vector3(side * 4.0, 3.0, 0), Vector3(0.9, 6.0, 1.0), Color(0.18, 0.17, 0.25), false)
	_add_box(self, pos + Vector3(0, 6.0, 0), Vector3(8.8, 0.8, 1.0), Color(0.24, 0.21, 0.31), false)

func _add_box(parent: Node, pos: Vector3, size: Vector3, color: Color, collision: bool) -> void:
	var body := StaticBody3D.new() if collision else Node3D.new()
	body.position = pos
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = _mat(color)
	body.add_child(mesh_instance)
	if collision:
		var shape_node := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = size
		shape_node.shape = shape
		body.add_child(shape_node)
	parent.add_child(body)

func _mat(color: Color, emission: float = 0.0, glow: bool = false) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 0.82
	if glow:
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = maxf(0.2, emission)
	return material

func _build_ui() -> void:
	hud = CanvasLayer.new()
	add_child(hud)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(root)
	var top := PanelContainer.new()
	top.position = Vector2(22, 18)
	top.custom_minimum_size = Vector2(440, 82)
	root.add_child(top)
	var top_box := VBoxContainer.new()
	top_box.add_theme_constant_override("separation", 3)
	top.add_child(top_box)
	level_label = Label.new()
	level_label.add_theme_font_size_override("font_size", 20)
	top_box.add_child(level_label)
	objective_label = Label.new()
	objective_label.add_theme_font_size_override("font_size", 15)
	top_box.add_child(objective_label)
	status_label = Label.new()
	status_label.position = Vector2(22, 112)
	status_label.add_theme_font_size_override("font_size", 15)
	root.add_child(status_label)
	var menu_button := _make_button("Ⅱ", Vector2(70, 56))
	menu_button.position = Vector2(1180, 20)
	menu_button.pressed.connect(_toggle_pause)
	root.add_child(menu_button)
	var controls := HBoxContainer.new()
	controls.position = Vector2(20, 530)
	controls.add_theme_constant_override("separation", 8)
	root.add_child(controls)
	var dpad := GridContainer.new()
	dpad.columns = 3
	dpad.add_theme_constant_override("h_separation", 5)
	dpad.add_theme_constant_override("v_separation", 5)
	controls.add_child(dpad)
	_add_spacer(dpad)
	_add_direction_button(dpad, "▲", Vector2(0, -1))
	_add_spacer(dpad)
	_add_direction_button(dpad, "◀", Vector2(-1, 0))
	_add_spacer(dpad)
	_add_direction_button(dpad, "▶", Vector2(1, 0))
	_add_spacer(dpad)
	_add_direction_button(dpad, "▼", Vector2(0, 1))
	var action_spacer := Control.new()
	action_spacer.custom_minimum_size = Vector2(520, 1)
	controls.add_child(action_spacer)
	var actions := VBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	controls.add_child(actions)
	var row1 := HBoxContainer.new()
	actions.add_child(row1)
	var pulse_button := _make_button("PULSE", Vector2(112, 54))
	pulse_button.pressed.connect(_magic_pulse)
	row1.add_child(pulse_button)
	var shadow_button := _make_button("SHADOW", Vector2(112, 54))
	shadow_button.pressed.connect(_summon_shadow)
	row1.add_child(shadow_button)
	var row2 := HBoxContainer.new()
	actions.add_child(row2)
	var shift_button := _make_button("SHIFT", Vector2(112, 54))
	shift_button.pressed.connect(_shadow_shift)
	row2.add_child(shift_button)
	var interact_button := _make_button("INTERACT", Vector2(112, 54))
	interact_button.pressed.connect(_interact)
	row2.add_child(interact_button)
	title_layer = Control.new()
	title_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(title_layer)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.02, 0.055, 0.88)
	title_layer.add_child(shade)
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_CENTER)
	title_box.position = Vector2(-280, -145)
	title_box.custom_minimum_size = Vector2(560, 290)
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	title_box.add_theme_constant_override("separation", 18)
	title_layer.add_child(title_box)
	var title := Label.new()
	title.text = "E C L I P S E   H U N T E R"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", 34)
	title_box.add_child(title)
	var subtitle := Label.new()
	subtitle.text = "THE VEILWOOD AWAKENS"
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	subtitle.add_theme_font_size_override("font_size", 18)
	title_box.add_child(subtitle)
	var begin := _make_button("BEGIN JOURNEY", Vector2(250, 64))
	begin.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	begin.pressed.connect(_start_game)
	title_box.add_child(begin)
	var hint := Label.new()
	hint.text = "Explore the ruins • Awaken three ancient seals • Reach the Eclipse Altar"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 14)
	title_box.add_child(hint)
	pause_layer = Control.new()
	pause_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_layer.visible = false
	hud.add_child(pause_layer)
	var pause_shade := ColorRect.new()
	pause_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_shade.color = Color(0.01, 0.02, 0.05, 0.82)
	pause_layer.add_child(pause_shade)
	var pause_box := VBoxContainer.new()
	pause_box.set_anchors_preset(Control.PRESET_CENTER)
	pause_box.position = Vector2(-170, -100)
	pause_box.custom_minimum_size = Vector2(340, 200)
	pause_box.alignment = BoxContainer.ALIGNMENT_CENTER
	pause_box.add_theme_constant_override("separation", 12)
	pause_layer.add_child(pause_box)
	var pause_title := Label.new()
	pause_title.text = "PAUSED"
	pause_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_title.add_theme_font_size_override("font_size", 30)
	pause_box.add_child(pause_title)
	var resume := _make_button("RESUME", Vector2(250, 54))
	resume.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	resume.pressed.connect(_toggle_pause)
	pause_box.add_child(resume)
	var save_button := _make_button("SAVE JOURNEY", Vector2(250, 54))
	save_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	save_button.pressed.connect(_save_game)
	pause_box.add_child(save_button)

func _make_button(text_value: String, button_size: Vector2) -> Button:
	var button := Button.new()
	button.text = text_value
	button.custom_minimum_size = button_size
	button.add_theme_font_size_override("font_size", 16)
	button.add_theme_color_override("font_color", Color(0.9, 0.95, 1.0))
	button.add_theme_color_override("font_hover_color", Color(0.35, 0.8, 1.0))
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color(0.055, 0.09, 0.16, 0.92)
	normal.border_color = Color(0.18, 0.42, 0.72, 0.9)
	normal.set_border_width_all(2)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	button.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate()
	hover.bg_color = Color(0.10, 0.19, 0.3, 0.98)
	button.add_theme_stylebox_override("hover", hover)
	return button

func _add_spacer(parent: GridContainer) -> void:
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(62, 52)
	parent.add_child(spacer)

func _add_direction_button(parent: GridContainer, caption: String, direction: Vector2) -> void:
	var button := _make_button(caption, Vector2(62, 52))
	button.button_down.connect(_set_move.bind(direction))
	button.button_up.connect(_set_move.bind(Vector2.ZERO))
	parent.add_child(button)

func _set_move(value: Vector2) -> void:
	move_vector = value

func _start_game() -> void:
	started = true
	title_layer.visible = false
	_save_game()

func _toggle_pause() -> void:
	if not started or completed:
		return
	paused = not paused
	pause_layer.visible = paused
	get_tree().paused = paused

func _magic_pulse() -> void:
	if not started or paused or pulse_cooldown > 0.0:
		return
	pulse_cooldown = 1.2
	var activated := false
	for i in range(seals.size()):
		if not seal_active[i] and player.global_position.distance_to(seals[i].global_position) < 5.5:
			_activate_seal(i)
			activated = true
	if not activated:
		status_label.text = "Ancient energy ripples outward. Move closer to a seal."
	else:
		status_label.text = "Seal awakened. The forest remembers."

func _activate_seal(index: int) -> void:
	if seal_active[index]:
		return
	seal_active[index] = true
	var rune := seals[index]
	for child in rune.get_children():
		if child is MeshInstance3D:
			child.material_override = _mat(Color(0.25, 0.82, 1.0), 1.3, true)
		elif child is OmniLight3D:
			child.light_energy = 2.2
			child.light_color = Color(0.25, 0.8, 1.0)
	xp += 100
	crystals += 3
	mission_count += 1
	if xp >= level * 250:
		xp -= level * 250
		level += 1
	if _all_seals_active():
		status_label.text = "All seals awakened. The Eclipse Altar is now open."
		guardian.visible = true
		var core := altar.get_node("EclipseCore") as MeshInstance3D
		core.material_override = _mat(Color(0.3, 0.72, 1.0), 2.0, true)
	_save_game()
	_update_hud()

func _all_seals_active() -> bool:
	for active in seal_active:
		if not active:
			return false
	return true

func _summon_shadow() -> void:
	if not started or paused:
		return
	if companion and is_instance_valid(companion):
		companion.queue_free()
		companion = null
		status_label.text = "Your shadow companion returns to the veil."
		return
	companion = Node3D.new()
	companion.name = "VeilCompanion"
	var orb := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.42
	sphere.height = 0.84
	orb.mesh = sphere
	orb.material_override = _mat(Color(0.25, 0.62, 1.0), 1.7, true)
	companion.add_child(orb)
	var light := OmniLight3D.new()
	light.light_color = Color(0.15, 0.45, 1.0)
	light.light_energy = 1.5
	light.omni_range = 5.0
	companion.add_child(light)
	companion.global_position = player.global_position + Vector3(1.2, 1.4, 0.8)
	add_child(companion)
	status_label.text = "Shadow companion summoned. It will seek the nearest dormant seal."

func _update_companion(delta: float) -> void:
	if not started or paused or completed:
		return
	var target: Node3D
	var best_distance := INF
	for i in range(seals.size()):
		if not seal_active[i]:
			var distance := companion.global_position.distance_to(seals[i].global_position + Vector3(0, 1.2, 0))
			if distance < best_distance:
				best_distance = distance
				target = seals[i]
	if target:
		var destination := target.global_position + Vector3(0, 1.4, 0)
		companion.global_position = companion.global_position.move_toward(destination, delta * 6.0)
		companion.rotate_y(delta * 1.8)
		if companion.global_position.distance_to(destination) < 1.4:
			var index := seals.find(target)
			if index >= 0:
				_activate_seal(index)
	else:
		var follow := player.global_position + Vector3(1.4, 1.4, 1.2)
		companion.global_position = companion.global_position.lerp(follow, delta * 2.5)

func _shadow_shift() -> void:
	if not started or paused:
		return
	shadow_mode = true
	shadow_time = 4.0
	status_label.text = "Veil Shift: movement enhanced for four seconds."

func _interact() -> void:
	if not started or paused or completed:
		return
	if _all_seals_active() and player.global_position.distance_to(altar.global_position) < 7.0:
		_complete_mission()
	else:
		status_label.text = "Explore the Veilwood and awaken the three ancient seals."

func _complete_mission() -> void:
	completed = true
	xp += 300
	crystals += 15
	mission_count += 1
	_save_game()
	var overlay := Control.new()
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.add_child(overlay)
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.015, 0.02, 0.055, 0.9)
	overlay.add_child(shade)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position = Vector2(-280, -100)
	box.custom_minimum_size = Vector2(560, 200)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 16)
	overlay.add_child(box)
	var heading := Label.new()
	heading.text = "THE VEILWOOD REMEMBERS"
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	heading.add_theme_font_size_override("font_size", 30)
	box.add_child(heading)
	var detail := Label.new()
	detail.text = "The ancient guardian has awakened. Your journey has only begun."
	detail.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	detail.add_theme_font_size_override("font_size", 16)
	box.add_child(detail)
	var close := _make_button("RETURN TO THE VEILWOOD", Vector2(300, 58))
	close.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	close.pressed.connect(func():
		overlay.queue_free()
		completed = false
		started = true
		status_label.text = "The first chapter is complete. Explore freely."
	)
	box.add_child(close)

func _update_hud() -> void:
	if not objective_label:
		return
	var count := 0
	for active in seal_active:
		if active:
			count += 1
	level_label.text = "WAYFARER  •  LEVEL %d     XP %d     CRYSTALS %d" % [level, xp, crystals]
	if count < 3:
		objective_label.text = "OBJECTIVE  •  Awaken the ancient seals  %d / 3" % count
	else:
		objective_label.text = "OBJECTIVE  •  Reach the Eclipse Altar and interact"
	if not shadow_mode and started and not completed and pulse_cooldown <= 0.0:
		status_label.text = "PULSE ready  •  SHADOW companion  •  SHIFT traversal"

func _save_game() -> void:
	save_config.set_value("progress", "xp", xp)
	save_config.set_value("progress", "level", level)
	save_config.set_value("progress", "crystals", crystals)
	save_config.set_value("progress", "mission_count", mission_count)
	save_config.set_value("progress", "seal_active", seal_active)
	save_config.set_value("player", "position", player.global_position if player else Vector3(0, 0.2, 4))
	save_config.save(SAVE_PATH)
	if status_label:
		status_label.text = "Journey saved locally."

func _load_game() -> void:
	if save_config.load(SAVE_PATH) != OK:
		return
	xp = int(save_config.get_value("progress", "xp", 0))
	level = int(save_config.get_value("progress", "level", 1))
	crystals = int(save_config.get_value("progress", "crystals", 0))
	mission_count = int(save_config.get_value("progress", "mission_count", 0))
	var saved_seals = save_config.get_value("progress", "seal_active", [false, false, false])
	for i in range(mini(3, saved_seals.size())):
		seal_active[i] = bool(saved_seals[i])
		if seal_active[i]:
			_activate_saved_seal(i)
	var saved_position = save_config.get_value("player", "position", Vector3(0, 0.2, 4))
	if player and saved_position is Vector3:
		player.global_position = saved_position

func _activate_saved_seal(index: int) -> void:
	var rune := seals[index]
	for child in rune.get_children():
		if child is MeshInstance3D:
			child.material_override = _mat(Color(0.25, 0.82, 1.0), 1.3, true)
		elif child is OmniLight3D:
			child.light_energy = 2.2
			child.light_color = Color(0.25, 0.8, 1.0)
	if _all_seals_active() and guardian:
		var core := altar.get_node("EclipseCore") as MeshInstance3D
		core.material_override = _mat(Color(0.3, 0.72, 1.0), 2.0, true)
		guardian.visible = true
