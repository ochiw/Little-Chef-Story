extends CanvasLayer
## Transisi fade antar-scene supaya perpindahan terasa lebih halus.
## Dipakai lewat autoload: SceneTransition.change_scene("res://...").

const FADE_OUT_TIME := 0.3
const FADE_IN_TIME := 0.35
const FADE_COLOR := Color(0.07, 0.03, 0.02, 1.0)

var _fade: ColorRect
var _busy := false


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS

	_fade = ColorRect.new()
	_fade.name = "Fade"
	_fade.color = Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.hide()
	add_child(_fade)

	# ColorRect di bawah CanvasLayer tidak selalu otomatis mengikuti viewport,
	# jadi ukurannya diset eksplisit dan diperbarui saat ukuran viewport berubah.
	_fit_fade()
	get_viewport().size_changed.connect(_fit_fade)


func _fit_fade() -> void:
	_fade.position = Vector2.ZERO
	_fade.size = get_viewport().get_visible_rect().size


func change_scene(path: String) -> void:
	if _busy:
		return
	_busy = true
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP

	# Fade ke gelap dulu.
	_fade.color = Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.0)
	_fade.show()

	var fade_out := create_tween()
	fade_out.tween_property(_fade, "color", FADE_COLOR, FADE_OUT_TIME) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	await fade_out.finished

	var error := get_tree().change_scene_to_file(path)
	if error != OK:
		push_error("SceneTransition: gagal membuka %s (error %d)" % [path, error])
		_fade.hide()
		_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_busy = false
		return

	# Beri waktu scene baru selesai dipasang, lalu fade masuk.
	await get_tree().process_frame
	await get_tree().process_frame

	var fade_in := create_tween()
	fade_in.tween_property(
		_fade,
		"color",
		Color(FADE_COLOR.r, FADE_COLOR.g, FADE_COLOR.b, 0.0),
		FADE_IN_TIME
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	await fade_in.finished

	_fade.hide()
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_busy = false
