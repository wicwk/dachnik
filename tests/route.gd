extends Node
## Run in Godot or the release build with --headless --fixed-fps 60 -- --check.
## Real world colliders, interaction rays and 60 Hz walk/swing updates.
const DT := 1./60.
var yard
var p
var bad := 0
var checks := 0

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	call_deferred("run")

func verify(value:bool, what:String):
	checks += 1
	if not value:
		bad += 1
		print("FAIL ",what,"  ",p.position)
	else: print("OK   ",what)

func ticks(n:int):
	for i in n: await get_tree().physics_frame

func walk(x:float,z:float):
	var point := Vector3(x,0,z)
	var still := 0
	for k in 800:
		var step:Vector3 = point-p.position
		step.y = 0
		if step.length()<.045: break
		var before:Vector3 = p.position
		await get_tree().physics_frame
		p.walk(step.normalized(),DT)
		p.follow()
		still = still+1 if before.distance_squared_to(p.position)<.00001 else 0
		if still>15: break
	var error:Vector3 = point-p.position
	error.y = 0
	verify(error.length()<.08, "Walk to %s, %s" % [x,z])

func look(point:Vector3):
	var delta:Vector3 = point-p.cam.global_position
	p.rotation.y = atan2(-delta.x,-delta.z)
	p.cam.rotation.x = asin(delta.normalized().y)
	p.refresh()

func use(target:Node3D,loc:=Vector3.ZERO):
	look(target.to_global(loc))
	var matched:bool = p.focus and p.focus.body==target
	verify(matched,"Ray → "+str(target.name))
	if not matched: print("Saw ", p.probe(p.cam.global_position,p.cam.global_position-p.cam.global_basis.z*2.1))
	if matched:
		p.pending_use = true
		p.action_tick(DT)

func dig(i:int):
	var q:Vector2 = yard.snow.AXIS*(i+.5)*1.2
	look(Vector3(q.x,0,q.y))
	p.pending_dig = true
	for k in 51:
		await get_tree().physics_frame
		p.action_tick(DT)
	verify(yard.snow.depths[i]==0.,"Shovel section "+str(i+1))

