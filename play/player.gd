extends CharacterBody3D
const EYES := 1.68
const RADIUS := .224
var cam := Camera3D.new()
var sensitivity := .0021
var eye_offset := 0.
var surface_level := 0.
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
	cam.add_child(hand)
	hand.name = "Hand"
	cam.fov = 65
	cam.far = 250
	cam.near = .034
	cam.position.y = EYES
	rotation.y = .154
	cam.rotation.x = -.046
	floor_snap_length = .235
	floor_max_angle = .67
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(event):
	if event is InputEventMouseMotion:
		rotation.y -= event.relative.x*sensitivity
		cam.rotation.x = clampf(cam.rotation.x-event.relative.y*sensitivity,-1.47,1.47)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode==KEY_E: pending_use = true
		if event.physical_keycode==KEY_Q: pending_drop = true
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		pending_dig = true

func _physics_process(delta):
	var d := Vector3(float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A)),0,
			float(Input.is_physical_key_pressed(KEY_S))-float(Input.is_physical_key_pressed(KEY_W)))
	walk(basis*d.normalized(),delta)
	action_tick(delta,Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT))

func walk(direction:Vector3,delta:float):
	var start := position
	var speed := 3. if position.y > .09 or yard.snow.packed(position) or position.z>0 else 1.5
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
	var lower:bool = position.y<.08 and yard.snow.packed(position)
	surface_level = lerpf(surface_level,-.104 if lower else 0.,1.-exp(-delta*12.))
	cam.position.y = EYES + eye_offset + surface_level
	footfall(start)

const Action := preload("res://play/interactable.gd")
const REACH := 2.1
const PERIOD := .85
var held: Action
var focus: Action
var hand := Marker3D.new()
var pending_use := false
var pending_drop := false
var pending_dig := false
var swing := 0.
var sector := -1
var contact_point := Vector3.ZERO
var stride := 0.
var left := true
var step_count := 0

