extends Node3D

@onready var sand := $Sand
@onready var camera: Camera3D = $Camera
var focus := Vector3.ZERO
var azimuth := 0.0
var elevation := 0.0
var distance := 1.0
var tool := 0
var left_foot := false
var walker: Node3D
var wind_preset := 1
var paused := false
var help: Label
var status: Label
var notice_until := 0
var ready_to_play := false

func _ready() -> void:
	if not sand.supported:
		var hint := Label.new()
		hint.text = "Intertidal requires Godot 4.7 with a Vulkan-capable Forward+ renderer."
		add_child(hint)
		return
	_lighting()
	_view(1)
	_dress()
	for i in 10:
		var point := Vector2(3.93+(i-4)*0.37,4.35+(i-4)*0.16+(0.067 if i%2 else -0.067))
		sand.footprint(point,1.98+0.10*sin(i*2.31),i%2==0,0.041+0.009*sin(2.9*i))
	_overlay()
	ready_to_play = true

func _lighting() -> void:
	var panorama := PanoramaSkyMaterial.new()
	panorama.panorama = preload("res://demo/art/blouberg.hdr")
	var sky := Sky.new()
	sky.sky_material = panorama
	sky.radiance_size = Sky.RADIANCE_SIZE_256
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.sky_rotation = Vector3(0,PI,0)
	env.background_energy_multiplier = 0.84
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.84
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.87
	env.ambient_light_color = Color(0.72,0.81,0.94)
	env.ambient_light_sky_contribution = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	var world := WorldEnvironment.new()
	world.environment = env
	add_child(world)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0,0.86,0.68)
	sun.light_energy = 1.54
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 11.0
	sun.shadow_bias = 0.028
	sun.shadow_normal_bias = 0.42
	add_child(sun)
	# PanoramaSkyMaterial longitude is atan(x,-z), latitude is acos(y).
	var longitude := 0.05615 * TAU
	var altitude := (0.5-0.45410)*PI
	var direction := Vector3(sin(longitude)*cos(altitude),sin(altitude),-cos(longitude)*cos(altitude)).rotated(Vector3.UP,PI)
	sun.look_at(-direction,Vector3.UP)

func _view(index: int) -> void:
	var eye: Vector3
	if index == 1:
		eye = Vector3(4.88,0.89,5.37)
		focus = Vector3(4.15,0.135,4.38)
		camera.fov = 43
	elif index == 2:
		eye = Vector3(4.62,0.283,3.78)
		focus = Vector3(4.35,0.061,3.64)
		camera.fov = 35
	else:
		eye = Vector3(5.42,1.57,6.42)
		focus = Vector3(3.74,0.04,3.12)
		camera.fov = 52
	var lens := CameraAttributesPractical.new()
	lens.dof_blur_far_enabled = index != 3
	lens.dof_blur_far_distance = eye.distance_to(focus) * 1.09
	lens.dof_blur_far_transition = 1.7 if index == 1 else 0.56
	lens.dof_blur_amount = 0.085 if index == 1 else 0.12
	camera.attributes = lens
	var offset := eye-focus
	distance = offset.length()
	azimuth = atan2(offset.x,offset.z)
	elevation = asin(offset.y/distance)
	_position_camera()

func _position_camera() -> void:
	var flat := cos(elevation)*distance
	var pos := focus + Vector3(sin(azimuth)*flat,sin(elevation)*distance,cos(azimuth)*flat)
	pos.y = maxf(pos.y,sand.height_at(Vector2(pos.x,pos.z))+0.045)
	camera.position = pos
	camera.look_at(focus,Vector3.UP)

