extends SceneTree


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var arena: Node2D = load("res://scenes/main_arena.tscn").instantiate()
	root.add_child(arena)
	await process_frame

	var nampan: Sprite2D = arena.get_node("Nampan")
	var fill: ProgressBar = arena.get_node("HUD/StarUI/Fill")
	var buyers: Array[Sprite2D] = [arena.get_node("BuyerPink"), arena.get_node("BuyerBlue")]

	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("C:/Users/Asus/AppData/Local/Temp/opencode/stars_0.png")
	print("awal: value=", fill.value)

	arena.set("_time_left", 999.0)
	await create_timer(4.3).timeout

	var served := 0
	while served < 10:
		for buyer in buyers:
			var bar := buyer.get_node("OrderBar") as Sprite2D
			if not buyer.visible or not bar.visible:
				continue
			await _serve(arena, buyer, nampan)
			served += 1
			print("served=", served, " value=", fill.value,
				" stars=", _star_states(arena))
			if served == 5:
				await RenderingServer.frame_post_draw
				root.get_texture().get_image().save_png("C:/Users/Asus/AppData/Local/Temp/opencode/stars_50.png")
		await create_timer(3.2).timeout

	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("C:/Users/Asus/AppData/Local/Temp/opencode/stars_100.png")
	print("akhir: value=", fill.value, " stars=", _star_states(arena))
	quit()


func _star_states(arena: Node2D) -> String:
	var parts: Array[String] = []
	for i in 3:
		var star: TextureRect = arena.get_node("HUD/StarUI/Star%d" % (i + 1))
		parts.append("gold" if star.modulate != Color.WHITE else "cream")
	return ",".join(parts)


func _serve(arena: Node2D, buyer: Sprite2D, nampan: Sprite2D) -> void:
	var bar: Sprite2D = buyer.get_node("OrderBar")
	for child in bar.get_children():
		var item := child as Sprite2D
		var food := _food_for(arena, item.texture.resource_path.get_file())
		_click(food.global_position)
		await process_frame
	_drag(nampan.global_position, buyer.global_position)
	await create_timer(0.4).timeout


func _food_for(arena: Node2D, file_name: String) -> Sprite2D:
	var list: Array = arena.get("_food_sprites")
	for entry in list:
		var sprite := entry as Sprite2D
		if sprite.texture.resource_path.get_file() == file_name:
			return sprite
	return null


func _click(pos: Vector2) -> void:
	_push_button(pos, true)
	_push_button(pos, false)


func _drag(from: Vector2, to: Vector2) -> void:
	_push_button(from, true)
	_push_motion(to)
	_push_button(to, false)


func _push_button(pos: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = pos
	event.global_position = pos
	root.push_input(event, true)


func _push_motion(pos: Vector2) -> void:
	var event := InputEventMouseMotion.new()
	event.position = pos
	event.global_position = pos
	root.push_input(event, true)