func probe(a:Vector3,b:Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(a,b,1,[get_rid()])
	return get_world_3d().direct_space_state.intersect_ray(query)

func refresh():
	var eye := cam.global_position
	var ray := probe(eye,eye-cam.global_basis.z*REACH)
	focus = yard.actions.get(ray.get("collider"))
	yard.menu.hint(focus.prompt(self) if focus else "")

func take(action:Action):
	if held: return
	held = action
	held.body.collision_layer = 0
	held.body.get_node("Contact").hide()
	yard.foley.play("item")
	follow()

# Test all physical parts, including the long shaft. A wall also blocks a
# position on its far side even if the whole object would fit there.
func fits(pose:Transform3D, dropping:=false) -> bool:
	var check := PhysicsShapeQueryParameters3D.new()
	if not dropping: check.exclude = [get_rid()]
	for child in held.body.get_children():
		if not child is CollisionShape3D: continue
		check.shape = child.shape
		check.transform = pose*child.transform
		if not probe(cam.global_position,check.transform.origin).is_empty(): return false
		if not get_world_3d().direct_space_state.intersect_shape(check,1).is_empty(): return false
	return true

func follow():
	if not held: return
	var item := held.body
	var offset := Vector3(.255,-.21,-.51)
	var pose := Basis.from_euler(Vector3(.05,-.28,.035))
	if item.name == "Shovel":
		var t := 1.-swing/PERIOD
		var push := smoothstep(.01,.38,t)*(1.-smoothstep(.41,.78,t))
		var toss := sin(PI*smoothstep(.4,.96,t))
		offset = Vector3(.38,-.296,-1.127)
		var scoop := Vector3(.088,-.61,-1.411)
		if sector>=0 and swing>0:
			var near_snow:Vector3 = cam.to_local(contact_point+Vector3.UP*.105)
			scoop = Vector3(.063,clampf(near_snow.y,-.89,.025),clampf(near_snow.z,-1.94,-1.44))
		offset = offset.lerp(scoop,push) + Vector3(.34,.17,-.076)*toss
		# The concave face of the scoop points up. Aim the shaft towards
		# the right shoulder and roll it to tip the snow on the return.
		var shaft := Vector3(.1+push*.22,-.29-push*.11,.97).normalized()
		var lateral := shaft.cross(Vector3.UP).normalized()
		pose = Basis(lateral,shaft,lateral.cross(shaft)) * Basis(Vector3.UP,.12+toss*.81)
	elif item.name == "Bucket":
		offset = Vector3(.36,-.44,-.68)
		pose = Basis.from_euler(Vector3(.12,.22,-.09))
	# Retract the hand near walls. Stow out of sight in a tight corner.
	for scale_factor in [1.,.79,.58,.35]:
		hand.position = offset * scale_factor
		hand.basis = pose
		if fits(hand.global_transform):
			item.global_transform = hand.global_transform
			item.visible = true
			return
	item.visible = false
	item.global_position = cam.global_position

func put_down() -> bool:
	if not held or swing>0: return false
	var item := held.body
	var eye := cam.global_position
	var forward := -global_basis.z
	var hit := probe(eye,eye-cam.global_basis.z*REACH)
	if hit and hit.normal.y<.85 and eye.distance_to(hit.position)<1.02: return false
	var distance := .94
	if hit and hit.normal.y>.85:
		distance = clampf((hit.position-eye).dot(forward),.54,1.42)
	var dest := eye+forward*distance
	if not probe(eye,dest).is_empty(): return false
	var support := probe(dest,dest-Vector3.UP*2.35)
	if not support or support.normal.y<.93 or yard.actions.has(support.collider): return false
	var point:Vector3 = support.position
	if point.y>position.y+1.12: return false
	var pose := Transform3D(global_basis,point+Vector3.UP*.004)
	var resting := false
	if item.name=="Shovel":
		# Lean back on the step if the player points at the original spot.
		var rest := held.start.origin
		if point.distance_to(rest)<.81 and eye.distance_to(rest)<2.35:
			pose = held.start
			resting = true
		else:
			pose.basis *= Basis(Vector3.RIGHT,-PI*.5)
			pose.origin.y += .093
			var far_end := pose.origin+forward*1.32
			var ground := probe(far_end+Vector3.UP*.16,far_end-Vector3.UP*.21)
			if not ground or absf(ground.position.y-point.y)>.063: return false
	if not fits(pose,true): return false
	if resting:
		held.restore()
	else:
		# The broad physics floor stays continuous beneath the variable snow.
		if support.collider.name=="Ground" and yard.snow.packed(point):
			pose.origin.y -= .104
		item.global_transform = pose
		item.collision_layer = 1
		item.visible = true
		var shadow := item.get_node("Contact") as Node3D
		shadow.visible = item.name!="Shovel"
	held = null
	yard.foley.play("item")
	return true

func start_swing():
	if not held or held.body.name!="Shovel" or swing>0: return
	swing = PERIOD
	sector = -1
	yard.foley.play("dig")
	var aim := -cam.global_basis.z
	if aim.y>.15: return
	var eye := cam.global_position
	var target := position - global_basis.z*clampf((eye.y-position.y)/maxf(-aim.y,.01)*Vector2(aim.x,aim.z).length(),.22,1.14)
	target.y = -.1
	var hit := probe(eye,target)
	if hit and hit.collider.name=="Ground":
		sector = yard.snow.section(hit.position,.16)
		contact_point = hit.position

func action_tick(delta:float,repeat:=false):
	refresh()
	if pending_use and focus: focus.use(self)
	if pending_drop: put_down()
	if pending_dig or repeat: start_swing()
	pending_dig = false
	pending_use = false
	pending_drop = false
	if swing>0:
		var old := swing
		swing = maxf(0.,swing-delta)
		if swing<.000001: swing = 0.
		if old>PERIOD-.32 and swing<=PERIOD-.32:
			if yard.snow.clear_section(sector):
				for action in yard.portables:
					if held == action: continue
					var at:Vector3 = action.body.global_position
					if at.y>=0. and at.y<.1 and yard.snow.section(at)==sector:
						action.body.position.y -= .104
	follow()

func footfall(start:Vector3):
	var motion := position-start
	motion.y = 0.
	stride += motion.length()
	if stride<.59 or motion.length_squared()<.000001: return
	stride = fmod(stride,.59)
	var boards := position.y>.083
	var compact:bool = yard.snow.packed(position) or position.z>0
	yard.foley.play("wood" if boards else ("packed" if compact else "snow"))
	if not boards and position.z<3.8:
		yard.snow.stamp(position,motion,left)
	left = not left
	step_count += 1
