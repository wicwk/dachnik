extends CharacterBody3D
const EYES := 1.68
const RADIUS := .224
var cam := Camera3D.new()
var sensitivity := .0021
var eye_offset := 0.
var yard: Node

func _ready():
	yard = get_parent()
	position = Vector3(0,.002,1)
	var body := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.height = 1.776
	capsule.radius = RADIUS
	body.shape = capsule
	body.position.y = .888
	add_child(body)
	add_child(cam)
	cam.fov = 65
	cam.far = 250
	cam.near = .034
	cam.position.y = EYES
	rotation.y = .128
	cam.rotation.x = -.046
	floor_snap_length = .235
	floor_max_angle = .67
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		rotation.y -= event.relative.x*sensitivity
		cam.rotation.x = clampf(cam.rotation.x-event.relative.y*sensitivity,-1.47,1.47)
	if event.is_action_pressed("ui_cancel"): get_tree().quit()

func _physics_process(delta):
	var d := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	walk(basis*d.normalized(),delta)

func walk(direction:Vector3,delta:float):
	var start := position
	var speed := 3. if position.y > .09 or position.z>0 else 1.5
	var step := direction*speed*delta
	# Climb the two risers only, leaving normal object contacts solid.
	if absf(position.x+2.35)<.99 and absf(position.z+14.52)<.87 and step.z<0:
		var up := Vector3.UP*.196
		var raised := global_transform.translated(up)
		if test_move(global_transform,step) and not test_move(global_transform,up) and not test_move(raised,step):
			position.y += up.y
	velocity = direction*speed
	velocity.y = -1.6
	move_and_slide()
	apply_floor_snap()
	eye_offset = lerpf(eye_offset+start.y-position.y,0.,1.-exp(-delta*13.))
	cam.position.y = EYES + eye_offset
