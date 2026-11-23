extends Node2D
## Arena utama.
## - Dua pembeli berjalan masuk, bar pesanan muncul di detik ke-4.
## - Mekanik klik: burger = A, kentang = B, spagethi = C.
##   Klik sprite makanan mana pun (semua salinannya) -> duplikatnya
##   otomatis muncul di atas nampan.
## - Nampan bisa di-drag & drop ke pembeli. Setelah diserahkan, nampan + isinya
##   hilang lalu nampan kembali kosong; kalau pesanannya cocok, pembeli dan
##   wireframe-nya ikut hilang.
## - Timer 40 detik tampil di HUD atas-tengah dan langsung berjalan.
## - UI bintang (kiri-atas) = performa: tiap pesanan benar +10%, penuh (3 bintang)
##   kalau 10 pembeli selesai.
## - Total pelanggan per game: 10. Game berakhir jika 10 pesanan selesai
##   atau timer habis, lalu pindah ke stage akhir (win/lose).

const START_POS := Vector2(-136, 346)

## Posisi akhir (di depan meja) tiap slot pembeli.
const BUYER_HOMES := {
	"BuyerPink": Vector2(535, 337),
	"BuyerBlue": Vector2(1130, 333),
}

## Durasi pembeli baru berjalan masuk dari kiri setelah pembeli sebelumnya dilayani.
const RESPAWN_WALK_TIME := 2.0

## Durasi satu sesi permainan (detik).
const GAME_TIME := 50

## Total pesanan/pelanggan yang harus diselesaikan dalam satu game.
const TOTAL_CUSTOMERS := 10

## Jumlah pembeli yang harus dilayani supaya bintang penuh (100%).
const CUSTOMERS_FOR_FULL := TOTAL_CUSTOMERS

## Scene stage akhir yang dibuka setelah game berakhir.
const FINAL_STAGE_SCENE := "res://scenes/final_stage.tscn"

## Jeda singkat sebelum pindah ke stage akhir (biar animasi akhir terlihat).
const END_SCREEN_DELAY := 1.5

## Warna bintang yang sudah didapat.
const STAR_GOLD := Color(1.0, 0.85, 0.35)

## Waktu tunggu sebelum bar pesanan muncul (detik).
const ORDER_BAR_DELAY := 4.0

## Skala duplikat dibanding aslinya.
const COPY_SCALE := 0.7

## Jarak antar-slot di atas nampan: x = geser kiri/kanan, y = geser baris atas/bawah.
const SLOT_SPACING := Vector2(120, 90)

## Urutan slot: kiri-tengah, kanan-tengah, lalu kiri-kanan di baris atas,
## lalu kiri-kanan di baris bawah. Selalu simetris terhadap titik tengah nampan.
const SLOT_OFFSETS: Array[Vector2] = [
	Vector2(-1, 0), Vector2(1, 0),
	Vector2(-1, -1), Vector2(1, -1),
	Vector2(-1, 1), Vector2(1, 1),
]

## Sisa ruang minimal dari tepi nampan.
const TRAY_MARGIN := 10.0

## Jeda sebelum nampan balik kosong ke tempat semula setelah diserahkan.
const TRAY_RESET_DELAY := 0.35

## Efek kalau pesanan salah: bubble goyang kiri-kanan + kedip merah.
const WRONG_SHAKE_OFFSET := 14.0
const WRONG_SHAKE_TIME := 0.06
const WRONG_SHAKE_REPEAT := 3
const WRONG_FLASH_TIME := 0.18

## Pasangan karakter -> ekspresi senyumnya (harus sama jenis kelaminnya).
const HAPPY_TEXTURES := {
	"res://assets/characters/cewe pink.png": "res://assets/characters/cewe senyum.png",
	"res://assets/characters/cowo biru.png": "res://assets/characters/cowo senyum.png",
}
const HAPPY_POP_TIME := 0.45
const HAPPY_POP_START_SCALE := 0.55
## Lama karakter senyum tampil sebelum hilang (detik).
const HAPPY_VISIBLE_TIME := 1.0

## --- Feedback ---
const PLAY_SFX := true
const TRAY_HOVER_TINT := Color(1.08, 1.05, 1.0)
const TIMER_WARNING_COLOR := Color(0.92, 0.2, 0.12, 1.0)
const TIMER_WARNING_TIME := 10
const STAR_POP_SCALE := 1.35
const FLOATING_TEXT_TIME := 0.85

const FOOD_PREFIXES := ["Burger", "Kentang", "Spagethi"]

## --- Pesanan acak untuk pembeli ---
## Tiap pembeli minta 2 makanan (jenis berbeda), ditempel di atas wireframe-nya.
const ORDER_ITEM_COUNT := 2
## Skala makanan di dalam OrderBar (satuan lokal wireframe 408x612).
const ORDER_ITEM_SCALE := 0.29
## Titik tengah area putih wireframe (koordinat lokal OrderBar).
const ORDER_ITEM_CENTER := Vector2(6.0, -8.0)
## Jarak antar-pusat makanan (atas-bawah).
const ORDER_ITEM_SPACING_Y := 180.0

