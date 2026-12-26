extends RefCounted

# Interactions are attached to the actual hit body, including the moving leaf.
enum Kind { HINGE, SWITCH, ITEM }
var kind: Kind
var body: StaticBody3D
var label: String
var index: int
var start: Transform3D
var opened := false
var moving := false

func _init(target:StaticBody3D, type:Kind, noun:String, i:=0):
	body = target
	kind = type
	label = noun
	index = i
	start = target.global_transform

func prompt(player) -> String:
	match kind:
		Kind.ITEM:
			return "" if player.held else "Взять " + label
		Kind.HINGE:
			return ("Закрыть " if opened else "Открыть ") + label
		Kind.SWITCH:
			return ("Выключить " if player.yard.house.lights[index].visible else "Включить ") + label
	return ""

func use(player):
	var yard = player.yard
	match kind:
		Kind.ITEM:
			if not player.held:
				player.take(self)
		Kind.HINGE:
			opened = not opened
			moving = true
			yard.foley.play("gate" if body==yard.gate else "door")
		Kind.SWITCH:
			var on:bool = not yard.house.lights[index].visible
			yard.house.lights[index].visible = on
			yard.house.bulbs[index].emission_energy_multiplier = 1.8 if on else 0.
			body.rotation.x = .27 if on else 0.
			yard.foley.play("switch")

func pivot(delta:float):
	if not moving: return
	var end := -PI*.5 if opened else 0.
	var angle := move_toward(body.rotation.y,end,delta*1.98)
	var pose := Transform3D(Basis(Vector3.UP,angle),body.global_position)
	var shape: CollisionShape3D = body.get_child(0)
	var check := PhysicsShapeQueryParameters3D.new()
	check.shape = shape.shape
	check.transform = pose*shape.transform
	check.exclude = [body.get_rid()]
	if body.get_world_3d().direct_space_state.intersect_shape(check,1).is_empty():
		body.rotation.y = angle
		moving = not is_equal_approx(angle,end)
	else:
		moving = false

func restore():
	body.global_transform = start
	body.collision_layer = 1
	body.visible = true
	var shadow := body.get_node("Contact") as Node3D
	shadow.transform = body.get_meta("shadow_rest")
	shadow.visible = true
