extends Control
## Stage terakhir setelah arena selesai.
## Menampilkan layar menang (ui win) atau kalah (kartu GAME OVER),
## lengkap dengan jumlah pesanan dan tombol Main Lagi / Menu.
## Semua elemen dianimasikan supaya hasil terasa lebih hidup.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const ARENA_SCENE := "res://scenes/main_arena.tscn"
const STAR_TEXTURE := preload("res://assets/ui/bintang.png")

const BUTTON_HOVER_SCALE := Vector2(1.06, 1.06)
const BUTTON_PRESS_SCALE := Vector2(0.9, 0.9)
const BUTTON_HOVER_TINT := Color(1.12, 1.08, 0.98, 1.0)

@onready var chef: TextureRect = $Chef
@onready var dim: ColorRect = $Dim
@onready var card_area: Control = $Main/HBox/Content/CardArea
@onready var win_card: TextureRect = $Main/HBox/Content/CardArea/WinCard
@onready var lose_card: Control = $Main/HBox/Content/CardArea/LoseCard
@onready var lose_texture: TextureRect = $Main/HBox/Content/CardArea/LoseCard/LoseTexture
@onready var lose_score: Label = $Main/HBox/Content/CardArea/LoseCard/Info/Score
@onready var result_label: Label = $Main/HBox/Content/ResultLabel
@onready var play_again_button: TextureButton = $Main/HBox/Content/Buttons/PlayAgain
@onready var menu_button: TextureButton = $Main/HBox/Content/Buttons/MenuButton

var _won := false
var _served := 0
var _total := 10
var _leaving := false
var _chef_home := Vector2.ZERO
var _star_texture: AtlasTexture
var _sfx := {}
var _sfx_players: Array[AudioStreamPlayer] = []
var _button_state := {}


func _ready() -> void:
	_render_result()
	_setup_star_texture()
	_setup_sfx()
	_setup_buttons()
	_prepare_entrance()
	# Tunggu layout selesai dulu supaya pivot tombol/kartu sudah benar.
	await get_tree().process_frame
	await get_tree().process_frame
	if not is_inside_tree():
		return
	_play_entrance()


func _render_result() -> void:
	_won = GameState.result == GameState.Result.WIN
	_served = GameState.served
	_total = GameState.total

	win_card.visible = _won
	lose_card.visible = not _won

	if _won:
		result_label.text = "Semua %d pelanggan terlayani!" % _total
		result_label.add_theme_color_override("font_color", Color(1.0, 0.88, 0.4, 1.0))
	else:
		result_label.text = "Waktu habis - %d/%d pesanan selesai." % [_served, _total]
		lose_score.text = "0 / %d" % _total
		result_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.7, 1.0))


## Sembunyikan elemen dulu supaya tidak ada frame "kaget" sebelum animasi masuk.
func _prepare_entrance() -> void:
	_chef_home = chef.position
	chef.modulate = Color(1, 1, 1, 0)

	card_area.modulate = Color(1, 1, 1, 0)
	result_label.modulate = Color(1, 1, 1, 0)

	var buttons: Array[BaseButton] = [play_again_button, menu_button]
	for button in buttons:
		button.modulate = Color(1, 1, 1, 0)
		button.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.focus_mode = Control.FOCUS_NONE


