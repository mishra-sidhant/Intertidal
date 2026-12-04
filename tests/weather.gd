extends SceneTree
## Deterministic forcing, native actor contacts and shadow-receiver regressions.
const Solver := preload("res://addons/intertidal/sim/beach_sim.gd")
var failed := false
var demo
var sand
var out := ""
var actors_finished := false
var lighting_finished := false
var physics_finished := false
var plant_counts := [0,0]

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, label: String) -> void:
	if not ok:
		failed = true
		push_error(label)

func _run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="): out = arg.trim_prefix("--out=")
	if out.is_empty(): out = ProjectSettings.globalize_path("res://.godot/weather")
	DirAccess.make_dir_recursive_absolute(out)
	if RenderingServer.get_rendering_device() == null:
		quit(2)
		return
	await _basin()
	root.size = Vector2i(1024,768)
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	demo = preload("res://demo/strand.tscn").instantiate()
	root.add_child(demo)
	if not demo.ready_to_play:
		quit(2)
		return
	sand = demo.sand
	sand.set_physics_process(false)
	demo.set_process(false)
	demo.set_process_unhandled_input(false) # These runners drive the scene explicitly.
	demo.help.hide()
	demo.status.hide()
	for i in 80:
		sand.advance(1.0/60.0)
		await process_frame
		await RenderingServer.frame_post_draw
	await _lights()
	await _actors()
	_check(actors_finished and lighting_finished and physics_finished,"all regression sections completed")
	print("WEATHER PASS " if not failed else "WEATHER FAILED")
	quit(1 if failed else 0)

