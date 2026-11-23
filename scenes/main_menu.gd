extends Control
## Menu utama. Start button dibuat lebih hidup: ada entrance, idle,
## hover, tekan, sparkle, dan SFX ringan.

const ARENA_SCENE := "res://scenes/main_arena.tscn"
const STAR_TEXTURE := preload("res://assets/ui/bintang.png")

const BUTTON_HOVER_SCALE := Vector2(1.055, 1.055)
const BUTTON_PRESS_SCALE := Vector2(0.9, 0.9)
const BUTTON_HOVER_TINT := Color(1.1, 1.07, 0.98, 1.0)
const GLOW_LOW := Color(0.3, 0.2, 0.05, 1.0)
const GLOW_HIGH := Color(0.55, 0.38, 0.1, 1.0)

@onready var background: TextureRect = $Background
@onready var main_char: TextureRect = $MainChar
@onready var start_button: TextureButton = $StartButton

var _leaving := false
var _ready_for_input := false
var _hovered := false
var _focused := false
var _down := false
var _char_home := Vector2.ZERO
var _button_home := Vector2.ZERO
var _star_texture: AtlasTexture
var _glow: TextureRect
var _glow_pulse: Tween
var _ambient_particles: CPUParticles2D
var _button_tween: Tween
var _sfx := {}
var _sfx_players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	_setup_star_texture()
	_setup_sfx()
	_setup_button()
	_prepare_entrance()
	# Tunggu layout selesai supaya pivot dan ukuran tombol sudah benar.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_play_entrance()


func _prepare_entrance() -> void:
	_char_home = main_char.position
	_button_home = start_button.position

	main_char.position = _char_home + Vector2(-170, 0)
	main_char.modulate = Color(1, 1, 1, 0)

	start_button.position = _button_home + Vector2(0, 56)
	start_button.scale = Vector2(0.7, 0.7)
	start_button.modulate = Color(1, 1, 1, 0)
	start_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_button.focus_mode = Control.FOCUS_NONE


