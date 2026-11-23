extends Node
## Menyimpan hasil sesi permainan terakhir supaya stage akhir tahu
## apakah harus menampilkan layar menang atau kalah.
##
## Cara pakai dari arena (nanti saat game berakhir):
##   GameState.set_result(GameState.Result.WIN, _served_correct, TOTAL_CUSTOMERS)
##   get_tree().change_scene_to_file("res://scenes/final_stage.tscn")

enum Result { WIN, LOSE }

var result: Result = Result.LOSE
var served: int = 0
var total: int = 10


func set_result(p_result: Result, p_served: int, p_total: int) -> void:
	result = p_result
	total = maxi(p_total, 1)
	served = clampi(p_served, 0, total)


func reset() -> void:
	result = Result.LOSE
	served = 0
	total = 10