func run():
	yard = get_tree().current_scene
	p = yard.player
	p.set_physics_process(false)
	var gate = yard.gate
	var h = yard.house
	var items = yard.props
	var snow = yard.snow
	var shovel = items.get_node("Shovel")
	var bucket = items.get_node("Bucket")
	var mug = items.get_node("Mug")
	await ticks(3)
	verify(p.position.distance_to(Vector3(0,0,1))<.01 and p.cam.fov==65,"Initial player")
	# A front leaf and the windowpane must occlude a target even in reach.
	look(Vector3(-.11,.88,0))
	verify(p.focus==yard.actions[gate],"Gate prompt")
	p.position = Vector3(0,0,2.44)
	look(Vector3(-.11,.88,0))
	verify(not p.focus,"2.1 m range")
	var rest:Transform3D = mug.global_transform
	p.position = Vector3(-5.48,0,-15.86)
	mug.position = Vector3(-5.48,1.58,-17.21)
	await ticks(2)
	look(mug.global_position+Vector3.UP*.05)
	verify(not p.focus,"Glass blocks ray")
	mug.position = Vector3(-4.22,1.58,-17.21)
	p.position.x = -4.22
	await ticks(2)
	look(mug.global_position+Vector3.UP*.05)
	verify(not p.focus,"Wall blocks ray")
	mug.global_transform = rest
	p.position = Vector3(0,.001,1)
	await ticks(2)
	use(gate,Vector3(-.84,.93,0))
	await ticks(54)
	verify(gate.rotation.y< -1.55,"Open gate with moving collider")
	await walk(-.06,-.55)
	yard.actions[gate].use(p)
	await ticks(54)
	verify(gate.rotation.y<-.01 and gate.rotation.y> -1.56 and not yard.actions[gate].moving,"Obstruction stops gate")
	yard.actions[gate].use(p)
	await ticks(54)
	verify(gate.rotation.y< -1.55,"Reverse gate")
	var previous_z:float = p.position.z
	for k in 6:
		await get_tree().physics_frame
		p.walk(Vector3.FORWARD,DT)
	verify(absf(previous_z-p.position.z-.15)<.003,"Virgin speed 1.5 m/s")
	await walk(-2.31,-13.68)
	verify(snow.footprints.size()>=20 and snow.cleared==0,"Virgin route and prints")
	var alternating := true
	for i in range(1,snow.footprints.size()):
		alternating = alternating and snow.footprints[i].left!=snow.footprints[i-1].left
	verify(alternating,"Left/right alternation")
	use(shovel,Vector3(0,.82,-.059))
	verify(p.held!=null and p.held.body==shovel,"Pick up shovel")
	await walk(-2.35,-15.58)
	verify(absf(p.position.y-.51)<.01,"Climb without jump")
	look(Vector3(-2.35,1.63,-16.6))
	verify(not p.put_down() and p.held!=null,"Blocked drop keeps shovel")
	use(h.door,Vector3(-.7,1.,0))
	await ticks(55)
	verify(h.door.rotation.y< -1.55,"Open door while carrying shovel")
	var marks:int = snow.footprints.size()
	await walk(-2.35,-18.34)
	await walk(-4.84,-18.34)
	verify(p.held!=null and snow.footprints.size()==marks,"Room with shovel, no prints on wood")
	await walk(-2.35,-18.34)
	for i in [0,1,0,1]:
		var expected:bool = not h.lights[i].visible
		var other:bool = h.lights[1-i].visible
		use(h.switches[i])
		verify(h.lights[i].visible==expected and h.lights[1-i].visible==other,"Independent switch "+str(i))
	await walk(-2.35,-14.5)
	verify(p.held!=null,"Exit with shovel")
	# Dig five, retrace to the porch, then return to the boundary and finish.
	for i in range(11,6,-1):
		if i<11:
			var q:Vector2 = snow.AXIS*((i+1.32)*1.2)
			await walk(q.x,q.y)
		await dig(i)
	for mark in snow.footprints:
		if mark.sector==7: verify(false,"Old prints on cleared section")
	verify(snow.cleared==3968,"Five cleared")
	var prev:int = snow.cleared
	await dig(7)
	verify(snow.cleared==prev,"No duplicate berm")
	await walk(-2.26,-13.82)
	verify(snow.footprints.back().weight<.6,"Shallow print on path")
	for i in range(6,-1,-1):
		var q:Vector2 = snow.AXIS*((i+1.32)*1.2)
		await walk(q.x,q.y)
		await dig(i)
	verify(snow.cleared==4095 and snow.depths.count(0.)==12,"Five plus seven, no gaps")
	previous_z = p.position.z
	for k in 6:
		await get_tree().physics_frame
		p.walk(Vector3.FORWARD,DT)
	verify(absf(previous_z-p.position.z-.3)<.003,"Path speed 3 m/s")
	await walk(-2.35,-13.8)
	look(Vector3(-2.99,.34,-14.74))
	verify(p.put_down(),"Leave shovel on step")
	await walk(-2.35,-15.55)
	await walk(-2.35,-18.34)
	for sw in h.switches: use(sw)
	await walk(-2.35,-13.78)
	await walk(0,1.)
	verify(h.lights[0].visible and h.lights[1].visible and p.held==null,"Return to gate, both lamps")
	await walk(1.40,-6.79)
	use(mug,Vector3(0,.054,0))
	await walk(-2.35,-13.71)
	await walk(-2.35,-15.51)
	use(bucket,Vector3(0,.2,0))
	verify(p.held!=null and p.held.body==mug,"One free hand rule")
	look(Vector3(-3.23,.51,-15.65))
	verify(p.put_down(),"Place mug")
	await ticks(2)
	use(bucket,Vector3(0,.2,0))
	verify(p.held!=null and p.held.body==bucket,"Carry bucket")
	look(Vector3(-1.28,.51,-15.36))
	verify(p.put_down(),"Place bucket")
	verify(items.get_node("Mug")==mug and items.get_node("Bucket")==bucket and items.get_node("Shovel")==shovel and yard.portables.size()==3,"Three unique objects")
	mug.position.y = -10.
	await ticks(3)
	verify(mug.global_transform.is_equal_approx(yard.actions[mug].start),"Object recovery")
	# Block a closing leaf with the player, then reverse.
	await walk(-2.35,-17.)
	yard.actions[h.door].use(p)
	await ticks(58)
	verify(h.door.rotation.y<-.05 and h.door.rotation.y> -1.56 and not yard.actions[h.door].moving,"Obstruction stops door")
	yard.actions[h.door].use(p)
	await ticks(58)
	verify(h.door.rotation.y< -1.55,"Door reverses")
	for i in 164:
		snow.stamp(Vector3(-.1,0.,-.1*i), Vector3.FORWARD, i%2==0)
	verify(snow.footprints.size()==160,"160 print limit")
	var pause_key := InputEventKey.new()
	pause_key.keycode = KEY_ESCAPE
	pause_key.pressed = true
	get_viewport().push_input(pause_key,true)
	await get_tree().process_frame
	verify(get_tree().paused and yard.menu.sheet.visible,"Esc pause")
	var angles:Vector3 = p.rotation
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(220,0)
	get_viewport().push_input(motion,true)
	verify(p.rotation.is_equal_approx(angles),"Pause freezes look")
	get_viewport().push_input(pause_key,true)
	await get_tree().process_frame
	verify(not get_tree().paused and yard.menu.hud.visible,"Resume")
	yard.menu.restart()
	await get_tree().scene_changed
	yard = get_tree().current_scene
	p = yard.player
	await ticks(3)
	verify(yard.snow.cleared==0 and yard.snow.footprints.is_empty() and not p.held,"Restart snow and hand")
	verify(not yard.house.lights[0].visible and not yard.house.lights[1].visible and is_zero_approx(yard.gate.rotation.y) and is_zero_approx(yard.house.door.rotation.y),"Restart lights and leaves")
	for item in yard.portables:
		verify(item.body.global_transform.is_equal_approx(item.start),"Restored "+item.label)
	# Send input through the viewport to cover real key bindings.
	look(Vector3(-.2,.9,0))
	var interact := InputEventKey.new()
	interact.physical_keycode = KEY_E
	interact.pressed = true
	get_viewport().push_input(interact,true)
	await ticks(56)
	verify(yard.gate.rotation.y< -1.55,"E through viewport")
	print("CHECKS ",checks," FAILED ",bad)
	yard.foley.queue_free()
	yard.set_physics_process(false)
	p.set_physics_process(false)
	await get_tree().process_frame
	OS.delay_msec(195)
	get_tree().quit(0 if bad==0 else 1)
