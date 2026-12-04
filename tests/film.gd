extends SceneTree

var demo
var weather := false
var folder := ""

func _initialize() -> void:
	call_deferred("_record")

func _record() -> void:
	weather = "--weather" in OS.get_cmdline_user_args()
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			folder = arg.trim_prefix("--out=")
	if folder.is_empty():
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(folder)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	demo = preload("res://demo/strand.tscn").instantiate()
	root.add_child(demo)
	if not demo.ready_to_play:
		quit(2)
		return
	demo.sand.set_physics_process(false)
	demo.set_process(false)
	demo.set_process_unhandled_input(false) # These runners drive the scene explicitly.
	demo.help.hide()
	demo.status.hide()
	for i in 170:
		await _advance()
	for frame in 300:
		if weather:
			_weather_shot(frame)
		else:
			if frame==0:
				demo._view(1)
			elif frame==90:
				demo._view(2)
			elif frame==177:
				demo.focus = Vector3(4.68,0.14,4.02)
				demo.azimuth = -0.67
				demo.elevation = 1.04
				demo.distance = 1.08
				demo.camera.fov = 47
				demo.camera.attributes = null
			demo.azimuth += 0.00075 if frame < 177 else 0.00034
			demo._position_camera()
			if frame==202:
				demo.sand.footprint(Vector2(4.43,4.13),0.85,true,0.052)
			if frame==231:
				demo.sand.footprint(Vector2(4.77,3.94),0.62,false,0.046)
		await _advance()
		await _advance()
		var im := root.get_texture().get_image()
		if im.save_jpg(folder.path_join("%04d.jpg"%frame),0.94)!=OK:
			quit(2)
			return
	print("FILM frames=300 fps=30")
	quit()

func _weather_shot(frame: int) -> void:
	if frame<75:
		if frame==0: demo._view(1)
		demo.azimuth += 0.0018
		demo._position_camera()
	elif frame<165:
		demo.camera.attributes = null
		demo.camera.fov = 43
		var t := (frame-75)/90.0
		demo.camera.position = Vector3(4.92-0.31*t,0.36,3.64)
		demo.camera.look_at(Vector3(4.16-0.28*t,0.025,2.60),Vector3.UP)
		if frame==75: demo.sand.wind_velocity = Vector2.ZERO
		if frame==100: demo.sand.wind_velocity = Vector2(-11,3)
	else:
		if frame==165:
			var key := InputEventKey.new()
			key.keycode = KEY_5
			key.pressed = true
			demo._unhandled_input(key)
			demo.walker.phase = -1.05
			demo.walker._place()
			demo.camera.attributes = null
		var foot: Vector3 = demo.walker.position
		demo.camera.fov = 46
		demo.camera.position = foot+Vector3(0.75,0.42,0.82)
		demo.camera.look_at(foot+Vector3(0.0,0.11,0.0),Vector3.UP)

func _advance() -> void:
	demo.sand.advance(1.0/60.0)
	await process_frame
	await RenderingServer.frame_post_draw