func _play_entrance() -> void:
	_setup_card_glow()
	_play_sfx("win" if _won else "lose", -7.0)

	# Chef masuk dari bawah, lalu idle naik-turun pelan.
	chef.pivot_offset = chef.size * 0.5
	chef.position = _chef_home + Vector2(0, 90)
	chef.scale = Vector2.ONE
	var chef_tween := create_tween().set_parallel(true)
	chef_tween.tween_property(chef, "position", _chef_home, 0.55) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	chef_tween.tween_property(chef, "modulate:a", 1.0, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	chef_tween.chain().tween_callback(_start_chef_bob)

	# Kartu hasil pop-in dengan sedikit overshoot.
	card_area.pivot_offset = card_area.size * 0.5
	card_area.scale = Vector2(0.82, 0.82)
	var card_tween := create_tween().set_parallel(true)
	card_tween.tween_property(card_area, "scale", Vector2.ONE, 0.5) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	card_tween.tween_property(card_area, "modulate:a", 1.0, 0.3) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	card_tween.chain().tween_callback(_celebrate_card)

	# Teks hasil menyusul setelah kartu mulai terlihat.
	result_label.pivot_offset = result_label.size * 0.5
	result_label.scale = Vector2(0.9, 0.9)
	var label_tween := create_tween()
	label_tween.tween_interval(0.18)
	label_tween.tween_property(result_label, "modulate:a", 1.0, 0.25) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	label_tween.parallel().tween_property(result_label, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Tombol muncul bergantian.
	_animate_button_in(play_again_button, 0.3)
	_animate_button_in(menu_button, 0.42)


func _animate_button_in(button: BaseButton, delay: float) -> void:
	button.pivot_offset = button.size * 0.5
	button.scale = Vector2(0.6, 0.6)
	var tween := create_tween()
	tween.tween_interval(delay)
	tween.tween_property(button, "modulate:a", 1.0, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.parallel().tween_property(button, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_enable_button.bind(button))


func _enable_button(button: BaseButton) -> void:
	button.mouse_filter = Control.MOUSE_FILTER_STOP
	button.focus_mode = Control.FOCUS_ALL


## Glow lembut di belakang kartu hasil (emas untuk menang, merah untuk kalah).
func _setup_card_glow() -> void:
	var texture: Texture2D = win_card.texture if _won else lose_texture.texture
	var low := Color(0.22, 0.15, 0.03, 1.0) if _won else Color(0.25, 0.04, 0.02, 1.0)
	var high := Color(0.45, 0.32, 0.08, 1.0) if _won else Color(0.45, 0.08, 0.03, 1.0)

	var glow := TextureRect.new()
	glow.name = "CardGlow"
	glow.texture = texture
	glow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	glow.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	glow.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = mat

	card_area.add_child(glow)
	card_area.move_child(glow, 0)
	glow.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	glow.pivot_offset = glow.size * 0.5
	glow.scale = Vector2(1.03, 1.03)
	glow.modulate = Color(low.r, low.g, low.b, 0.0)

	var intro := create_tween().set_parallel(true)
	intro.tween_property(glow, "modulate", low, 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro.tween_property(glow, "scale", Vector2(1.05, 1.05), 0.45) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	intro.chain().tween_callback(_start_glow_pulse.bind(glow, low, high))


func _start_glow_pulse(glow: TextureRect, low: Color, high: Color) -> void:
	if not is_instance_valid(glow):
		return
	var pulse := create_tween().set_loops()
	pulse.tween_property(glow, "modulate", high, 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(glow, "scale", Vector2(1.08, 1.08), 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(glow, "modulate", low, 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.parallel().tween_property(glow, "scale", Vector2(1.04, 1.04), 1.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _start_chef_bob() -> void:
	if not is_inside_tree():
		return
	chef.position = _chef_home
	var tween := create_tween().set_loops()
	tween.tween_property(chef, "position:y", _chef_home.y - 5.0, 1.8) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(chef, "position:y", _chef_home.y + 2.0, 2.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(chef, "position:y", _chef_home.y, 1.6) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)


func _celebrate_card() -> void:
	if not is_inside_tree():
		return
	_celebrate_chef()

	if _won:
		_spawn_particles(
			card_area,
			card_area.size * 0.5,
			26,
			Color(1.0, 0.86, 0.32, 1.0),
			1.0,
			Vector2(0, 300),
			Vector2(0, -1),
			0.9,
			120.0,
			1.0
		)
		await get_tree().create_timer(0.2).timeout
		if is_inside_tree():
			_spawn_particles(
				card_area,
				card_area.size * 0.5,
				12,
				Color(1.0, 0.95, 0.62, 1.0),
				0.65,
				Vector2(0, 260),
				Vector2(0, -1),
				0.7,
				90.0,
				0.8
			)
	else:
		_spawn_particles(
			card_area,
			card_area.size * 0.5,
			14,
			Color(1.0, 0.42, 0.22, 1.0),
			0.7,
			Vector2(0, 360),
			Vector2(0, -1),
			0.8,
			90.0,
			0.75
		)
		_animate_lose_score()
		_flash_dim_red()


func _celebrate_chef() -> void:
	chef.pivot_offset = chef.size * 0.5
	if _won:
		var tween := create_tween()
		tween.tween_property(chef, "scale", Vector2(1.035, 1.035), 0.12) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tween.tween_property(chef, "scale", Vector2.ONE, 0.28) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		var tween := create_tween()
		for i in 2:
			tween.tween_property(chef, "rotation", -0.025, 0.12) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
			tween.tween_property(chef, "rotation", 0.025, 0.12) \
				.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		tween.tween_property(chef, "rotation", 0.0, 0.15) \
			.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _animate_lose_score() -> void:
	if _served <= 0:
		lose_score.text = "0 / %d" % _total
		return
	var tween := create_tween()
	tween.tween_method(
		func(value: float) -> void:
			lose_score.text = "%d / %d" % [roundi(value), _total],
		0.0,
		float(_served),
		0.8
	).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_callback(_pulse_score)


func _pulse_score() -> void:
	lose_score.pivot_offset = lose_score.size * 0.5
	var tween := create_tween()
	tween.tween_property(lose_score, "scale", Vector2(1.12, 1.12), 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(lose_score, "scale", Vector2.ONE, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _flash_dim_red() -> void:
	var base := dim.color
	var tween := create_tween()
	tween.tween_property(dim, "color", Color(0.3, 0.03, 0.02, 0.62), 0.12) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(dim, "color", base, 0.35) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Partikel bintang kecil. Dipakai untuk kartu menang dan sparkle tombol.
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
	particles.finished.connect(particles.queue_free)
	parent.add_child(particles)
	particles.emitting = true


func _setup_star_texture() -> void:
	_star_texture = AtlasTexture.new()
	_star_texture.atlas = STAR_TEXTURE
	_star_texture.region = Rect2(98, 53, 160, 160)


func _setup_buttons() -> void:
	var buttons: Array[BaseButton] = [play_again_button, menu_button]
	for button in buttons:
		button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		_button_state[button] = {"hover": false, "focus": false, "down": false}
		button.mouse_entered.connect(_on_button_hover.bind(button, true))
		button.mouse_exited.connect(_on_button_hover.bind(button, false))
		button.focus_entered.connect(_on_button_focus.bind(button, true))
		button.focus_exited.connect(_on_button_focus.bind(button, false))
		button.button_down.connect(_on_button_down.bind(button))
		button.button_up.connect(_on_button_up.bind(button))


func _on_button_hover(button: BaseButton, hovered: bool) -> void:
	if _leaving:
		return
	_button_state[button]["hover"] = hovered
	if hovered:
		_play_sfx("hover", -22.0)
	_refresh_button(button)


func _on_button_focus(button: BaseButton, focused: bool) -> void:
	if _leaving:
		return
	_button_state[button]["focus"] = focused
	_refresh_button(button)


func _on_button_down(button: BaseButton) -> void:
	if _leaving:
		return
	_button_state[button]["down"] = true
	_animate_button_visual(
		button,
		BUTTON_PRESS_SCALE,
		Color.WHITE,
		0.07,
		Tween.TRANS_SINE,
		Tween.EASE_OUT
	)


func _on_button_up(button: BaseButton) -> void:
	if _leaving:
		return
	_button_state[button]["down"] = false
	_refresh_button(button)


func _refresh_button(button: BaseButton) -> void:
	var state: Dictionary = _button_state.get(button, {})
	if state.is_empty() or state["down"]:
		return
	var active: bool = state["hover"] or state["focus"]
	var target_scale := BUTTON_HOVER_SCALE if active else Vector2.ONE
	var target_tint := BUTTON_HOVER_TINT if active else Color.WHITE
	_animate_button_visual(
		button,
		target_scale,
		target_tint,
		0.12,
		Tween.TRANS_BACK if active else Tween.TRANS_SINE,
		Tween.EASE_OUT
	)


func _animate_button_visual(
	button: BaseButton,
	target_scale: Vector2,
	target_tint: Color,
	duration: float,
	transition: int,
	ease_type: int
) -> void:
	var old: Tween = null
	if button.has_meta("fx_tween"):
		old = button.get_meta("fx_tween") as Tween
	if old and old.is_valid():
		old.kill()

	button.pivot_offset = button.size * 0.5
	var tween := create_tween().set_parallel(true)
	tween.tween_property(button, "scale", target_scale, duration) \
		.set_trans(transition).set_ease(ease_type)
	tween.tween_property(button, "self_modulate", target_tint, duration) \
		.set_trans(transition).set_ease(ease_type)
	button.set_meta("fx_tween", tween)


func _on_play_again_pressed() -> void:
	_leave_to(ARENA_SCENE, play_again_button)


func _on_menu_pressed() -> void:
	_leave_to(MAIN_MENU_SCENE, menu_button)


func _leave_to(path: String, button: BaseButton) -> void:
	if _leaving:
		return
	_leaving = true

	play_again_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_button.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_play_sfx("click", -9.0)
	_spawn_particles(
		button,
		button.size * 0.5,
		8,
		Color(1.0, 0.88, 0.4, 1.0),
		0.35,
		Vector2(0, 220),
		Vector2(0, -1),
		0.45,
		12.0,
		0.55
	)
	_animate_button_visual(
		button,
		Vector2(0.9, 0.9),
		Color.WHITE,
		0.08,
		Tween.TRANS_SINE,
		Tween.EASE_OUT
	)

	# Beri sedikit waktu supaya efek tekan tombol kelihatan sebelum fade.
	await get_tree().create_timer(0.1).timeout
	if not is_inside_tree():
		return
	GameState.reset()
	_change_scene(path)


func _change_scene(path: String) -> void:
	# Pakai get_node supaya tidak bergantung pada identifier autoload saat parse.
	var transition := get_node_or_null("/root/SceneTransition")
	if transition:
		transition.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)


func _unhandled_input(event: InputEvent) -> void:
	if _leaving:
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_menu_pressed()


# --- SFX sederhana (dibuat runtime, tanpa asset audio) --------------------

func _setup_sfx() -> void:
	_sfx["hover"] = _make_tone(1180.0, 0.035, 0.12, 50.0)
	_sfx["click"] = _make_tone(680.0, 0.08, 0.4, 28.0)
	_sfx["win"] = _make_win_chime()
	_sfx["lose"] = _make_lose_tone()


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


func _make_win_chime() -> AudioStreamWAV:
	var rate := 22050
	var duration := 1.0
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var notes := [523.25, 659.25, 783.99, 1046.5]
	var gap := 0.16
	for i in count:
		var t := float(i) / float(rate)
		var s := 0.0
		for n in notes.size():
			var start := float(n) * gap
			if t >= start:
				var local_t := t - start
				s += sin(TAU * float(notes[n]) * local_t) * exp(-local_t * 7.0) * 0.18
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _make_lose_tone() -> AudioStreamWAV:
	var rate := 22050
	var duration := 1.0
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var notes := [392.0, 329.63, 261.63]
	var gap := 0.2
	for i in count:
		var t := float(i) / float(rate)
		var s := 0.0
		for n in notes.size():
			var start := float(n) * gap
			if t >= start:
				var local_t := t - start
				s += sin(TAU * float(notes[n]) * local_t) * exp(-local_t * 4.0) * 0.16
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
