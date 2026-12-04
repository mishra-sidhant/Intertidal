extends Node3D

const Solver := preload("res://addons/intertidal/sim/beach_sim.gd")
const Profile := preload("res://addons/intertidal/sim/profile.gd")
const SandShader := preload("res://addons/intertidal/shaders/sand.gdshader")
const WaterShader := preload("res://addons/intertidal/shaders/swash.gdshader")
const TILES := 8

enum Resolution { FULL, ECONOMY }
## Choose before the node enters the scene tree. Both presets cover 8.192 m.
@export var simulation_resolution: Resolution = Resolution.FULL

## Wind velocity in beach-local XZ, metres per second.
@export var wind_velocity := Vector2(4.0,-1.2)
## Enable before adding the scene when characters or rigid bodies need ground collision.
@export var ground_collision := false
var _collider: HeightMapShape3D
var _collision_revision := -1
var _collision_heights := PackedFloat32Array()
var gust_velocity := Vector2.ZERO
var _wind_offset := Vector2.ZERO
var _surface_wind := Vector2.ZERO
var _swell_key: Array = []
var sim := Solver.new()
var sand_material := ShaderMaterial.new()
var water_material := ShaderMaterial.new()
var supported := false
var span: float
var elapsed := 0.0
var last_tide := 0.0

func _ready() -> void:
	supported = RenderingServer.get_rendering_device() != null
	if not supported:
		return
	if simulation_resolution == Resolution.ECONOMY:
		sim.nw = 128
		sim.ns = 256
		sim.dxw = 8.192 / sim.nw
		sim.dt = 1.0 / 360.0
		sim.max_substeps = 8
		sim.relax_cells = 12
	span = sim.nw * sim.dxw
	var state := Profile.build(sim.ns, sim.dxw*0.5)
	var rest := Image.create_from_data(sim.ns, sim.ns, false, Image.FORMAT_RGBAF, state.to_byte_array())
	rest.convert(Image.FORMAT_RGBAH)
	var rest_texture := ImageTexture.create_from_image(rest)
	sim.setup(state, 0.0)
	sand_material.shader = SandShader
	water_material.shader = WaterShader
	for material in [sand_material,water_material]:
		material.set_shader_parameter("sand_state",sim.sand_tex)
		material.set_shader_parameter("water_state",sim.water_tex)
		material.set_shader_parameter("rest_state",rest_texture)
		material.set_shader_parameter("variation",preload("res://addons/intertidal/art/variation.png"))
		material.set_shader_parameter("span",span)
	sand_material.set_shader_parameter("grains",preload("res://addons/intertidal/art/grains.png"))
	sand_material.set_shader_parameter("fine_color",preload("res://addons/intertidal/art/fine_sand.jpg"))
	sand_material.set_shader_parameter("shell_color",preload("res://addons/intertidal/art/shell_bank.jpg"))
	sand_material.set_shader_parameter("fine_surface",preload("res://addons/intertidal/art/fine_sand_surface.png"))
	sand_material.set_shader_parameter("shell_surface",preload("res://addons/intertidal/art/shell_bank_surface.png"))
	for material in [sand_material,water_material]:
		material.set_shader_parameter("foam_state",sim.fx_tex)
		material.set_shader_parameter("foam_lace",preload("res://addons/intertidal/art/swash_lace.png"))
	_surface_wind = wind_velocity.limit_length(25.0)
	_build_meshes()
	_update_swell()
	if ground_collision:
		enable_ground_collision()

func _physics_process(delta: float) -> void:
	if supported:
		advance(delta)

func advance(dt: float) -> void:
	elapsed += dt
	if sim.tide != last_tide:
		last_tide = sim.tide
		sand_material.set_shader_parameter("sea_level",last_tide)
		water_material.set_shader_parameter("sea_level",last_tide)
	var wind := (wind_velocity+gust_velocity).limit_length(25.0)
	sim.wind_velocity = wind
	_surface_wind = _surface_wind.lerp(wind,1.0-exp(-dt*1.8))
	water_material.set_shader_parameter("wind_axis",_surface_wind.normalized())
	water_material.set_shader_parameter("chop",clampf(_surface_wind.length()/6.0,0.0,1.8))
	_wind_offset += _surface_wind * (0.018*dt)
	water_material.set_shader_parameter("wind_offset",_wind_offset)
	water_material.set_shader_parameter("clock_s",elapsed)
	water_material.set_shader_parameter("wave_time",sim.sim_time)
	_update_swell()
	if _collider != null and _collision_revision != sim.pick_revision:
		_sync_ground()
	sim.step(dt)

func _update_swell() -> void:
	var key := [sim.waves,sim.g,sim.offshore_depth,sim.wave_ramp,sim.flags & sim.FLAG_SEA]
	if key == _swell_key:
		return
	_swell_key = key.duplicate(true)
	var waves := PackedVector4Array()
	waves.resize(4)
	var amplitude := Vector4.ZERO
	var slope_x := Vector4.ZERO
	var slope_z := Vector4.ZERO
	for i in mini(sim.waves.size(),4):
		var w: Vector4 = sim.waves[i]
		var omega := TAU/maxf(w.y,0.001)
		var k := omega*omega/(sim.g*sqrt(tanh(omega*omega*sim.offshore_depth/sim.g)))
		waves[i] = Vector4(k*sin(w.w),k*cos(w.w),omega,w.z)
		amplitude[i] = w.x if sim.flags & sim.FLAG_SEA else 0.0
		const SAMPLE_M := 0.032
		slope_x[i] = -amplitude[i]*sin(waves[i].x*SAMPLE_M)/SAMPLE_M
		slope_z[i] = -amplitude[i]*sin(waves[i].y*SAMPLE_M)/SAMPLE_M
	water_material.set_shader_parameter("swell",waves)
	water_material.set_shader_parameter("wave_amplitudes",amplitude)
	water_material.set_shader_parameter("offshore_slope_x",slope_x)
	water_material.set_shader_parameter("offshore_slope_z",slope_z)
	water_material.set_shader_parameter("wave_ramp",sim.wave_ramp)

