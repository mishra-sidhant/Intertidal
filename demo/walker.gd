extends Node3D
## Optional animated contact example. The rig faces +Z in its source file.
const Contact := preload("res://addons/intertidal/sim/sand_contact_3d.gd")
var beach: Node3D
var phase := 0.0

func _ready() -> void:
	var rig: Node3D = load("res://demo/art/CesiumMan.glb").instantiate()
	rig.rotation.y = PI
	rig.scale = Vector3.ONE*1.22
	add_child(rig)
	var anim: AnimationPlayer = rig.find_children("*","AnimationPlayer",true,false)[0]
	anim.callback_mode_process = AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_PHYSICS
	anim.get_animation("Animation").loop_mode = Animation.LOOP_LINEAR
	anim.play("Animation")
	var skeleton: Skeleton3D = rig.find_children("*","Skeleton3D",true,false)[0]
	for side in ["L","R"]:
		var bone := BoneAttachment3D.new()
		bone.bone_name = "leg_joint_%s_5"%side
		skeleton.add_child(bone)
		var sole := Contact.new()
		sole.beach = beach
		sole.forward_source = self
		sole.contact_shape = 1 if side == "L" else 2
		sole.sole_clearance = 0.035
		bone.add_child(sole)
	_place()

func _physics_process(dt: float) -> void:
	# Match the planted foot's backward speed while following the curve.
	var tangent := Vector2(-1.55*sin(phase),0.92*cos(phase))
	phase = fmod(phase + dt*1.02/tangent.length(),TAU)
	_place()

func _place() -> void:
	var at := Vector2(4.13+1.55*cos(phase),3.42+0.92*sin(phase))
	var tangent := Vector2(-1.55*sin(phase),0.92*cos(phase))
	position = Vector3(at.x,beach.height_at(at)-0.012,at.y)
	rotation.y = atan2(-tangent.x,-tangent.y)