func _basin() -> void:
	var sim := Solver.new()
	sim.nw = 128
	sim.ns = 256
	sim.dxw = 8.192/sim.nw
	sim.dt = 1.0/360.0
	sim.flags = 0
	sim.pick_every = 120
	var field := PackedFloat32Array()
	field.resize(sim.ns*sim.ns*4)
	for i in sim.ns*sim.ns:
		field[i*4] = -0.2
		field[i*4+1] = 1.0
		field[i*4+2] = 0.8
	sim.setup(field,0.0)
	var still := await _state(sim)
	var mid := (64*128+64)*4
	_check(absf(still.water[mid+1])<0.0000001,"flat closed water at rest")
	sim.wind_velocity = Vector2(10,0)
	var forced := await _state(sim)
	var expected := 1.7e-6*100.0/60.0
	print("WIND initial measured/expected discharge ",forced.water[mid+1]," / ",expected)
	_check(absf(forced.water[mid+1]-expected)<expected*0.05,"wind stress has the right direction and units")
	sim.wind_velocity = Vector2(-10,0)
	var reverse := await _state(sim)
	_check(absf(reverse.water[mid+1])<expected*0.08,"wind reversal cancels the initial impulse")
	sim.wind_velocity = Vector2.ZERO
	sim.wake(Vector2(4.1,4.1),0.25,Vector2(1.5,0),0.5)
	var stirred := await _state(sim)
	_check(stirred.water[mid+1]>0.005 and absf(stirred.stats.water-still.stats.water)<0.00002,"moving support stirs water and preserves volume")
	var at := Vector2(4.1,4.1)
	sim.contact(at,0.8,0,Vector2(0.75,0.42),0.055)
	var pressed := await _state(sim)
	_check(absf(pressed.stats.water-still.stats.water)<0.00003,"submerged bed edit preserves water volume")
	_check(absf(pressed.stats.sand-still.stats.sand)<0.00003,"large rotated pad conserves sand")
	print("BASIN wake_discharge ",stirred.water[mid+1]," bed_edit_water_drift_m3 ",pressed.stats.water-still.stats.water)
	# Same flat material and support size, then widen the heavy support.
	var loads := [10.0,80.0,80.0]
	var radii := [Vector2(0.12,0.22),Vector2(0.12,0.22),Vector2(0.34,0.40)]
	var old_beach = preload("res://addons/intertidal/sand.gd").new()
	old_beach.sim = sim
	old_beach.supported = true
	var depressions := []
	for i in 3:
		var center := Vector2(1.5+i*2.2,6.6)
		_check(old_beach.press_contact(center,0,0,radii[i],loads[i]),"load accepted")
	var weighted := await _state(sim)
	for i in 3:
		var center := Vector2i(Vector2(1.5+i*2.2,6.6)/(sim.dxw*0.5))
		depressions.append(-0.2-weighted.sand[(center.y*sim.ns+center.x)*4])
	print("PRESSURE test pad depths mm ",Vector3(depressions[0],depressions[1],depressions[2])*1000.0)
	_check(depressions[1]>2.0*depressions[0] and depressions[2]<depressions[1]*0.5,"mass and bearing area both affect sinkage")
	old_beach.free()
	# Re-establish a level basin before measuring steady wind setup at two gauges.
	sim.wind_velocity = Vector2.ZERO
	RenderingServer.call_on_render_thread(sim.free_rt)
	RenderingServer.force_sync()
	sim = Solver.new()
	sim.nw = 128
	sim.ns = 256
	sim.dxw = 8.192/128
	sim.dt = 1.0/360.0
	sim.flags = 0
	sim.setup(field,0.0)
	var level_difference := 0.0
	var gauges := 0
	for tick in 3300:
		sim.wind_velocity = Vector2(10.0*smoothstep(0.0,1200.0,tick),0.0)
		sim.step(1.0/60.0)
		await process_frame
		await RenderingServer.frame_post_draw
		if tick>=1920 and tick%30==0:
			var result := []
			RenderingServer.call_on_render_thread(func(): result.append(sim.read_water_rt()))
			RenderingServer.force_sync()
			level_difference += result[0][(64*128+108)*4]-result[0][(64*128+20)*4]
			gauges += 1
	var head := level_difference/gauges
	var predicted := 1.7e-4*(108-20)*sim.dxw/(9.81*0.20)
	print("WIND basin head measured/expected mm ",1000*head," / ",1000*predicted)
	_check(absf(head-predicted)<0.10*predicted,"steady wind setup agrees with hydrostatic balance")
	RenderingServer.call_on_render_thread(sim.free_rt)
	RenderingServer.force_sync()
	# Wind transport in an initially level, dry bed with one patch of loose material.
	sim = Solver.new()
	sim.nw = 128
	sim.ns = 256
	sim.dxw = 8.192/128
	sim.dt = 1.0/360.0
	sim.flags = sim.FLAG_THERMAL
	sim.tide = -2.0
	for z in sim.ns:
		for x in sim.ns:
			var i := (z*sim.ns+x)*4
			field[i] = 0.2
			field[i+1] = 0.90 if z>=160 and z<=200 else 0.04
			field[i+2] = 0.0 if x>=100 and x<=150 and ((z>=100 and z<=150) or (z>=160 and z<=200)) else 1.0
	sim.setup(field,-2.0)
	var dry_start := await _state(sim)
	sim.wind_velocity = Vector2(13.0,0.0)
	for i in 48:
		sim.step(1.0/60.0)
		await process_frame
		await RenderingServer.frame_post_draw
	var drifted := await _state(sim)
	var a := (128*256+100)*4
	var b := (128*256+151)*4
	_check(drifted.sand[a]<0.1998 and drifted.sand[b]>0.2002,"wind moves loose dry sand downwind")
	_check(absf(drifted.sand[(180*256+100)*4]-0.2)<0.00001,"wet loose sand resists the same wind")
	_check(absf(drifted.stats.sand-dry_start.stats.sand)<0.00003,"wind transport conserves the dry bed")
	print("DRIFT upwind/downwind mm ",1000*(drifted.sand[a]-dry_start.sand[a])," / ",1000*(drifted.sand[b]-dry_start.sand[b]))
	RenderingServer.call_on_render_thread(sim.free_rt)
	RenderingServer.force_sync()
	physics_finished = true

func _state(sim) -> Dictionary:
	sim.request_stats()
	sim.step(1.0/60.0)
	await process_frame
	await RenderingServer.frame_post_draw
	var state := {}
	RenderingServer.call_on_render_thread(func():
		state.water = sim.read_water_rt()
		state.sand = sim.read_sand_rt())
	RenderingServer.force_sync()
	state.stats = sim.stats.duplicate()
	return state

func _capture() -> Image:
	for i in 3:
		await process_frame
		await RenderingServer.frame_post_draw
	return root.get_texture().get_image()

