extends Node3D
var gate: StaticBody3D
var house := preload("res://world/house.gd").new()
var props := preload("res://world/props.gd").new()
var trees := preload("res://world/trees.gd").new()
var snow := preload("res://world/snow_path.gd").new()
var player := preload("res://play/player.gd").new()
var rng := RandomNumberGenerator.new()

const Action := preload("res://play/interactable.gd")
var menu := preload("res://play/pause_menu.gd").new()
var foley := preload("res://play/foley.gd").new()
var actions := {}
var portables := []
var leaves := []

func _ready():
	var start := Time.get_ticks_msec()
	rng.seed = 993
	var b := preload("res://world/builder.gd").new()
	_lighting(b)
	_fence(b)
	house.name = "House"
	props.name = "Props"
	trees.name = "Shore"
	snow.name = "SnowPath"
	for part in [house,props,trees,snow]:
		add_child(part)
		part.build(b)
	b.finish()
	player.name = "Player"
	add_child(player)
	menu.name = "PauseMenu"
	foley.name = "Foley"
	add_child(menu)
	add_child(foley)
	_register()
	print("Yard ready in ",Time.get_ticks_msec()-start," ms")
	var args := OS.get_cmdline_user_args()
	if "--views" in args: add_child(load("res://tests/views.gd").new())
	if "--benchmark" in args: add_child(load("res://tests/benchmark.gd").new())
	if "--check" in args and not Engine.has_meta("checking"):
		Engine.set_meta("checking",true)
		get_tree().root.add_child.call_deferred(load("res://tests/route.gd").new())

func _lighting(b):
	var env := Environment.new()
	var we := WorldEnvironment.new()
	add_child(we)
	env.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://world/sky.gdshader")
	mat.set_shader_parameter("cloud",b.tex("cloud"))
	sky.sky_material = mat
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e6e9e9")
	env.ambient_light_sky_contribution = 0.
	env.ambient_light_energy = .73
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.fog_enabled = true
	env.fog_light_color = Color("cdd2d3")
	env.fog_density = .004
	env.fog_sky_affect = .15
	we.environment = env
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-48.,31.,0.)
	sun.light_energy = .119
	sun.light_color = Color("fffffc")
	sun.shadow_enabled = true
	sun.shadow_blur = 3.2
	sun.directional_shadow_max_distance = 36.
	sun.shadow_bias = .022
	sun.shadow_normal_bias = 1.1

func _fence(b):
	for side in [-1,1]:
		_span(b,Vector3(10*side,0,0),Vector3(10*side,0,-30),1.26)
		_span(b,Vector3(.82*side,0,0),Vector3(10*side,0,0),1.18)
	_span(b,Vector3(-10,0,-30),Vector3(10,0,-30),.92)
	b.solid(self,Vector3(0,1,3.83),Vector3(22,2.4,.4))
	for x in [-10,10]:
		b.solid(self,Vector3(x,1,2),Vector3(.2,2.4,4))
	# Gate with diagonal brace, strap hinges, latch and zinc letterbox.
	gate = StaticBody3D.new()
	add_child(gate)
	gate.name = "Gate"
	gate.position = Vector3(.73,0,0)
	b.shape(gate,Vector3(-.72,.62,0),Vector3(1.43,1.08,.1))
	b.box(gate,Vector3(-.72,.606,-.063),Vector3(1.48,.085,.043),"plank",Vector3(0,0,-.485))
	for i in 10: _picket(b,gate,-.073-.144*i,1.155,.109)
	for y in [.29,.951]:
		b.box(gate,Vector3(-.72,y,-.04),Vector3(1.433,.09,.049),"plank")
		b.box(gate,Vector3(-.227,y,.028),Vector3(.49,.047,.012),"metal")
		b.cyl(gate,Vector3(0,y,-.027),.023,.166,"metal")
		for i in range(3): b.ball(gate,Vector3(-.09-i*.155,y,.038),Vector3(.02,.015,.013),"steel")
	b.box(gate,Vector3(-1.288,.91,.053),Vector3(.363,.047,.045),"metal")
	b.cyl(gate,Vector3(-1.24,.975,.054),.016,.103,"metal")
	gate.rotation.y = 0.
	var post := Vector3(-1.144,.94,.085)
	var blue = b.mat("steel").duplicate()
	blue.albedo_color = Color("617978")
	b.box(self,post,Vector3(.326,.42,.134),blue)
	b.box(self,post+Vector3(0,.224,0),Vector3(.357,.034,.166),"plank",Vector3(.125,0,0))
	b.ball(self,post+Vector3(0,.248,0),Vector3(.381,.077,.177),"snow")
	b.box(self,post+Vector3(0,.11,.07),Vector3(.236,.027,.014),Color("201e1c"))
	b.box(self,post+Vector3(0,.133,.085),Vector3(.262,.048,.009),"steel",Vector3(-.69,0,0))
	b.cyl(self,post+Vector3(0,-.146,.074),.018,.024,"steel",Vector3(PI/2,0,0))
	for dx in [-.1,0.,.1]: b.box(self,post+Vector3(dx,-.044,.069),Vector3(.039,.01,.004),"metal")