func _dress() -> void:
	var valve := preload("res://demo/scallop.gd").mesh()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://demo/shaders/shell.gdshader")
	mat.set_shader_parameter("variation",preload("res://addons/intertidal/art/variation.png"))
	mat.set_shader_parameter("sand_state",sand.sim.sand_tex)
	mat.set_shader_parameter("span",sand.span)
	_valve(valve,mat,Vector2(4.31,4.38),31.0,1.0,0.004)
	_valve(valve,mat,Vector2(4.33,3.63),-33.0,0.89,0.003)
	_valve(valve,mat,Vector2(3.29,4.62),133.0,0.62,0.007)

	var shards := ShaderMaterial.new()
	shards.shader = preload("res://demo/shaders/fragment.gdshader")
	shards.set_shader_parameter("scan",preload("res://addons/intertidal/art/shell_bank.jpg"))
	shards.set_shader_parameter("sand_state",sand.sim.sand_tex)
	shards.set_shader_parameter("span",sand.span)
	var fragments := [preload("res://demo/art/razor_1.obj"),preload("res://demo/art/razor_2.obj"),preload("res://demo/art/razor_3.obj")]
	var rng := RandomNumberGenerator.new()
	rng.seed = 267
	for i in 26:
		var x := rng.randf_range(2.85,5.15)
		var z := 3.64+0.24*sin(2.2*x)+rng.randfn(0.0,0.145)
		_valve(fragments[i%3],shards,Vector2(x,z),rng.randf_range(-175.0,175.0),
			rng.randf_range(0.38,0.85),rng.randf_range(0.001,0.003))

func _valve(mesh: Mesh, mat: ShaderMaterial, center: Vector2, yaw: float, scale_m: float, sink: float) -> void:
	var prop := MeshInstance3D.new()
	prop.mesh = mesh
	prop.position = Vector3(center.x,0,center.y)
	prop.rotation_degrees.y = yaw
	prop.scale = Vector3.ONE*scale_m
	prop.material_override = mat
	prop.set_instance_shader_parameter("anchor",center)
	prop.set_instance_shader_parameter("radius",0.035*scale_m)
	prop.set_instance_shader_parameter("burial",sink)
	prop.extra_cull_margin = 0.65
	add_child(prop)

func _overlay() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	help = Label.new()
	help.text = "1–3   Cameras       5   Walker       W   Wind       B   Drop weight\nLMB   Use tool       D   Dig       P   Pile       F   Footprint\nRMB   Orbit       Wheel   Zoom       Arrows   Pan       Space   Pause       H   Hide"
	help.position = Vector2(24,22)
	help.add_theme_font_size_override("font_size",17)
	help.add_theme_constant_override("outline_size",5)
	help.add_theme_color_override("font_outline_color",Color(0.03,0.045,0.04,0.77))
	layer.add_child(help)
	help.hide()
	status = help.duplicate()
	status.text = "H   Controls"
	layer.add_child(status)
	status.show()
	notice_until = Time.get_ticks_msec()+4500

func _notice(message: String) -> void:
	status.text = message
	status.visible = not help.visible
	notice_until = Time.get_ticks_msec()+2000

func _unhandled_input(event: InputEvent) -> void:
	if not ready_to_play:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:

			KEY_1,KEY_2,KEY_3: _view(event.keycode-KEY_1+1)
			KEY_5:
				if is_instance_valid(walker):
					walker.queue_free()
					walker = null
				else:
					walker = preload("res://demo/walker.gd").new()
					walker.beach = sand
					walker.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
					sand.add_child(walker)
					_view(3)
			KEY_W:
				wind_preset = (wind_preset+1)%3
				sand.wind_velocity = [Vector2.ZERO,Vector2(4.0,-1.2),Vector2(-11.0,3.0)][wind_preset]
				_notice("Wind %.1f m/s"%sand.wind_velocity.length())
			KEY_B:
				if not paused:
					_drop_weight()
			KEY_H:
				help.visible = not help.visible
				status.hide()
			KEY_F:
				tool = 0
				_notice("Footprint")
			KEY_D:
				if not event.shift_pressed:
					tool = 1
					_notice("Dig")
			KEY_P:
				tool = 2
				_notice("Pile")
			KEY_SPACE:
				paused = not paused
				sand.set_physics_process(not paused)
				if is_instance_valid(walker):
					walker.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
				for body in sand.get_children():
					if body is RigidBody3D:
						body.freeze = paused
						body.set_process_mode(Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT)
				_notice("Paused" if paused else "Playing")
	if event is InputEventMouseMotion and event.button_mask & MOUSE_BUTTON_MASK_RIGHT:
		azimuth -= event.relative.x*0.006
		elevation = clampf(elevation+event.relative.y*0.005,0.095,1.46)
		_position_camera()
	if event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN:
				distance = clampf(distance*(0.87 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.15),0.27,5.3)
				_position_camera()
			MOUSE_BUTTON_LEFT:
				if tool==0 and not paused:
					var hit := _pick(event.position)
					if hit != Vector2.INF and sand.footprint(hit,azimuth+0.17*(-1 if left_foot else 1),left_foot):
						left_foot = not left_foot