@onready var buyer_blue: Sprite2D = $BuyerBlue
@onready var buyer_pink: Sprite2D = $BuyerPink
@onready var nampan: Sprite2D = $Nampan

@onready var order_bar_blue: Sprite2D = $BuyerBlue/OrderBar
@onready var order_bar_pink: Sprite2D = $BuyerPink/OrderBar

@onready var countdown_label: Label = $HUD/TimerUI/Countdown

@onready var star_fill: ProgressBar = $HUD/StarUI/Fill
@onready var star_marks: Array[TextureRect] = [
	$HUD/StarUI/Star1, $HUD/StarUI/Star2, $HUD/StarUI/Star3,
]

## Jumlah pesanan benar (tiap 1 = +10% bar bintang).
var _served_correct := 0

## Sisa waktu permainan (detik).
var _time_left := float(GAME_TIME)
var _last_shown_second := GAME_TIME

## Status akhir permainan (selesai 10 pesanan atau waktu habis).
var _game_ended := false

var _food_sprites: Array[Sprite2D] = []
var _menu_textures: Array[Texture2D] = []
var _placed_count := 0

## Isi nampan saat ini (hasil klik makanan).
var _tray_items: Array[Sprite2D] = []
var _tray_home := Vector2.ZERO
var _dragging := false
var _drag_offset := Vector2.ZERO

## Pesanan tiap pembeli: bar -> Array[String] (path tekstur makanan).
var _orders := {}

## Tekstur karakter pembeli yang bisa datang (cewe / cowo), diacak tiap datang.
var _customer_textures: Array[Texture2D] = []
## Skala asli tiap pembeli, dipakai lagi waktu karakter baru datang.
var _buyer_base_scales := {}
## Posisi asli tiap bar pesanan (biar balik ke tempatnya setelah goyang).
var _bar_homes := {}

## Skala asli nampan, dipakai untuk animasi handoff/pop-in.
var _tray_base_scale := Vector2.ONE

## Skala asli makanan di meja, supaya animasi pop tidak menggeser scale asli.
var _food_base_scales := {}

## Status bintang yang sudah didapat (supaya pop hanya sekali per bintang).
var _star_earned: Array[bool] = [false, false, false]

## Hover & drop-target feedback.
var _hovered_food: Sprite2D = null
var _hover_glow: Sprite2D = null
var _hovered_tray := false
var _highlighted_buyer: Sprite2D = null

## Sedang menyerahkan pesanan / mengembalikan nampan: input dikunci sebentar.
var _serving := false

## SFX sederhana yang dibuat saat runtime.
var _sfx := {}
var _sfx_players: Array[AudioStreamPlayer] = []


func _ready() -> void:
	# Simpan tekstur & skala asli pembeli sebelum ada yang diganti.
	_customer_textures = [buyer_pink.texture, buyer_blue.texture]
	_buyer_base_scales = {
		buyer_pink: buyer_pink.scale,
		buyer_blue: buyer_blue.scale,
	}
	_bar_homes = {
		order_bar_pink: order_bar_pink.position,
		order_bar_blue: order_bar_blue.position,
	}

	buyer_blue.position = START_POS
	buyer_pink.position = START_POS

	# Bar pesanan belum kelihatan di detik 0-3.
	order_bar_blue.hide()
	order_bar_pink.hide()

	# Tween 1: BuyerBlue langsung berjalan.
	var blue_tween := create_tween()
	blue_tween.tween_property(buyer_blue, "position", BUYER_HOMES["BuyerBlue"], 4.0)

	# Tween 2: BuyerPink diam 2 detik, lalu berjalan 2 detik.
	var pink_tween := create_tween()
	pink_tween.tween_interval(2.0)
	pink_tween.tween_property(buyer_pink, "position", BUYER_HOMES["BuyerPink"], 2.0)

	# Tween 3: baru di detik ke-4 kedua bar pesanan muncul.
	var bar_tween := create_tween()
	bar_tween.tween_interval(ORDER_BAR_DELAY)
	bar_tween.tween_callback(_show_order_bars)

	_collect_food_sprites()
	_collect_menu_textures()

	# Overlay emas yang digeser ke makanan yang sedang di-hover.
	_hover_glow = Sprite2D.new()
	_hover_glow.name = "HoverGlow"
	var glow_material := CanvasItemMaterial.new()
	glow_material.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_hover_glow.material = glow_material
	_hover_glow.modulate = Color(0.55, 0.4, 0.12, 1.0)
	_hover_glow.z_index = 50
	_hover_glow.hide()
	add_child(_hover_glow)

	# Tiap pembeli dapat pesanan acak 2 makanan, langsung menempel di wireframe-nya.
	_spawn_random_order(order_bar_pink)
	_spawn_random_order(order_bar_blue)

	# Posisi awal nampan (tempat dia balik setelah diserahkan).
	_tray_home = nampan.global_position
	_tray_base_scale = nampan.scale

	# Timer langsung jalan begitu arena dibuka (setelah klik Start).
	countdown_label.text = str(GAME_TIME)

	# SFX sederhana dibuat saat runtime.
	_setup_sfx()

	# Bar bintang mulai dari 0% (tanpa animasi).
	_update_stars(false)


