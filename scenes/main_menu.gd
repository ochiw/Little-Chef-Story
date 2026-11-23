extends Control


func _on_start_button_pressed() -> void:
	var button := $StartButton
	button.disabled = true
	button.pivot_offset = button.size * 0.5

	# Efek tombol tertekan sebentar sebelum layar memudar.
	var press := create_tween()
	press.tween_property(button, "scale", Vector2(0.94, 0.94), 0.08) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	press.tween_property(button, "scale", Vector2.ONE, 0.14) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

	_change_scene("res://scenes/main_arena.tscn")


func _change_scene(path: String) -> void:
	# Pakai get_node supaya tidak bergantung pada identifier autoload saat parse.
	var transition := get_node_or_null("/root/SceneTransition")
	if transition:
		transition.change_scene(path)
	else:
		get_tree().change_scene_to_file(path)