func _process(delta: float) -> void:
	if not ready_to_play:
		return
	if Time.get_ticks_msec()>notice_until:
		status.hide()
	var motion := Input.get_vector("ui_left","ui_right","ui_up","ui_down")
	if motion != Vector2.ZERO:
		var pan := Vector2(motion.x,motion.y).rotated(-azimuth)*distance*delta*0.79
		focus.x = clampf(focus.x+pan.x,0.5,sand.span-0.5)
		focus.z = clampf(focus.z+pan.y,0.8,sand.span-0.5)
		focus.y = sand.height_at(Vector2(focus.x,focus.z))
		_position_camera()
	if tool != 0 and not paused and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		var hit := _pick(get_viewport().get_mouse_position())
		if hit == Vector2.INF:
			return
		if tool == 1:
			sand.sim.dig(hit,0.17,0.32,minf(delta,0.05))
		else:
			sand.sim.pile(hit,0.16,0.37,minf(delta,0.05),0.26,0.24)

func _drop_weight() -> RigidBody3D:
	sand.enable_ground_collision()
	var body := RigidBody3D.new()
	body.mass = 60.0
	body.axis_lock_angular_x = true
	body.axis_lock_angular_z = true
	var box := BoxMesh.new()
	box.size = Vector3(0.22,0.20,0.32)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.19,0.23,0.24)
	metal.metallic = 0.76
	metal.roughness = 0.36
	box.material = metal
	var visual := MeshInstance3D.new()
	visual.mesh = box
	body.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.shape = BoxShape3D.new()
	collision.shape.size = box.size
	body.add_child(collision)
	var pad := preload("res://addons/intertidal/sim/sand_contact_3d.gd").new()
	pad.beach = sand
	pad.position.y = -box.size.y*0.5
	pad.size_m = Vector2(box.size.x,box.size.z)
	body.add_child(pad)
	var at := Vector2(focus.x,focus.z).clampf(0.55,sand.span-0.55)
	body.position = Vector3(at.x,sand.height_at(at)+0.46,at.y)
	body.linear_velocity = Vector3(-0.66,0.0,-0.28)
	sand.add_child(body)
	return body

func _pick(pixel: Vector2) -> Vector2:
	var start := camera.project_ray_origin(pixel)
	var dir := camera.project_ray_normal(pixel)
	var last_t := 0.0
	# March only the active patch. Refine the first crossing against live height.
	for i in 190:
		var t := 0.025+i*0.053
		var p := start+dir*t
		var xz := Vector2(p.x,p.z)
		if xz.x>0.16 and xz.y>0.16 and xz.x<sand.span-0.16 and xz.y<sand.span-0.16 and p.y<=sand.height_at(xz):
			var lo := last_t
			var hi := t
			for k in 8:
				var mid := 0.5*(lo+hi)
				var q := start+dir*mid
				if q.y>sand.height_at(Vector2(q.x,q.z)):
					lo = mid
				else:
					hi = mid
			var hit := start+dir*hi
			return Vector2(hit.x,hit.z)
		last_t = t
	return Vector2.INF