func _span(b,a:Vector3,c:Vector3,height:float):
	var group := Node3D.new()
	add_child(group)
	group.position = a
	var width := a.distance_to(c)
	group.rotation.y = -atan2(c.z-a.z,c.x-a.x)
	var count := ceili(width/2.29)
	for i in count+1:
		var x := width*i/count
		var h := height + rng.randf_range(.046,.131)
		b.box(group,Vector3(x,h*.5,0),Vector3(.13,h,.139),"plank")
		b.ball(group,Vector3(x,h-.012,0),Vector3(.169,.146,.167),"snow")
	var boards := floori(width/.163)
	for i in boards:
		_picket(b,group,(i+.5)*width/boards,height,.096)
	for y in [.32,height-.21]:
		b.box(group,Vector3(width/2,y,-.046),Vector3(width,.089,.056),"dark")
		b.box(group,Vector3(width/2,y+.048,-.048),Vector3(width,.027,.064),"snow")
	b.solid(group,Vector3(width/2,.83,0),Vector3(width+.045,1.96,.14))

func _picket(b,node,x,h,w):
	var height: float = h+rng.randf_range(-.044,.04)
	var tilt := rng.randf_range(-.028,.028)
	b.box(node,Vector3(x,height*.5+.04,0),Vector3(w,height-.08,.034),"plank",Vector3(0,0,tilt))
	if rng.randf()>.08:
		b.ball(node,Vector3(x-tilt*height*.44,height+.004,0),Vector3(w*1.16,rng.randf_range(.036,.103),.068),"snow")
	for y in [.315,h-.21]:
		b.box(node,Vector3(x,y,.019),Vector3(.012,.012,.006),"metal")


func _register():
	leaves = [Action.new(gate,Action.Kind.HINGE,"калитку"),Action.new(house.door,Action.Kind.HINGE,"дверь")]
	for action in leaves: actions[action.body] = action
	for i in 2:
		var target := house.switches[i]
		var what := "свет в комнате" if i==0 else "свет на крыльце"
		actions[target] = Action.new(target,Action.Kind.SWITCH,what,i)
	for key in ["Shovel","Bucket","Mug"]:
		var item := props.get_node(key) as StaticBody3D
		item.set_meta("shadow_rest",item.get_node("Contact").transform)
		var action := Action.new(item,Action.Kind.ITEM,{"Shovel":"лопату","Bucket":"ведро","Mug":"кружку"}[key])
		actions[item] = action
		portables.append(action)

func _physics_process(delta):
	for leaf in leaves: leaf.pivot(delta)
	for item in portables:
		if player.held == item: continue
		var point:Vector3 = item.body.global_position
		if point.y < -2 or absf(point.x)>10.55 or point.z< -30.4 or point.z>4.1: item.restore()
	var pos := player.global_position
	var indoors := pos.y>.41 and pos.z < -16.62
	foley.wind(indoors,absf(house.door.rotation.y)<.06,delta)