## Perbarui bar bintang: tiap pembeli yang dilayani benar = +10%.
func _update_stars(animate := true) -> void:
	var percent := float(_served_correct) / float(CUSTOMERS_FOR_FULL) * 100.0

	if animate:
		var fill_tween := create_tween()
		fill_tween.tween_property(star_fill, "value", percent, 0.35) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	else:
		star_fill.value = percent

	for i in star_marks.size():
		var threshold := float(i + 1) / float(star_marks.size()) * 100.0
		var earned := percent >= threshold
		star_marks[i].modulate = STAR_GOLD if earned else Color.WHITE
		if earned and not _star_earned[i]:
			_pulse_star(star_marks[i])
		_star_earned[i] = earned


## Bintang yang baru didapat membesar sebentar.
func _pulse_star(star: TextureRect) -> void:
	star.pivot_offset = star.size * 0.5
	star.scale = Vector2.ONE
	var tween := create_tween()
	tween.tween_property(star, "scale", Vector2(STAR_POP_SCALE, STAR_POP_SCALE), 0.12) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(star, "scale", Vector2.ONE, 0.18) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Hitung mundur waktu permainan, lalu tampilkan detiknya di UI timer.
func _process(delta: float) -> void:
	if _game_ended:
		return
	if _time_left <= 0.0:
		return

	_time_left = maxf(_time_left - delta, 0.0)

	var seconds := ceili(_time_left)
	if seconds != _last_shown_second:
		_last_shown_second = seconds
		countdown_label.text = str(seconds)
		if seconds <= TIMER_WARNING_TIME and seconds > 0:
			_pulse_timer_warning()

	if _time_left <= 0.0:
		_end_game("time_up")


