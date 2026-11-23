extends Control
## Stage terakhir setelah arena selesai.
## Menampilkan layar menang (ui win) atau kalah (kartu GAME OVER),
## lengkap dengan jumlah pesanan dan tombol Main Lagi / Menu.

const MAIN_MENU_SCENE := "res://scenes/main_menu.tscn"
const ARENA_SCENE := "res://scenes/main_arena.tscn"

@onready var win_card: TextureRect = $Main/HBox/Content/CardArea/WinCard
@onready var lose_card: Control = $Main/HBox/Content/CardArea/LoseCard
@onready var lose_score: Label = $Main/HBox/Content/CardArea/LoseCard/Info/Score
@onready var result_label: Label = $Main/HBox/Content/ResultLabel


func _ready() -> void:
	_render_result()


func _render_result() -> void:
	var won := GameState.result == GameState.Result.WIN
	var served := GameState.served
	var total := GameState.total

	win_card.visible = won
	lose_card.visible = not won

	if won:
		result_label.text = "Semua %d pelanggan terlayani!" % total
	else:
		result_label.text = "Waktu habis - %d/%d pesanan selesai." % [served, total]
		lose_score.text = "%d / %d" % [served, total]


func _on_play_again_pressed() -> void:
	GameState.reset()
	_change_scene(ARENA_SCENE)


func _on_menu_pressed() -> void:
	GameState.reset()
	_change_scene(MAIN_MENU_SCENE)


func _change_scene(path: String) -> void:
	# Pakai get_node supaya tidak bergantung pada identifier autoload saat parse.
	var transition := get_node_or_null("/root/SceneTransition")
	if transition:
		transition.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_on_menu_pressed()
