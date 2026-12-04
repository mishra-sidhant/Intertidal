class_name SandContact3D
extends Marker3D
## Put the marker at the underside of a foot or support. Local -Z is forward.
signal pressed(center: Vector2)
@export var beach: Node3D
@export var forward_source: Node3D
@export_enum("Pad", "Left foot", "Right foot") var contact_shape := 0
@export var size_m := Vector2(0.105,0.270)
@export_range(0.01,5000.0,0.01,"or_greater") var mass_kg := 75.0
@export_range(0.001,1.0) var load_fraction := 1.0
@export_range(0.0,0.10) var sole_clearance := 0.022
var _body: RigidBody3D
var _previous := Vector3.INF
var _last_press := Vector2.INF
var _last_load := 0.0
var _planted := false

func _ready() -> void:
	process_physics_priority = 10
	var ancestor := get_parent()
	while ancestor != null:
		if ancestor is RigidBody3D:
			_body = ancestor
			break
		ancestor = ancestor.get_parent()

func _physics_process(delta: float) -> void:
	update_contact(delta)

func update_contact(delta: float) -> void:
	if not is_instance_valid(beach) or not beach.supported or delta <= 0.0:
		return
	var p: Vector3 = beach.to_local(global_position)
	var xz := Vector2(p.x,p.z)
	var motion := Vector3.ZERO if not _previous.is_finite() else p-_previous
	_previous = p
	if motion.length()>maxf(0.65,delta*8.0):
		_planted = false
		motion = Vector3.ZERO
	if xz.x<0 or xz.y<0 or xz.x>beach.span or xz.y>beach.span:
		_planted = false
		return
	var gap: float = p.y-beach.height_at(xz)
	if gap>sole_clearance+(0.035 if _planted else 0.0):
		_planted = false
		return
	var spacing := clampf(minf(size_m.x,size_m.y)*0.60,0.035,0.18)
	var load_kg := (_body.mass if _body != null else mass_kg)*load_fraction
	var velocity := motion/delta
	var source := forward_source if forward_source != null else self
	var facing: Vector3 = beach.global_basis.inverse()*(-source.global_basis.z)
	var heading := atan2(facing.x,-facing.z)
	var shape := -1 if contact_shape == 1 else int(contact_shape == 2)
	if not _planted:
		_press(xz,heading,shape,load_kg,velocity,maxf(0.0,-velocity.y))
	elif contact_shape == 0 and _last_press.distance_to(xz)>=spacing:
		var start := _last_press
		var count := clampi(floori(start.distance_to(xz)/spacing),1,12)
		for i in count:
			_press(start.lerp(xz,(i+1.0)/count),heading,shape,load_kg,velocity,0.0)
	elif load_kg>_last_load*1.15:
		_press(xz,heading,shape,load_kg,Vector3.ZERO,0.0)

func _press(center: Vector2, heading: float, shape: int, load_kg: float, velocity: Vector3, impact: float) -> void:
	if beach.press_contact(center,heading,shape,size_m,load_kg,Vector2(velocity.x,velocity.z),impact):
		_last_press = center
		_last_load = load_kg
		_planted = true
		pressed.emit(center)