func _lights() -> void:
	root.use_taa = false
	var camera: Camera3D = demo.camera
	camera.attributes = null
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = 4.0
	camera.position = Vector3(4.1,5.1,3.2)
	camera.look_at(Vector3(4.1,0,3.2),Vector3.FORWARD)
	var sun: DirectionalLight3D = demo.find_children("*","DirectionalLight3D",true,false)[0]
	var sun_transform := sun.transform
	sun.rotation_degrees = Vector3(-79.0,-90.0,0.0)
	var strip := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.72,0.18,4.0)
	strip.mesh = box
	strip.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	strip.position = Vector3(4.11,0.90,3.22)
	demo.add_child(strip)
	strip.hide()
	var lit := await _capture()
	strip.show()
	var shade := await _capture()
	shade.save_png(out.path_join("sun-shadow.png"))
	var wet := Vector2i(camera.unproject_position(Vector3(4.08,0.0,1.85)))
	var dry := Vector2i(camera.unproject_position(Vector3(4.08,0.2,4.65)))
	var wet_loss := _luma(lit,wet)-_luma(shade,wet)
	var dry_loss := _luma(lit,dry)-_luma(shade,dry)
	_check(dry_loss>0.018 and wet_loss>0.018,"directional shadow crosses sand and swash")
	# Isolate transparent water so a shadow on the bed cannot pass the receiver test.
	for surface in sand.get_children():
		if surface is MeshInstance3D and surface.material_override==sand.sand_material: surface.hide()
	var water_shade := await _capture()
	strip.hide()
	var water_lit := await _capture()
	var water_loss := _luma(water_lit,wet)-_luma(water_shade,wet)
	_check(water_loss>0.003,"water itself receives the occluder shadow")
	sand.water_material.set_shader_parameter("wind_axis",Vector2.RIGHT)
	sand.water_material.set_shader_parameter("chop",0.0)
	var calm := await _capture()
	sand.water_material.set_shader_parameter("chop",1.6)
	var crosswind := await _capture()
	var difference := 0.0
	var pixels := 0
	for y in range(wet.y-60,wet.y+60,2):
		for x in range(wet.x-90,wet.x+90,2):
			difference += absf(calm.get_pixel(x,y).get_luminance()-crosswind.get_pixel(x,y).get_luminance())
			pixels += 1
	print("RIPPLES isolated water mean absolute pixel luminance change ",difference/pixels)
	_check(difference/pixels>0.001,"wind changes resolved water highlights with a frozen solver")
	sand.water_material.set_shader_parameter("chop",0.70)
	for surface in sand.get_children():
		if surface is MeshInstance3D and surface.material_override==sand.sand_material: surface.show()
	sun.hide()
	var bulb := OmniLight3D.new()
	bulb.position = Vector3(4.08,1.8,3.2)
	bulb.light_color = Color(1.0,0.55,0.22)
	bulb.light_energy = 7.0
	bulb.omni_range = 4.0
	bulb.shadow_enabled = true
	demo.add_child(bulb)
	var point_lit := await _capture()
	strip.show()
	var point_shade := await _capture()
	var local_pixel := Vector2i(camera.unproject_position(Vector3(4.08,0.03,3.35)))
	var local_loss := _luma(point_lit,local_pixel)-_luma(point_shade,local_pixel)
	print("LIGHT encoded luminance loss dry/wet/water only/point ",dry_loss," / ",wet_loss," / ",water_loss," / ",local_loss)
	_check(local_loss>0.025,"shore receives a local light shadow")
	strip.queue_free()
	bulb.queue_free()
	sun.transform = sun_transform
	sun.show()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	demo._view(3)
	lighting_finished = true

func _luma(im: Image, p: Vector2i) -> float:
	var sum := 0.0
	for y in range(-6,7):
		for x in range(-6,7):
			sum += im.get_pixel(p.x+x,p.y+y).get_luminance()
	return sum/169.0

func _actors() -> void:
	var key := InputEventKey.new()
	key.keycode = KEY_5
	key.pressed = true
	demo._unhandled_input(key)
	for marker in demo.walker.find_children("*","Marker3D",true,false):
		var side: int = marker.contact_shape-1
		marker.pressed.connect(func(_at): plant_counts[side] += 1)
	demo.focus = Vector3(4.6,0.18,4.8)
	var body: RigidBody3D = demo._drop_weight()
	var pad = body.find_children("*","Marker3D",true,false)[0]
	var supports := [0]
	pad.pressed.connect(func(_at): supports[0]+=1)
	sand.set_physics_process(true)
	for i in 260: await physics_frame
	var pos: Vector3 = body.position
	var gap: float = pos.y-0.1-sand.height_at(Vector2(pos.x,pos.z))
	print("ACTORS left/right=",plant_counts," rigidbody contacts=",supports[0]," support gap_m=",gap)
	_check(plant_counts[0]>=2 and plant_counts[1]>=2,"both ankle chains plant while walking")
	_check(supports[0]>0 and absf(gap)<0.045,"falling rigid body meets the live ground")
	var count: int = supports[0]
	for i in 50: await physics_frame
	_check(count==supports[0],"stationary weight does not keep stamping")
	demo._view(3)
	var image := await _capture()
	image.save_png(out.path_join("walker.png"))
	actors_finished = true