## Detik-detik terakhir: timer jadi merah dan berdenyut.
func _pulse_timer_warning() -> void:
	countdown_label.add_theme_color_override("font_color", TIMER_WARNING_COLOR)
	countdown_label.pivot_offset = countdown_label.size * 0.5
	var tween := create_tween()
	tween.tween_property(countdown_label, "scale", Vector2(1.18, 1.18), 0.1) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(countdown_label, "scale", Vector2.ONE, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


func _show_order_bars() -> void:
	_show_bar_with_pop(order_bar_blue)
	_show_bar_with_pop(order_bar_pink)


## Bar pesanan muncul dengan pop + item pesanan menyusul satu per satu.
func _show_bar_with_pop(bar: Sprite2D) -> void:
	var base_scale := bar.scale
	bar.scale = base_scale * 0.6
	bar.modulate = Color(1, 1, 1, 0)
	bar.show()

	var tween := create_tween().set_parallel(true)
	tween.tween_property(bar, "scale", base_scale, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(bar, "modulate", Color.WHITE, 0.18) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	var index := 0
	for child in bar.get_children():
		var item := child as Sprite2D
		if item == null:
			continue
		var target := Vector2(ORDER_ITEM_SCALE, ORDER_ITEM_SCALE)
		item.scale = Vector2.ZERO
		var item_tween := create_tween()
		item_tween.tween_interval(0.12 * index)
		item_tween.tween_property(item, "scale", target, 0.25) \
			.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		index += 1


func _end_game(reason: String) -> void:
	if _game_ended:
		return
	_game_ended = true
	_dragging = false
	_clear_buyer_highlight()
	_clear_hover()
	countdown_label.text = str(ceili(_time_left))
	var flash := Color(1.0, 0.82, 0.3, 0.35) if reason == "completed" else Color(1.0, 0.22, 0.15, 0.35)
	_flash_screen(flash)
	_play_sfx("success" if reason == "completed" else "wrong", -6.0)
	_show_game_over(reason)
	_go_to_final_stage()


## Simpan hasil permainan lalu pindah ke stage akhir (win/lose).
func _go_to_final_stage() -> void:
	await get_tree().create_timer(END_SCREEN_DELAY).timeout
	if not is_inside_tree():
		return

	# Menang hanya kalau semua pesanan (10) selesai.
	var won := _served_correct >= TOTAL_CUSTOMERS
	GameState.set_result(
		GameState.Result.WIN if won else GameState.Result.LOSE,
		_served_correct,
		TOTAL_CUSTOMERS
	)
	_change_scene(FINAL_STAGE_SCENE)


func _change_scene(path: String) -> void:
	# Pakai get_node supaya tidak bergantung pada identifier autoload saat parse.
	var transition := get_node_or_null("/root/SceneTransition")
	if transition:
		transition.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)


## Ledakan bintang kecil di posisi tertentu.
func _spawn_star_burst(world_position: Vector2, amount: int, color: Color, size_scale: float = 1.0) -> void:
	var particles := CPUParticles2D.new()
	particles.texture = star_marks[0].texture
	particles.position = world_position
	particles.z_index = 450
	particles.amount = amount
	particles.lifetime = 0.6
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	particles.emission_sphere_radius = 24.0 * size_scale
	particles.direction = Vector2(0, -1)
	particles.spread = 180.0
	particles.gravity = Vector2(0, 520)
	particles.initial_velocity_min = 120.0 * size_scale
	particles.initial_velocity_max = 260.0 * size_scale
	particles.angular_velocity_min = -180.0
	particles.angular_velocity_max = 180.0
	particles.scale_amount_min = 0.05 * size_scale
	particles.scale_amount_max = 0.11 * size_scale
	particles.color = color
	particles.finished.connect(particles.queue_free)
	add_child(particles)
	particles.emitting = true


## Teks melayang naik lalu memudar.
func _float_text(world_position: Vector2, text: String, color: Color, font_size: int = 48) -> void:
	var label := Label.new()
	label.text = text
	label.position = world_position - Vector2(150, 40)
	label.size = Vector2(300, 80)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0.15, 0.05, 0.02, 1))
	label.add_theme_constant_override("outline_size", 8)
	label.z_index = 500
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.75, 0.75)
	add_child(label)
	var tween := create_tween().set_parallel(true)
	tween.tween_property(label, "position:y", label.position.y - 90.0, FLOATING_TEXT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(label, "modulate:a", 0.0, FLOATING_TEXT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tween.tween_property(label, "scale", Vector2.ONE, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	if is_instance_valid(label):
		label.queue_free()


## Kilatan warna singkat di layar (lewat HUD).
func _flash_screen(color: Color) -> void:
	var flash := ColorRect.new()
	flash.color = Color(color.r, color.g, color.b, 0.0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	flash.position = Vector2.ZERO
	flash.size = get_viewport().get_visible_rect().size
	flash.z_index = 2000
	$HUD.add_child(flash)
	var tween := create_tween()
	tween.tween_property(flash, "color", color, 0.08)
	tween.tween_property(flash, "color", Color(color.r, color.g, color.b, 0.0), 0.25)
	tween.tween_callback(flash.queue_free)


func _show_game_over(reason: String) -> void:
	var hud := $HUD
	var viewport_size := get_viewport().get_visible_rect().size

	var backdrop := hud.get_node_or_null("GameOverBackdrop") as ColorRect
	if backdrop == null:
		backdrop = ColorRect.new()
		backdrop.name = "GameOverBackdrop"
		backdrop.color = Color(0.05, 0.02, 0.01, 0.0)
		backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
		backdrop.position = Vector2.ZERO
		backdrop.size = viewport_size
		backdrop.z_index = 999
		hud.add_child(backdrop)
		var back_tween := create_tween()
		back_tween.tween_property(backdrop, "color", Color(0.05, 0.02, 0.01, 0.45), 0.25)

	var label := hud.get_node_or_null("GameOverLabel") as Label
	if label == null:
		label = Label.new()
		label.name = "GameOverLabel"
		label.position = Vector2.ZERO
		label.size = viewport_size
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 72)
		label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
		label.add_theme_constant_override("outline_size", 12)
		label.z_index = 1000
		hud.add_child(label)

	label.add_theme_color_override(
		"font_color",
		Color(1.0, 0.85, 0.35) if reason == "completed" else Color(1.0, 0.72, 0.62)
	)

	if reason == "completed":
		label.text = "Selesai!\n%d/%d pesanan" % [_served_correct, TOTAL_CUSTOMERS]
	else:
		label.text = "Waktu Habis!\n%d/%d pesanan" % [_served_correct, TOTAL_CUSTOMERS]
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(0.78, 0.78)
	label.show()
	var tween := create_tween()
	tween.tween_property(label, "scale", Vector2.ONE, 0.32) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


# --- Pesanan acak ---------------------------------------------------------

func _collect_menu_textures() -> void:
	_menu_textures.clear()
	for prefix in FOOD_PREFIXES:
		for food in _food_sprites:
			if food.name.begins_with(prefix):
				_menu_textures.append(food.texture)
				break


## Buat 2 sprite makanan acak (jenis berbeda) di dalam wireframe pembeli.
func _spawn_random_order(bar: Sprite2D) -> void:
	var pool: Array[Texture2D] = _menu_textures.duplicate()
	pool.shuffle()

	var order: Array[String] = []
	for i in ORDER_ITEM_COUNT:
		var item := Sprite2D.new()
		item.name = "OrderItem%d" % (i + 1)
		item.texture = pool[i]
		item.scale = Vector2(ORDER_ITEM_SCALE, ORDER_ITEM_SCALE)
		var offset_y := (float(i) - (ORDER_ITEM_COUNT - 1) * 0.5) * ORDER_ITEM_SPACING_Y
		item.position = ORDER_ITEM_CENTER + Vector2(0.0, offset_y)
		bar.add_child(item)
		order.append(pool[i].resource_path)

	_orders[bar] = order


# --- Mekanik klik & drag nampan -------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if _game_ended or _serving:
		return
	if event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if _dragging:
			_move_tray_to(motion.position + _drag_offset)
			_update_drag_highlight(motion.position)
			get_viewport().set_input_as_handled()
		else:
			_update_hover(motion.position)
		return

	if not (event is InputEventMouseButton):
		return

	var mouse_event := event as InputEventMouseButton
	if mouse_event.button_index != MOUSE_BUTTON_LEFT:
		return

	if mouse_event.pressed:
		# Nampan berisi -> mulai drag & drop.
		if nampan.visible and not _tray_items.is_empty() \
				and _sprite_contains_point(nampan, mouse_event.position):
			_dragging = true
			_drag_offset = nampan.global_position - mouse_event.position
			_clear_hover()
			nampan.modulate = TRAY_HOVER_TINT
			Input.set_default_cursor_shape(Input.CURSOR_DRAG)
			get_viewport().set_input_as_handled()
			return

		# Selain itu: klik makanan -> salin ke atas nampan.
		for i in range(_food_sprites.size() - 1, -1, -1):
			var food := _food_sprites[i]
			if _sprite_contains_point(food, mouse_event.position):
				_duplicate_food(food)
				get_viewport().set_input_as_handled()
				return
	elif _dragging:
		_dragging = false
		_drop_tray(mouse_event.position)
		get_viewport().set_input_as_handled()


## Sorot makanan / nampan yang sedang di-hover, plus cursor yang sesuai.
func _update_hover(point: Vector2) -> void:
	if _game_ended or _serving:
		_clear_hover()
		return

	var food: Sprite2D = null
	for i in range(_food_sprites.size() - 1, -1, -1):
		var candidate := _food_sprites[i]
		if _sprite_contains_point(candidate, point):
			food = candidate
			break

	if food != _hovered_food:
		_hovered_food = food
		if _hovered_food and _hover_glow:
			_hover_glow.texture = _hovered_food.texture
			_hover_glow.offset = _hovered_food.offset
			_hover_glow.centered = _hovered_food.centered
			_hover_glow.global_position = _hovered_food.global_position
			_hover_glow.scale = _hovered_food.scale * 1.12
			_hover_glow.rotation = _hovered_food.rotation
			_hover_glow.show()
		elif _hover_glow:
			_hover_glow.hide()

	var tray_hover := nampan.visible and not _tray_items.is_empty() \
		and _sprite_contains_point(nampan, point)
	if tray_hover != _hovered_tray:
		_hovered_tray = tray_hover
		nampan.modulate = TRAY_HOVER_TINT if _hovered_tray else Color.WHITE

	Input.set_default_cursor_shape(
		Input.CURSOR_POINTING_HAND if (food != null or _hovered_tray) else Input.CURSOR_ARROW
	)


func _clear_hover() -> void:
	if is_instance_valid(_hovered_food):
		_hovered_food.modulate = Color.WHITE
	_hovered_food = null
	_hovered_tray = false
	if _hover_glow:
		_hover_glow.hide()
	if is_instance_valid(nampan):
		nampan.modulate = Color.WHITE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)


## Saat nampan dibawa: sorot pembeli yang valid sebagai drop target.
func _update_drag_highlight(point: Vector2) -> void:
	var buyer := _buyer_at(point)
	if buyer == _highlighted_buyer:
		Input.set_default_cursor_shape(
			Input.CURSOR_CAN_DROP if buyer != null else Input.CURSOR_DRAG
		)
		return

	_clear_buyer_highlight()
	_highlighted_buyer = buyer
	if buyer:
		var bar := buyer.get_node("OrderBar") as Sprite2D
		var tween := create_tween().set_parallel(true)
		tween.tween_property(buyer, "modulate", Color(1.0, 0.92, 0.65), 0.12)
		tween.tween_property(bar, "modulate", Color(1.0, 0.88, 0.45), 0.12)
	Input.set_default_cursor_shape(
		Input.CURSOR_CAN_DROP if buyer != null else Input.CURSOR_DRAG
	)


func _clear_buyer_highlight() -> void:
	if is_instance_valid(_highlighted_buyer):
		_highlighted_buyer.modulate = Color.WHITE
		var bar := _highlighted_buyer.get_node_or_null("OrderBar") as Sprite2D
		if bar:
			bar.modulate = Color.WHITE
	_highlighted_buyer = null


## Pindahkan nampan beserta seluruh isinya.
func _move_tray_to(pos: Vector2) -> void:
	var delta := pos - nampan.global_position
	nampan.global_position = pos
	for item in _tray_items:
		item.global_position += delta


## Lepas nampan: kalau jatuh di atas pembeli / wireframe-nya, serahkan pesanan.
func _drop_tray(point: Vector2) -> void:
	var buyer := _buyer_at(point)
	_clear_buyer_highlight()
	nampan.modulate = Color.WHITE
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

	if buyer == null:
		# Bukan di pembeli -> nampan balik ke tempat semula dengan bounce.
		_return_tray_home()
		return

	_serve(buyer)


## Nampan kembali ke tempat semula dengan animasi memantul.
func _return_tray_home() -> void:
	if _serving:
		return
	_serving = true
	var start := nampan.global_position
	var tween := create_tween()
	tween.tween_method(
		func(t: float) -> void:
			_move_tray_to(start.lerp(_tray_home, t)),
		0.0,
		1.0,
		0.3
	).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	await tween.finished
	if not is_instance_valid(nampan):
		return
	_move_tray_to(_tray_home)
	_serving = false


func _buyer_at(point: Vector2) -> Sprite2D:
	var buyers: Array[Sprite2D] = [buyer_pink, buyer_blue]
	for buyer in buyers:
		if not buyer.visible:
			continue
		var bar := buyer.get_node("OrderBar") as Sprite2D
		# Hanya bisa dilayani kalau pesanannya sudah tampil.
		if not bar.visible:
			continue
		if _sprite_contains_point(bar, point) or _sprite_contains_point(buyer, point):
			return buyer
	return null


## Serahkan nampan ke pembeli: nampan + isinya hilang, lalu cek pesanannya.
func _serve(buyer: Sprite2D) -> void:
	if _serving:
		return
	_serving = true
	_clear_buyer_highlight()
	Input.set_default_cursor_shape(Input.CURSOR_ARROW)

	var bar := buyer.get_node("OrderBar") as Sprite2D

	var served: Array[String] = []
	for item in _tray_items:
		served.append(item.texture.resource_path)

	# Animasi serahkan nampan: mengecil lalu memudar.
	await _animate_handoff()

	# Nampan beserta menunya hilang (diserahkan ke pembeli).
	_clear_tray()
	nampan.hide()
	nampan.modulate = Color.WHITE
	nampan.scale = _tray_base_scale

	# Pesanan sesuai -> pembeli berubah jadi karakter senyum (node yang sama).
	if _is_order_match(served, _order_paths(bar)):
		bar.hide()
		_served_correct += 1
		_update_stars()
		_show_happy_customer(buyer)
		_play_sfx("success", -8.0)
		_spawn_star_burst(buyer.global_position + Vector2(0, -120), 20, Color(1.0, 0.85, 0.3), 1.0)
		_float_text(buyer.global_position + Vector2(0, -220), "Enak!", Color(1.0, 0.88, 0.35), 54)
		if _served_correct >= TOTAL_CUSTOMERS:
			_end_game("completed")
	else:
		# Pesanan salah -> kasih tanda ke pemain.
		_play_wrong_feedback(bar)

	# Nampan kembali kosong ke tempat semula.
	await get_tree().create_timer(TRAY_RESET_DELAY).timeout
	if not is_instance_valid(nampan):
		return
	if not _game_ended:
		await _reset_tray_with_pop()
	_serving = false


## Nampan + isinya mengecil dan memudar saat diserahkan.
func _animate_handoff() -> void:
	var tween := create_tween().set_parallel(true)
	tween.tween_property(nampan, "scale", nampan.scale * 0.55, 0.16) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	tween.tween_property(nampan, "modulate", Color(1, 1, 1, 0), 0.16)
	for item in _tray_items:
		if not is_instance_valid(item):
			continue
		tween.tween_property(item, "scale", item.scale * 0.6, 0.16)
		tween.tween_property(item, "modulate", Color(1, 1, 1, 0), 0.16)
	await tween.finished


## Nampan kosong muncul lagi di tempat semula dengan pop.
func _reset_tray_with_pop() -> void:
	nampan.position = _tray_home
	nampan.scale = _tray_base_scale * 0.55
	nampan.modulate = Color(1, 1, 1, 0)
	nampan.show()
	var tween := create_tween().set_parallel(true)
	tween.tween_property(nampan, "scale", _tray_base_scale, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(nampan, "modulate", Color.WHITE, 0.2) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await tween.finished


## Efek "pesanan salah": wireframe goyang kiri-kanan lalu kedip merah.
func _play_wrong_feedback(bar: Sprite2D) -> void:
	_clear_buyer_highlight()
	var buyer := bar.get_parent() as Sprite2D
	var home := bar.position
	var buyer_home := buyer.position if buyer else Vector2.ZERO

	var tween := create_tween()
	for i in WRONG_SHAKE_REPEAT:
		tween.tween_property(bar, "position", home + Vector2(WRONG_SHAKE_OFFSET, 0.0), WRONG_SHAKE_TIME)
		tween.tween_property(bar, "position", home - Vector2(WRONG_SHAKE_OFFSET, 0.0), WRONG_SHAKE_TIME)
	tween.tween_property(bar, "position", home, WRONG_SHAKE_TIME)

	bar.modulate = Color(1.0, 0.5, 0.5)
	tween.tween_property(bar, "modulate", Color.WHITE, WRONG_FLASH_TIME)

	if buyer:
		var buyer_tween := create_tween()
		for i in WRONG_SHAKE_REPEAT:
			buyer_tween.tween_property(buyer, "position", buyer_home + Vector2(10.0, 0.0), 0.05)
			buyer_tween.tween_property(buyer, "position", buyer_home - Vector2(10.0, 0.0), 0.05)
		buyer_tween.tween_property(buyer, "position", buyer_home, 0.05)
		buyer.modulate = Color(1.0, 0.55, 0.55)
		buyer_tween.tween_property(buyer, "modulate", Color.WHITE, 0.2)

	_play_sfx("wrong", -6.0)
	_float_text(bar.global_position + Vector2(0, 40), "Salah!", Color(1.0, 0.95, 0.8), 50)
	_spawn_star_burst(bar.global_position + Vector2(0, 40), 10, Color(1.0, 0.35, 0.3), 0.7)
	_flash_screen(Color(0.9, 0.08, 0.05, 0.16))


## Pesanan benar: tekstur pembeli aslinya langsung diganti jadi versi senyum
## yang sesuai jenis kelamin karakternya (cewe -> cewe senyum, cowo -> cowo senyum).
## Node-nya tetap sama, jadi layering, posisi, dan ukurannya persis seperti pembeli.
func _show_happy_customer(buyer: Sprite2D) -> void:
	# Ditentukan dari tekstur karakter yang sedang berdiri, bukan dari nama node,
	# supaya tetap benar walau slotnya sudah diisi karakter acak hasil looping.
	var path := ""
	var customer_path := buyer.texture.resource_path
	if HAPPY_TEXTURES.has(customer_path):
		path = str(HAPPY_TEXTURES[customer_path])
	if path.is_empty():
		return

	var texture := load(path) as Texture2D
	if texture == null:
		return

	# Hitung skala dulu supaya ukuran di layar tetap sama dengan pembeli sebelumnya.
	var target_scale: Vector2 = buyer.texture.get_size() * buyer.scale / texture.get_size()

	buyer.texture = texture
	buyer.scale = target_scale * HAPPY_POP_START_SCALE

	# Efek pop: membesar dengan sedikit overshoot.
	var tween := create_tween()
	tween.tween_property(buyer, "scale", target_scale, HAPPY_POP_TIME) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	# Tampil sebentar, lalu hilang.
	await get_tree().create_timer(HAPPY_VISIBLE_TIME).timeout
	if not is_instance_valid(buyer):
		return
	buyer.hide()

	# Selama game masih berjalan dan kuota pelanggan belum habis, karakter baru datang.
	if not _game_ended and _time_left > 0.0 and _served_correct < TOTAL_CUSTOMERS:
		_respawn_customer(buyer)


## Karakter baru (cewe/cowo acak) datang mengisi slot yang barusan kosong:
## jalan masuk dari kiri seperti pembeli awal, lalu pesanan barunya muncul.
func _respawn_customer(buyer: Sprite2D) -> void:
	var bar := buyer.get_node("OrderBar") as Sprite2D

	var texture: Texture2D = _customer_textures.pick_random()
	var base_scale: Vector2 = _buyer_base_scales[buyer]
	var home: Vector2 = BUYER_HOMES[buyer.name]

	buyer.modulate = Color.WHITE
	buyer.texture = texture
	buyer.scale = base_scale
	buyer.position = START_POS
	buyer.show()

	bar.hide()
	_reset_order(bar)

	var tween := create_tween()
	tween.tween_property(buyer, "position", home, RESPAWN_WALK_TIME)
	tween.tween_callback(_pop_customer.bind(buyer))
	tween.tween_callback(_show_bar_with_pop.bind(bar))


## Sedikit bounce saat pembeli sampai di tempatnya.
func _pop_customer(buyer: Sprite2D) -> void:
	var base: Vector2 = _buyer_base_scales.get(buyer, buyer.scale)
	buyer.scale = base * 0.96
	var tween := create_tween()
	tween.tween_property(buyer, "scale", base, 0.2) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Buang item pesanan lama, lalu bikin pesanan acak baru untuk bar itu.
func _reset_order(bar: Sprite2D) -> void:
	for child in bar.get_children():
		bar.remove_child(child)
		child.queue_free()

	bar.modulate = Color.WHITE
	bar.position = _bar_homes[bar]

	_spawn_random_order(bar)


func _clear_tray() -> void:
	for item in _tray_items:
		item.queue_free()
	_tray_items.clear()
	_placed_count = 0


func _order_paths(bar: Sprite2D) -> Array[String]:
	var paths: Array[String] = []
	if not _orders.has(bar):
		return paths

	var stored: Array = _orders[bar]
	for path in stored:
		paths.append(str(path))
	return paths


## Bandingkan isi nampan dengan pesanan (urutan tidak penting).
func _is_order_match(served: Array[String], wanted: Array[String]) -> bool:
	if served.size() != wanted.size():
		return false

	var counts := {}
	for path in wanted:
		var count: int = counts.get(path, 0)
		counts[path] = count + 1

	for path in served:
		if not counts.has(path):
			return false
		var count: int = counts[path]
		if count <= 0:
			return false
		counts[path] = count - 1

	return true


func _collect_food_sprites() -> void:
	_food_sprites.clear()
	_food_base_scales.clear()
	for child in get_children():
		var sprite := child as Sprite2D
		if sprite == null:
			continue
		for prefix in FOOD_PREFIXES:
			if sprite.name.begins_with(prefix):
				_food_sprites.append(sprite)
				_food_base_scales[sprite] = sprite.scale
				break


func _sprite_contains_point(sprite: Sprite2D, point: Vector2) -> bool:
	var rect: Rect2 = sprite.get_global_transform_with_canvas() * sprite.get_rect()
	return rect.has_point(point)


func _duplicate_food(source: Sprite2D) -> void:
	# Jangan buat makanan kalau game sudah berakhir, nampan hilang, atau sedang serve.
	if _game_ended or not nampan.visible or _serving:
		return

	if _tray_items.size() >= SLOT_OFFSETS.size():
		_play_tray_full_feedback()
		return

	var target_scale := source.scale * COPY_SCALE
	var copy := Sprite2D.new()
	copy.texture = source.texture
	copy.scale = target_scale * 0.25
	copy.name = "%sCopy%d" % [source.name, _placed_count + 1]
	# Makanan di nampan harus selalu tergambar di atas nampan.
	copy.z_index = nampan.z_index + 1
	copy.rotation = randf_range(-0.18, 0.18)

	var item_size: Vector2 = source.texture.get_size() * target_scale
	var target := _next_slot_position(item_size)

	add_child(copy)
	copy.global_position = source.global_position
	_tray_items.append(copy)
	_placed_count += 1

	_pop_food(source)
	_play_sfx("pop", -14.0)
	_spawn_star_burst(source.global_position, 6, Color(1.0, 0.9, 0.55), 0.55)

	# Terbang ke slot nampan dengan sedikit overshoot.
	var tween := create_tween().set_parallel(true)
	tween.tween_property(copy, "position", target, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(copy, "scale", target_scale, 0.26) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(copy, "rotation", 0.0, 0.22) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)


## Makanan di meja memantul kecil saat di-tap.
func _pop_food(food: Sprite2D) -> void:
	var base: Vector2 = _food_base_scales.get(food, food.scale)
	var old: Tween = null
	if food.has_meta("pop_tween"):
		old = food.get_meta("pop_tween") as Tween
	if old and old.is_valid():
		old.kill()
	food.scale = base
	var tween := create_tween()
	tween.tween_property(food, "scale", base * 0.86, 0.06) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(food, "scale", base * 1.06, 0.08) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(food, "scale", base, 0.1) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	food.set_meta("pop_tween", tween)


## Nampan sudah penuh: kasih tanda singkat.
func _play_tray_full_feedback() -> void:
	nampan.modulate = Color(1.0, 0.6, 0.35)
	var tween := create_tween()
	tween.tween_property(nampan, "modulate", Color.WHITE, 0.25)
	_float_text(nampan.global_position + Vector2(0, -80), "Nampan penuh!", Color(1.0, 0.6, 0.3), 36)
	_spawn_star_burst(nampan.global_position, 8, Color(1.0, 0.6, 0.3), 0.6)
	_play_sfx("wrong", -12.0)


## Posisi slot berikutnya di atas nampan (mulai dari tengah, lalu menyebar),
## dijamin seluruh badan sprite tetap berada di dalam nampan.
func _next_slot_position(item_size: Vector2) -> Vector2:
	var slot := _placed_count % SLOT_OFFSETS.size()
	var cycle := _placed_count / SLOT_OFFSETS.size()

	var offset: Vector2 = SLOT_OFFSETS[slot] * SLOT_SPACING
	var position := nampan.global_position + offset + Vector2(cycle * 5.0, cycle * 5.0)
	return _clamp_into_tray(position, item_size)


## Area nampan dalam koordinat global.
func _tray_rect() -> Rect2:
	var tray_size: Vector2 = nampan.texture.get_size() * nampan.global_scale
	return Rect2(nampan.global_position - tray_size * 0.5, tray_size)


## Geser posisi supaya sprite tidak keluar dari area nampan.
func _clamp_into_tray(position: Vector2, item_size: Vector2) -> Vector2:
	var tray := _tray_rect().grow(-TRAY_MARGIN)
	var half := item_size * 0.5

	var min_x := tray.position.x + half.x
	var max_x := tray.end.x - half.x
	var min_y := tray.position.y + half.y
	var max_y := tray.end.y - half.y

	position.x = clampf(position.x, minf(min_x, max_x), maxf(min_x, max_x))
	position.y = clampf(position.y, minf(min_y, max_y), maxf(min_y, max_y))
	return position


# --- SFX sederhana (dibuat runtime, tanpa asset audio) --------------------

func _setup_sfx() -> void:
	if not PLAY_SFX:
		return
	_sfx["pop"] = _make_tone(680.0, 0.08, 0.5, 0.0, 26.0)
	_sfx["tick"] = _make_tone(1040.0, 0.05, 0.3, 0.0, 40.0)
	_sfx["success"] = _make_chime()
	_sfx["wrong"] = _make_buzz()


func _make_tone(freq: float, duration: float, volume: float, wave: int, decay: float) -> AudioStreamWAV:
	var rate := 22050
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var env := exp(-t * decay)
		var s := 0.0
		if wave == 1:
			s = signf(sin(TAU * freq * t)) * volume * env
		else:
			s = sin(TAU * freq * t) * volume * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _make_chime() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.55
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	var split := 0.13
	for i in count:
		var t := float(i) / float(rate)
		var s := 0.0
		if t < split:
			s = sin(TAU * 660.0 * t) * exp(-t * 14.0) * 0.35
		else:
			var t2 := t - split
			s = sin(TAU * 990.0 * t2) * exp(-t2 * 10.0) * 0.35
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 32767.0))
	return _make_wav(data, rate)


func _make_buzz() -> AudioStreamWAV:
	var rate := 22050
	var duration := 0.22
	var count := int(rate * duration)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t := float(i) / float(rate)
		var env := exp(-t * 9.0)
		var s := signf(sin(TAU * 150.0 * t)) * env * 0.22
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
	if not PLAY_SFX or not _sfx.has(key):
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
	player.pitch_scale = randf_range(0.96, 1.04)
	player.play()
