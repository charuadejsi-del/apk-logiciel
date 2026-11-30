extends SceneTree
## Renders the opening and menu from the real Main scene at fixed timestamps.
func _initialize() -> void:
	call_deferred("_run")
func _run() -> void:
	var main = (load("res://scenes/ui/Main.tscn") as PackedScene).instantiate()
	root.add_child(main)
	await process_frame
	main.set_process(false)
	for f: int in range(5):
		main._process(0.0)
		await process_frame
	var times := OS.get_cmdline_user_args()
	for value: String in times:
		var t := float(value)
		if t < 0.0:
			main._show_menu()
			main.clock = 0.0
			main._process(0.0)
		else:
			main.clock = t
			main._process(0.0)
		for k: int in range(3):
			await process_frame
		root.get_viewport().get_texture().get_image().save_png("/tmp/shots/intro_%05.2f.png" % t)
	quit()
