extends SceneTree

# Exercise the same scene and solver used by F5. Run with a graphics device.
var demo
var sim
var out := ""
var samples := 0
var ticks: Array[float] = []
var gpu: Array[float] = []
var viewport_gpu: Array[float] = []
var last_gpu_frame := -1
var failed := false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
		if arg.begins_with("--samples="): samples = int(arg.trim_prefix("--samples="))
	if out.is_empty():
		out = ProjectSettings.globalize_path("res://.godot/review")
	DirAccess.make_dir_recursive_absolute(out)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	root.size = Vector2i(1920,1080)
	demo = preload("res://demo/strand.tscn").instantiate()
	if "--economy" in OS.get_cmdline_user_args():
		demo.get_node("Sand").simulation_resolution = 1
	root.add_child(demo)
	if not demo.ready_to_play:
		push_error("A rendering device is required for the sand review.")
		quit(2)
		return
	demo.sand.set_physics_process(false)
	demo.help.hide()
	demo.status.hide()
	demo.set_process(false)
	demo.set_process_unhandled_input(false) # These runners drive the scene explicitly.
	sim = demo.sand.sim
	var original_flags: int = sim.flags
	sim.flags = 0
	await _frames(2)
	var start: Dictionary = await _snapshot()
	var centre := Vector2(5.30,4.88)
	_check(demo.sand.footprint(centre,0,false,0.045),"contact accepted")
	_check(not demo.sand.footprint(Vector2.ZERO),"edge contact rejected")
	await _frames(1)
	var end: Dictionary = await _snapshot()
	var heel := Vector2i((centre+Vector2(0.004,0.088))/(sim.dxw*0.5))
	var i: int = (heel.y*sim.ns+heel.x)*4
	var change: float = end.sand[i]-start.sand[i]
	var volume: float = end.stats.sand-start.stats.sand
	_check(change < -0.018,"heel sinks")
	_check(absf(volume)<0.00003,"footprint conserves volume")
	print("CONTACT heel_delta_m=%.6f net_volume_m3=%.9f" % [change,volume])
	sim.flags = original_flags
	await _frames(216)
	for view in [1,2,3]:
		demo._view(view)
		await _frames(12)
		var im := root.get_texture().get_image()
		_check(im.save_png(out.path_join("beach-%d.png"%view))==OK,"capture writes")
	var live: Dictionary = await _snapshot()
	_check(live.stats.min_depth > -0.0001,"nonnegative water depth")
	_check(is_finite(live.stats.sand) and live.stats.max_speed>0.05,"live swash")
	_check(live.stats.suspended>0.000001,"flow entrains sediment")
	print("LIVE ",live.stats)
	if samples>0:
		var actor_mode := "--actors" in OS.get_cmdline_user_args()
		var weight: RigidBody3D
		var contacts := [0]
		if actor_mode:
			var key := InputEventKey.new()
			key.keycode = KEY_5
			key.pressed = true
			demo._unhandled_input(key)
			weight = demo._drop_weight()
			for actor in [demo.walker,weight]:
				for pad in actor.find_children("*","Marker3D",true,false):
					pad.pressed.connect(func(_at): contacts[0]+=1)
		demo._view(1)
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		await _frames(40)
		var view_size := root.get_texture().get_size()
		var previous := Time.get_ticks_usec()
		for f in samples:
			# Repeat one contact every half second and keep a steady camera traversal.
			demo.azimuth += 0.00035
			demo._position_camera()
			if f%30==0:
				demo.sand.footprint(Vector2(2.4+0.18*((f/30)%20),4.55),0.38,f%60==0)
			await _frames(1)
			var now := Time.get_ticks_usec()
			ticks.append(float(now-previous)*0.001)
			previous = now
			viewport_gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid()))
			RenderingServer.call_on_render_thread(_sample_timestamps)
		RenderingServer.force_sync()
		ticks.sort()
		gpu.sort()
		viewport_gpu.sort()
		print("VIEWPORT_GPU p50=%.3f p95=%.3f" % [_percentile(viewport_gpu,0.5),_percentile(viewport_gpu,0.95)])
		print("BENCH size=%s samples=%d frame_ms p50=%.3f p95=%.3f solver_gpu_ms samples=%d p50=%.3f p95=%.3f" % [
			view_size,samples,_percentile(ticks,0.50),_percentile(ticks,0.95),gpu.size(),_percentile(gpu,0.5),_percentile(gpu,0.95)])
		if actor_mode:
			print("GAMEPLAY actor/pad contacts=",contacts[0]," samples=",samples)
			_check(contacts[0]>=4,"active actor workload")
			demo.walker.queue_free()
			weight.queue_free()
			await process_frame
	sim.flags = 0
	var mound := Vector2(5.68,6.35)
	sim.pile(mound,0.14,0.34,1.0,0.09,0.02)
	var piled: Dictionary = await _snapshot()
	sim.flags = sim.FLAG_THERMAL
	await _frames(100)
	var settled: Dictionary = await _snapshot()
	var cell := Vector2i(mound/(sim.dxw*0.5))
	var peak: int = (cell.y*sim.ns+cell.x)*4
	var drop: float = piled.sand[peak]-settled.sand[peak]
	var drift: float = settled.stats.sand-piled.stats.sand
	_check(drop>0.04 and absf(drift)<0.00005,"dry pile slumps conservatively")
	print("SLUMP peak_drop_m=%.6f net_volume_m3=%.9f" % [drop,drift])
	demo._view(1)
	var at := Vector2(4.18,4.32)
	var world := Vector3(at.x,demo.sand.height_at(at),at.y)
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = demo.camera.unproject_position(world)
	var hit: Vector2 = demo._pick(click.position)
	_check(hit.distance_to(at)<0.04,"pointer intersects the rendered beach")
	var previous_foot: bool = demo.left_foot
	demo._unhandled_input(click)
	_check(demo.left_foot!=previous_foot,"left click queues an alternating foot contact (hit=%s tool=%s paused=%s)"%[hit,demo.tool,demo.paused])
	await process_frame
	quit(1 if failed else 0)

func _sample_timestamps() -> void:
	var rd: RenderingDevice = RenderingServer.get_rendering_device()
	var frame := rd.get_captured_timestamps_frame()
	if frame==last_gpu_frame:
		return
	last_gpu_frame = frame
	var start := -1
	for i in rd.get_captured_timestamps_count():
		match rd.get_captured_timestamp_name(i):
			"beach_begin": start = rd.get_captured_timestamp_gpu_time(i)
			"beach_sand":
				if start>=0:
					gpu.append(float(rd.get_captured_timestamp_gpu_time(i)-start)/1e6)

func _frames(n: int) -> void:
	for i in n:
		demo.sand.advance(1.0/60.0)
		await process_frame
		await RenderingServer.frame_post_draw

func _snapshot() -> Dictionary:
	sim.request_stats()
	await _frames(1)
	var result := {}
	RenderingServer.call_on_render_thread(func(): result.sand = sim.read_sand_rt())
	RenderingServer.force_sync()
	result.stats = sim.stats.duplicate()
	return result

func _check(valid: bool, label: String) -> void:
	if not valid:
		failed = true
		push_error(label)

func _percentile(values: Array[float], fraction: float) -> float:
	if values.is_empty(): return -1.0
	return values[ceili((values.size()-1)*fraction)]
