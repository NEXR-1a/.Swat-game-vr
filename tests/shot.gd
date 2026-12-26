extends Node3D
## Renders review screenshots (needs a display, e.g. xvfb-run).

func snap(name_: String) -> void:
	for i in 24:
		RenderingServer.render_loop_enabled = i > 20
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png("/tmp/out/%s.png" % name_)
	RenderingServer.render_loop_enabled = false

func _ready() -> void:
	# Draw only the frames we save (needs --fixed-fps); there is no GPU here.
	RenderingServer.render_loop_enabled = false
	# Character line-up.
	var studio := Node3D.new()
	add_child(studio)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.45, 0.47, 0.5)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.75, 0.75, 0.8)
	studio.add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.6, 0.5, 0)
	studio.add_child(sun)
	var cam := Camera3D.new()
	cam.position = Vector3(0, 1.05, 3.6)
	cam.fov = 44
	studio.add_child(cam)
	cam.current = true
	var looks := [["operator", "idle"], ["investigator", "idle"], ["civilian", "wave"], ["worker", "cower"], ["suspect", "aim"], ["suspect", "surrender"]]
	for i in looks.size():
		var h := Humanoid.new(looks[i][0])
		h.pose = looks[i][1]
		var holder := Node3D.new()
		holder.position.x = -2.25 + i * 0.9
		holder.rotation.y = PI - 0.25
		holder.add_child(h)
		studio.add_child(holder)
	await snap("characters")
	studio.queue_free()
	await get_tree().process_frame
	# Views of the district.
	var main: Node3D = load("res://main.tscn").instantiate()
	add_child(main)
	var menu: Menu = main.menu
	for page in ["intro", "main", "missions", "briefing", "settings", "results", "pause"]:
		if page == "results":
			menu.outcome = {"success": true, "reason": "", "unlocked": true}
			main.mission.rank = "A"
			main.mission.score = 1480
			main.mission.progress.best[main.mission.index] = [1480, "A"]
		menu.open(page)
		if page == "intro":
			for i in 300:
				await get_tree().process_frame
		for i in 90:
			await get_tree().physics_frame
		await snap("ui_" + page)
	menu.skip()
	var view := Camera3D.new()
	view.fov = 80
	view.far = 110
	add_child(view)
	for v in [["street", Vector3(-9, 1.7, 10.2), Vector3(3, 2.0, 19)], ["hq", Vector3(0.6, 1.7, 20.2), Vector3(-0.8, 1.2, 28)],
			["alley", Vector3(-7.4, 1.7, 8.0), Vector3(-9.2, 1.6, -5)], ["house", Vector3(0.4, 1.65, 3.2), Vector3(0, 1.2, -4)]]:
		view.position = v[1]
		view.look_at(v[2])
		view.current = true
		await snap(v[0])
		print("VIEW ", v[0], " draw_calls=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			" triangles=", RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME))
	get_tree().quit()