func _play_entrance() -> void:
	# Background bernapas pelan.
	background.pivot_offset = background.size * 0.5
	var bg_tween := create_tween().set_loops()
	bg_tween.tween_property(background, "scale", Vector2(1.025, 1.025), 8.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	bg_tween.tween_property(background, "scale", Vector2.ONE, 8.0) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

	# Chef masuk dari kiri lalu sway pelan.
	main_char.pivot_offset = Vector2(main_char.size.x * 0.5, main_char.size.y)
	var char_tween := create_tween().set_parallel(true)
	char_tween.tween_property(main_char, "position", _char_home, 0.7) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	char_tween.tween_property(main_char, "modulate:a", 1.0, 0.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	char_tween.chain().tween_callback(_start_char_idle)

	# Start button pop-in.
	start_button.pivot_offset = start_button.size * 0.5
	var btn_tween := create_tween().set_parallel(true)
	btn_tween.tween_property(start_button, "position", _button_home, 0.55) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	btn_tween.tween_property(start_button, "scale", Vector2.ONE, 0.55) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_delay(0.1)
	btn_tween.tween_property(start_button, "modulate:a", 1.0, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT).set_delay(0.1)
	btn_tween.chain().tween_callback(_on_button_entrance_done)

	_setup_glow()
	_animate_glow_in()
	_setup_ambient_sparkles()


func _start_char_idle() -> void:
	if not is_inside_tree():
		return
	main_char.position = _char_home
	var tween := create_tween().set_loops()
	tween.tween_property(main_char, "rotation", 0.006, 1.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(main_char, "rotation", -0.006, 2.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(main_char, "rotation", 0.0, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _on_button_entrance_done() -> void:
	if not is_inside_tree():
		return
	_start_button_idle()
	_ready_for_input = true
	start_button.mouse_filter = Control.MOUSE_FILTER_STOP
	start_button.focus_mode = Control.FOCUS_ALL
	if _ambient_particles:
		_ambient_particles.emitting = true
	# Sparkle kecil saat tombol mendarat.
	_spawn_particles(
		start_button,
		start_button.size * 0.5,
		10,
		Color(1.0, 0.88, 0.4, 1.0),
		0.35,
		Vector2(0, 180),
		Vector2(0, -1),
		0.55,
		30.0,
		0.55
	)


func _start_button_idle() -> void:
	start_button.position = _button_home
	var tween := create_tween().set_loops()
	tween.tween_property(start_button, "position:y", _button_home.y - 5.0, 1.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(start_button, "position:y", _button_home.y + 2.0, 1.5) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(start_button, "position:y", _button_home.y, 1.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Glow emas di belakang tombol Start.
func _setup_glow() -> void:
	_glow = TextureRect.new()
	_glow.name = "StartGlow"
	_glow.texture = start_button.texture_normal
	_glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_glow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.show_behind_parent = true

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_glow.material = mat

	start_button.add_child(_glow)
	_glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow.pivot_offset = _glow.size * 0.5
	_glow.scale = Vector2(1.02, 1.02)
	_glow.modulate = Color(GLOW_LOW.r, GLOW_LOW.g, GLOW_LOW.b, 0.0)


func _animate_glow_in() -> void:
	var intro := create_tween().set_parallel(true)
	intro.tween_property(_glow, "modulate", GLOW_LOW, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro.tween_property(_glow, "scale", Vector2(1.045, 1.045), 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro.chain().tween_callback(_start_glow_pulse)


func _start_glow_pulse() -> void:
	if not is_instance_valid(_glow):
		return
	_glow_pulse = create_tween().set_loops()
	_glow_pulse.tween_property(_glow, "modulate", GLOW_HIGH, 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_pulse.parallel().tween_property(_glow, "scale", Vector2(1.065, 1.065), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_pulse.tween_property(_glow, "modulate", GLOW_LOW, 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	_glow_pulse.parallel().tween_property(_glow, "scale", Vector2(1.035, 1.035), 1.4) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


## Sparkle kecil yang melayang pelan di sekitar tombol.
func _setup_ambient_sparkles() -> void:
	_ambient_particles = CPUParticles2D.new()
	_ambient_particles.name = "Sparkles"
	_ambient_particles.texture = _star_texture
	_ambient_particles.position = start_button.size * 0.5
	_ambient_particles.z_index = 5
	_ambient_particles.amount = 9
	_ambient_particles.lifetime = 3.0
	_ambient_particles.preprocess = 1.0
	_ambient_particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	_ambient_particles.emission_sphere_radius = 200.0
	_ambient_particles.direction = Vector2(0, -1)
	_ambient_particles.spread = 70.0
	_ambient_particles.gravity = Vector2(0, -14)
	_ambient_particles.initial_velocity_min = 8.0
	_ambient_particles.initial_velocity_max = 22.0
	_ambient_particles.angular_velocity_min = -50.0
	_ambient_particles.angular_velocity_max = 50.0
	_ambient_particles.scale_amount_min = 0.028
	_ambient_particles.scale_amount_max = 0.06
	_ambient_particles.color = Color(1.0, 0.95, 0.65, 0.85)

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_ambient_particles.material = mat

	_ambient_particles.emitting = false
	start_button.add_child(_ambient_particles)


func _setup_button() -> void:
	# Batasi area klik ke bentuk tombol, bukan seluruh padding transparan.
	if start_button.texture_normal:
		var image := start_button.texture_normal.get_image()
		if image:
			var mask := BitMap.new()
			mask.create_from_image_alpha(image, 0.1)
			start_button.texture_click_mask = mask

	start_button.pivot_offset = start_button.size * 0.5
	start_button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	start_button.mouse_entered.connect(_on_button_hover.bind(true))
	start_button.mouse_exited.connect(_on_button_hover.bind(false))
	start_button.focus_entered.connect(_on_button_focus.bind(true))
	start_button.focus_exited.connect(_on_button_focus.bind(false))
	start_button.button_down.connect(_on_button_down)
	start_button.button_up.connect(_on_button_up)


func _on_button_hover(hovered: bool) -> void:
	if _leaving or not _ready_for_input:
		return
	_hovered = hovered
	if hovered:
		_play_sfx("hover", -22.0)
		_spawn_particles(
			start_button,
			start_button.size * 0.5,
			6,
			Color(1.0, 0.9, 0.5, 1.0),
			0.25,
			Vector2(0, 160),
			Vector2(0, -1),
			0.4,
			24.0,
			0.45
		)
	_refresh_button()


func _on_button_focus(focused: bool) -> void:
	if _leaving or not _ready_for_input:
		return
	_focused = focused
	_refresh_button()


func _on_button_down() -> void:
	if _leaving or not _ready_for_input:
		return
	_down = true
	_animate_button(
		BUTTON_PRESS_SCALE,
		Color.WHITE,
		0.07,
		Tween.TRANS_SINE,
		Tween.EASE_OUT
	)


func _on_button_up() -> void:
	if _leaving or not _ready_for_input:
		return
	_down = false
	_refresh_button()


func _refresh_button() -> void:
	if _leaving or not _ready_for_input or _down:
		return
	var active := _hovered or _focused
	var target_scale := BUTTON_HOVER_SCALE if active else Vector2.ONE
	var target_tint := BUTTON_HOVER_TINT if active else Color.WHITE
	_animate_button(
		target_scale,
		target_tint,
		0.12,
		Tween.TRANS_BACK if active else Tween.TRANS_SINE,
		Tween.EASE_OUT
	)


func _animate_button(
	target_scale: Vector2,
	target_tint: Color,
	duration: float,
	transition: int,
	ease_type: int
) -> void:
	if _button_tween and _button_tween.is_valid():
		_button_tween.kill()

	start_button.pivot_offset = start_button.size * 0.5
	_button_tween = create_tween().set_parallel(true)
	_button_tween.tween_property(start_button, "scale", target_scale, duration) \
		.set_trans(transition).set_ease(ease_type)
	_button_tween.tween_property(start_button, "self_modulate", target_tint, duration) \
		.set_trans(transition).set_ease(ease_type)


func _on_start_button_pressed() -> void:
	if _leaving or not _ready_for_input:
		return
	_leaving = true
	_ready_for_input = false
	start_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	start_button.release_focus()

	_play_sfx("start", -8.0)
	_spawn_particles(
		start_button,
		start_button.size * 0.5,
		14,
		Color(1.0, 0.88, 0.4, 1.0),
		0.6,
		Vector2(0, 220),
		Vector2(0, -1),
		0.65,
		80.0,
		0.7
	)
	_flash_glow()
	_animate_button(
		BUTTON_PRESS_SCALE,
		Color.WHITE,
		0.07,
		Tween.TRANS_SINE,
		Tween.EASE_OUT
	)
	await get_tree().create_timer(0.07).timeout
	if not is_inside_tree():
		return
	_animate_button(
		Vector2(1.05, 1.05),
		Color.WHITE,
		0.11,
		Tween.TRANS_BACK,
		Tween.EASE_OUT
	)
	await get_tree().create_timer(0.08).timeout
	if not is_inside_tree():
		return
	_change_scene(ARENA_SCENE)


func _flash_glow() -> void:
	if not is_instance_valid(_glow):
		return
	if _glow_pulse and _glow_pulse.is_valid():
		_glow_pulse.kill()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(_glow, "modulate", Color(0.75, 0.55, 0.18, 1.0), 0.08) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(_glow, "scale", Vector2(1.1, 1.1), 0.08) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving or not _ready_for_input:
		return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		_on_start_button_pressed()


func _spawn_particles(
	parent: Control,
	local_position: Vector2,
	amount: int,
	color: Color,
	velocity_scale: float,
	gravity: Vector2,
	direction: Vector2,
	lifetime: float,
	radius: float,
	star_scale: float
) -> void:
	var particles := CPUParticles2D.new()
	particles.texture = _star_texture
	particles.position = local_position
	particles.z_index = 20
	particles.amount = amount
	particles.lifetime = lifetime
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = radius
	particles.direction = direction
	particles.spread = 180.0
	particles.gravity = gravity
	particles.initial_velocity_min = 80.0 * velocity_scale
	particles.initial_velocity_max = 240.0 * velocity_scale
	particles.angular_velocity_min = -180.0
	particles.angular_velocity_max = 180.0
	particles.scale_amount_min = 0.045 * star_scale
	particles.scale_amount_max = 0.10 * star_scale
	particles.color = color

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	particles.material = mat

	particles.finished.connect(particles.queue_free)
	parent.add_child(particles)
	particles.emitting = true


func _setup_star_texture() -> void:
	_star_texture = AtlasTexture.new()
	_star_texture.atlas = STAR_TEXTURE
	_star_texture.region = Rect2(98, 53, 160, 160)


# --- SFX sederhana (runtime, tanpa asset audio) ---------------------------

func _setup_sfx() -> void:
	_sfx["hover"] = _make_tone(1180.0, 0.035, 0.12, 50.0)
	_sfx["start"] = _make_start_chime()


func _make_tone(freq: float, duration: float, volume: float, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var s := sin(TAU * freq * t) * exp(-t * decay) * volume
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _make_start_chime() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.55
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var notes := [523.25, 783.99]
	var gap := 0.09
	for i in count:
		var t := float(i) / float(rate)
		var s := 0.0
		for n in notes.size():
			var start := float(n) * gap
			if t >= start:
				var local_t := t - start
				s += sin(TAU * float(notes[n]) * local_t) * exp(-local_t * 6.0) * 0.2
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _make_wav(data: PackedByteArray, rate: int) -> AudioStreamWAV:
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = data
	return stream


func _play_sfx(key: String, volume_db: float = -10.0) -> void:
	if not _sfx.has(key):
		return
	var player: AudioStreamPlayer = null
	for p in _sfx_players:
		if not p.playing:
			player = p
			break
	if player == null:
		player = AudioStreamPlayer.new()
		add_child(player)
		_sfx_players.append(player)
	player.stream = _sfx[key]
	player.volume_db = volume_db
	player.pitch_scale = randf_range(0.98, 1.02)
	player.play()


func _change_scene(path: String) -> void:
	# Pakai get_node supaya tidak bergantung pada identifier autoload saat parse.
	var transition := get_node_or_null("/root/SceneTransition")
	if transition:
		transition.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)