## Position and velocity use local beach metres. shape is -1/1 for feet, 0 for a pad.
func press_contact(center: Vector2, heading: float, shape: int, size_m: Vector2, load_kg: float,
		velocity := Vector2.ZERO, impact := 0.0) -> bool:
	if not supported or load_kg <= 0.0 or not is_finite(load_kg) or not velocity.is_finite() or not is_finite(impact):
		return false
	var area := size_m.x*size_m.y*(0.61 if shape != 0 else PI/4.0)
	var pressure_kpa := load_kg*9.81/maxf(area,0.0001)*0.001
	var depth := 0.075*(1.0-exp(-pressure_kpa/54.0))
	if not sim.contact(center,heading,shape,size_m,depth):
		return false
	if velocity.length_squared()>0.001 or impact>0.01:
		sim.wake(center,maxf(size_m.x,size_m.y)*0.58,velocity,impact)
	return true

## The coarse map is published asynchronously. Upload only appreciable ground changes.
func enable_ground_collision() -> void:
	if _collider != null or not supported:
		return
	var side := sim.PICK_N
	var cell := span/side
	var initial := PackedFloat32Array()
	initial.resize(side*side)
	for z in side:
		for x in side:
			initial[z*side+x] = Profile.height((x+0.5)*cell,(z+0.5)*cell)/cell
	_collider = HeightMapShape3D.new()
	_collider.map_width = side
	_collider.map_depth = side
	_collider.map_data = initial
	var shape := CollisionShape3D.new()
	shape.shape = _collider
	var ground := StaticBody3D.new()
	ground.name = "BeachGround"
	ground.position = Vector3(span*0.5,0.0,span*0.5)
	ground.scale = Vector3.ONE*cell
	ground.add_child(shape)
	add_child(ground)

func _sync_ground() -> void:
	_collision_revision = sim.pick_revision
	var heights := sim.pick_heights
	if heights.is_empty():
		return
	var changed := heights.size() != _collision_heights.size()
	if not changed:
		for i in heights.size():
			if absf(heights[i]-_collision_heights[i])>0.003:
				changed = true
				break
	if changed:
		_collision_heights = heights
		var data := heights.duplicate()
		var scale_y := sim.PICK_N/span
		for i in data.size():
			data[i] *= scale_y
		_collider.map_data = data

func footprint(local_xz: Vector2, heading := 0.0, left := false, depth := 0.038) -> bool:
	return supported and sim.footprint(local_xz, heading, left, depth)

func height_at(local_xz: Vector2) -> float:
	var h := sim.pick_height(local_xz.x,local_xz.y)
	return Profile.height(local_xz.x,local_xz.y) if is_nan(h) else h

func _build_meshes() -> void:
	var tile_size := span / TILES
	var ground := PlaneMesh.new()
	ground.size = Vector2.ONE * tile_size
	ground.subdivide_width = mini(sim.ns / TILES,48) - 1
	ground.subdivide_depth = ground.subdivide_width
	var swash := PlaneMesh.new()
	swash.size = ground.size
	swash.subdivide_width = mini(sim.nw / TILES,24) - 1
	swash.subdivide_depth = swash.subdivide_width
	for z in TILES:
		for x in TILES:
			var centre := Vector2(x+0.5,z+0.5)*tile_size
			_add_surface(ground,sand_material,centre)
			_add_surface(swash,water_material,centre)
	var apron := _outer_ring()
	_add_surface(apron,sand_material,Vector2.ZERO)
	_add_surface(apron,water_material,Vector2.ZERO)

func _add_surface(mesh: Mesh, material: Material, centre: Vector2) -> void:
	var surface := MeshInstance3D.new()
	surface.mesh = mesh
	surface.position = Vector3(centre.x,0,centre.y)
	surface.material_override = material
	surface.set_instance_shader_parameter("tile_center",centre)
	# GPU displacement can move vertices vertically beyond the flat source mesh.
	var bounds := mesh.get_aabb()
	bounds.position.y = -8.0
	bounds.size.y = 12.0
	surface.custom_aabb = bounds
	if material == water_material:
		surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)

func _outer_ring() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var indices := PackedInt32Array()
	const EDGES := 128
	var corners := [Vector2.ZERO,Vector2.RIGHT,Vector2.ONE,Vector2.DOWN]
	for ring in 45:
		var extension := 0.045 * (pow(1.22,ring)-1.0)
		for side in 4:
			for j in EDGES:
				var frac := j / float(EDGES)
				var uv: Vector2 = corners[side].lerp(corners[(side+1)%4],frac)
				var p := (uv-Vector2.ONE*0.5)*(span+2.0*extension)+Vector2.ONE*span*0.5
				vertices.append(Vector3(p.x,0,p.y))
				if ring == 0:
					continue
				var k := ring*4*EDGES+side*EDGES+j
				var nxt := ring*4*EDGES+(side*EDGES+j+1)%(4*EDGES)
				indices.append_array(PackedInt32Array([k,nxt,nxt-4*EDGES,k,nxt-4*EDGES,k-4*EDGES]))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	return mesh

func _exit_tree() -> void:
	if supported:
		RenderingServer.call_on_render_thread(sim.free_rt)
