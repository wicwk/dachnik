extends Node3D
## Objects in metres. Carried objects use the centre of their base as origin.

var b
var rng := RandomNumberGenerator.new()

func group(root: Node3D, label: String, p: Vector3, yaw := 0.0) -> Node3D:
	var g := Node3D.new()
	root.add_child(g)
	g.name = label
	g.position = p
	g.rotation.y = yaw
	return g


# Regular u/v patches share vertices so light wraps around small imperfections.
func patch(parent: Node3D, mat: Material, nx: int, ny: int, extent: Vector2, surface: Callable, flip := false):
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in range(ny+1):
		for i in range(nx+1):
			var u := float(i)/nx
			var v := float(j)/ny
			tool.set_uv(Vector2(u,v)*extent)
			tool.add_vertex(surface.call(u,v))
			if i and j:
				var k := j*(nx+1)+i
				for offset in ([-nx-2,-1,-nx-1, 0,-nx-1,-1] if flip else [-nx-2,-nx-1,-1, 0,-1,-nx-1]):
					tool.add_index(k+offset)
	tool.generate_normals()
	tool.generate_tangents()
	tool.set_material(mat)
	var instance := MeshInstance3D.new()
	parent.add_child(instance)
	instance.mesh = tool.commit()


func spun(parent: Node3D, material: Material, radius: float, height: float, profile: Callable, segments := 48):
	patch(parent,material,segments,20,Vector2(radius*TAU,height),
		func(u,v):
			var angle: float = u*TAU
			var r: float = profile.call(angle,v)
			return Vector3(cos(angle)*r,height*v,sin(angle)*r)
	)


func ring(parent: Node3D, y: float, r: float, thickness: float, material: Material, x := 0.0, z := 0.0):
	var mesh := TorusMesh.new()
	mesh.outer_radius = r+thickness
	mesh.inner_radius = r-thickness
	mesh.rings = 48
	mesh.ring_segments = 8
	var instance := MeshInstance3D.new()
	parent.add_child(instance)
	instance.position = Vector3(x,y,z)
	instance.mesh = mesh
	instance.material_override = material
	return instance


func portable(label: String, p: Vector3, yaw := 0.0) -> StaticBody3D:
	var body := StaticBody3D.new()
	add_child(body)
	body.name = label
	body.position = p
	body.rotation.y = yaw
	return body


func enamel(hex: String, roughness: float, metallic: float) -> StandardMaterial3D:
	var m: StandardMaterial3D = b.mat('steel').duplicate()
	m.albedo_color = Color(hex)*Color(1.48,1.51,1.56,1)
	m.roughness = roughness
	m.metallic = metallic
	return m


func build(builder):
	b = builder
	rng.seed = 420154
	shovel()
	bucket()
	table()
	grill()
	stool()
	shed()


func blade(u: float, v: float) -> Vector3:
	var t := u*2-1
	var ribs := pow(max(0.0,cos(t*6*PI)),4.0)
	var edge := pow(abs(t),14.0)
	var contour := sin(v*PI*0.71)
	var depression: float = -(0.069+ribs*0.009)*contour+edge*0.076*v
	return Vector3(t*(.226-.022*v), .35*v-v*edge*.027, depression)


func shovel():
	var s := portable("Shovel",Vector3(-2.946,.341,-14.701),.11)
	s.rotation.z = .30
	s.rotation.x = -.18
	s.position.y += .066
	var shadow := contact(s,.478,.222)
	shadow.basis = s.basis.inverse()
	shadow.position = shadow.basis * Vector3(.033,-.062,0)
	var red: StandardMaterial3D = b.mat('red').duplicate()
	red.albedo_color = Color("e7e6e2")
	red.cull_mode = BaseMaterial3D.CULL_DISABLED
	var grip := enamel("2c302f",.59,.07)
	var rivet := enamel("969188",.32,.56)
	patch(s,red,72,16,Vector2(.6,.44),blade,true)
	b.box(s,Vector3(0,.01,-.003),Vector3(.456,.021,.009),'steel',Vector3(-.34,0,0))
	for x in [-.201,-.1,0.,.1,.201]:
		b.ball(s,Vector3(x,.01,.002),Vector3(.01,.01,.005),rivet)
	for i in 36:
		b.beam(s,blade(i/36.,1),blade((i+1)/36.,1),.005,red)
	for j in [0.,1.]:
		for i in 12:
			b.beam(s,blade(j,i/12.),blade(j,(i+1)/12.),.005,red)
	b.beam(s,Vector3(0,.105,-.051),Vector3(0,.435,-.059),.025,red,18,.022)
	b.beam(s,Vector3(0,.43,-.059),Vector3(0,1.235,-.059),.0185,'wood',20,.017)
	for y in [.29,.398]:
		b.ball(s,Vector3(0,y,-.035),Vector3(.012,.012,.008),rivet)
	b.cyl(s,Vector3(0,1.236,-.059),.020,.073,grip)
	for side in [-1,1]:
		b.beam(s,Vector3(0,1.26,-.059),Vector3(.059*side,1.312,-.059),.013,grip,12,.011)
		b.beam(s,Vector3(.059*side,1.312,-.059),Vector3(.065*side,1.375,-.059),.011,grip,12)
		b.ball(s,Vector3(.059*side,1.312,-.059),Vector3.ONE*.022,grip)
		b.ball(s,Vector3(.065*side,1.375,-.059),Vector3.ONE*.029,grip)
	b.beam(s,Vector3(-.064,1.375,-.059),Vector3(.064,1.375,-.059),.015,grip,20)
	for i in range(-5,6):
		b.cyl(s,Vector3(.01*i,1.375,-.059),.0157,.004,grip,Vector3(0,0,PI/2))
	b.shape(s,Vector3(0,.182,-.032),Vector3(.442,.328,.092))
	b.shape(s,Vector3(0,.86,-.059),Vector3(.113,1.064,.060))


func bucket():
	var p := portable("Bucket",Vector3(-1.322,.512,-15.474),-.4)
	contact(p,.47,.47)
	var metal: StandardMaterial3D = b.mat("steel").duplicate()
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	spun(p,metal,.15,.308,
		func(a,t):
			var dent := -.013*exp(-pow((a-1.6)*6,2)-pow((t-.36)*9,2))
			dent -= .007*exp(-pow((a-1.25)*8,2)-pow((t-.46)*4,2))
			return .115+.04*t+dent+.0015*sin(a*7+t*16)*sin(t*PI)
	)
	b.cyl(p,Vector3(0,.008,0),.116,.01,metal,Vector3.ZERO,48)
	ring(p,.307,.155,.0055,metal)
	ring(p,.248,.147,.003,metal)
	ring(p,.012,.117,.003,metal)
	for side in [-1,1]:
		b.box(p,Vector3(side*.154,.262,0),Vector3(.01,.04,.034),metal)
		b.beam(p,Vector3(side*.154,.268,0),Vector3(side*.169,.268,0),.009,"metal")
	var a := Vector3(.169,.268,0)
	for i in range(1,35):
		var theta := PI*i/34.0
		var point := Vector3(.169*cos(theta),.268-.076*sin(theta),.154*sin(theta))
		b.beam(p,a,point,.0037,"metal")
		a = point
	b.shape(p,Vector3(0,.155,0),Vector3(.3,.31,.3))


func mug(position_on_table: Vector3, yaw: float):
	var p := portable("Mug",position_on_table,yaw)
	contact(p,.2,.2)
	var tin := enamel("fff9e0",.34,.08)
	tin.albedo_texture = null
	tin.albedo_color = Color("e6decb")
	tin.normal_scale = .15
	var lip := enamel("242520",.32,.33)
	tin.cull_mode = BaseMaterial3D.CULL_DISABLED
	spun(p,tin,.052,.11,func(_a,t): return .051+.001*t-.004*pow(1.-t,28.))
	ring(p,.11,.052,.0028,lip)
	ring(p,.004,.0465,.0025,tin)
	b.cyl(p,Vector3(0,.004,0),.048,.007,tin,Vector3.ZERO,40)
	var a := Vector3(.05,.088,0)
	for i in range(1,19):
		var angle := i*PI/18.
		var point := Vector3(.05+.039*pow(sin(angle),.65),.058+.030*cos(angle),0)
		b.beam(p,a,point,.0055,tin,10)
		a = point
	for i in 9:
		var theta := rng.randf_range(.8,2.4)
		var radius := rng.randf_range(.002,.004)
		var y: float = [.009,.104][i%2] + rng.randf_range(-.005,.005)
		b.ball(p,Vector3(.051*cos(theta),y,.051*sin(theta)),Vector3.ONE*radius*1.6,'metal')
	b.shape(p,Vector3(.012,.057,0),Vector3(.144,.114,.11))


func thermos(tabletop):
	var p := group(tabletop,"Thermos",Vector3(-.264,.806,.078))
	contact(p,.23,.23)
	var forest := enamel("3f4a3e",.47,.16)
	forest.albedo_texture = null
	forest.albedo_color = Color("374234")
	forest.normal_scale = .12
	var stainless := enamel("deddd8",.25,.53)
	stainless.albedo_texture = null
	stainless.albedo_color = Color("c9c4b8")
	stainless.normal_scale = .13
	b.cyl(p,Vector3(0,.148,0),.062,.282,forest,Vector3.ZERO,40)
	for y in [.013,.028,.25,.27]:
		ring(p,y,.061,.0026,forest)
	b.cyl(p,Vector3(0,.007,0),.064,.014,stainless,Vector3.ZERO,40)
	b.cyl(p,Vector3(0,.288,0),.062,.028,forest,Vector3.ZERO,40,.05)
	b.cyl(p,Vector3(0,.326,0),.049,.057,stainless,Vector3.ZERO,40,.047)
	ring(p,.353,.045,.0026,stainless)
	ring(p,.302,.05,.002,stainless)
	b.solid(p,Vector3(0,.178,0),Vector3(.12,.356,.12))


func cloth(u: float, v: float) -> Vector3:
	var x := u*2.-1.
	var z := v*1.25-.625
	var dx := maxf(0,absf(x)-.762)
	var dz := maxf(0,absf(z)-.409)
	var drop := Vector2(dx,dz).length()
	var wave := sin(28*x+dz*3+cos(48*z))*sin(18*z+dx*4)
	var fold := .102+.036*wave+.034*cos(z*26+x*39)
	var corner := minf(dx,dz)
	var px := x-signf(x)*(dx*(1.-fold)-corner*(.47+.06*wave))
	var pz := z-signf(z)*(dz*(1.-fold)-corner*(.49+.06*wave))
	return Vector3(px,.806-drop+.002*wave+.017*drop*cos(24*x+z*14),pz)


func table():
	var p := group(self,"Table",Vector3(2.55,0,-7.65),-.19)
	var gingham := StandardMaterial3D.new()
	gingham.albedo_texture = load("res://assets/gingham.jpg")
	gingham.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	gingham.cull_mode = BaseMaterial3D.CULL_DISABLED
	gingham.roughness = .71
	patch(p,gingham,120,72,Vector2(2.15,1.34),cloth)
	b.box(p,Vector3(0,.768,0),Vector3(1.495,.061,.792),'wood')
	for i in [-1,1]:
		b.box(p,Vector3(.62*i,.302,0),Vector3(.066,.094,.657),'dark')
		b.box(p,Vector3(0,.664,.29*i),Vector3(1.32,.132,.052),'wood')
		for j in [-1,1]:
			b.box(p,Vector3(.62*i,.345,.29*j),Vector3(.089,.82,.089),'plank')
			b.ball(p,Vector3(.62*i,.032,.29*j),Vector3(.236,.137,.215),"snow")
	b.box(p,Vector3(0,.351,0),Vector3(1.27,.082,.054),'plank')
	b.solid(p,Vector3(0,.403,0),Vector3(1.51,.806,.81))
	thermos(p)
	mug(p.transform*Vector3(-.509,.807,.212),p.rotation.y+.08)


func stool():
	var p := group(self,"Stool",Vector3(2.034,0,-6.581),-.553)
	var canvas := enamel("8c7d5e",.94,.0)
	canvas.cull_mode = BaseMaterial3D.CULL_DISABLED
	var alloy := enamel("7c7b6e",.5,.4)
	patch(p,canvas,24,24,Vector2(.418,.37),func(u,v):
		var sag := sin(PI*u)
		return Vector3((u-.5)*.416,.462-sag*.03+.002*sin(v*54+u*5),(v-.5)*.35)
	)
	for i in [-1,1]:
		var x: float = i*.208
		var d: float = .204+.013*i
		b.beam(p,Vector3(x,.45,-d),Vector3(x,.45,d),.014,'metal')
		b.beam(p,Vector3(x,.45,-.175),Vector3(x,.45,.175),.016,canvas)
		b.beam(p,Vector3(-x,.02,-d),Vector3(-x,.02,d),.014,'metal')
		for j in [-1,1]:
			var z: float = j*d
			b.beam(p,Vector3(x,.45,z),Vector3(-x,.02,z),.014,'metal')
			b.ball(p,Vector3(x,.45,z),Vector3.ONE*.028,alloy)
		b.beam(p,Vector3(0,.235,i*.168),Vector3(0,.235,i*.232),.017,alloy)
	b.solid(p,Vector3(0,.224,0),Vector3(.417,.448,.419))


func grill():
	var p := group(self,"Grill",Vector3(.9,0,-8.5),-.24)
	var iron := enamel("57534e",.58,.36)
	var ash := enamel("5b5853",1.,.0)
	var coal := enamel("282928",.94,.0)
	for i in [-1,1]:
		for j in [-1,1]:
			var x: float = i*.463
			var z: float = j*.203
			var leg := Vector3(x,.29,z)
			var angle := Vector3(-j*.08,0,i*.083)
			b.box(p,leg,Vector3(.035,.717,.038),"metal",angle)
			b.box(p,leg+Vector3(i*.019,0,0),Vector3(.004,.718,.044),iron,angle)
			b.ball(p,Vector3(x,.016,z),Vector3(.175,.116,.148),'snow')
		var end: float = .46*i
		b.box(p,Vector3(end,.7125,0),Vector3(.01,.237,.415),'metal')
		b.box(p,Vector3(end,.832,0),Vector3(.018,.012,.421),iron)
		b.beam(p,Vector3(.447*i,.249,-.196),Vector3(.447*i,.249,.196),.01,'metal')
		b.beam(p,Vector3(end,.781,-.093),Vector3(.535*i,.781,-.093),.007,iron)
		b.beam(p,Vector3(end,.781,.093),Vector3(.535*i,.781,.093),.007,iron)
		b.beam(p,Vector3(.535*i,.781,-.093),Vector3(.535*i,.781,.093),.008,iron)
		var front: float = .206*i
		b.box(p,Vector3(0,.716,front),Vector3(.929,.236,.009),'metal')
		for j in 17:
			b.cyl(p,Vector3((j-8)*.052,.664,front*1.022),.0105,.002,Color("141413"),Vector3(PI/2,0,0),12)
		for j in 12:
			b.box(p,Vector3((j-5.5)*.077,.835,front),Vector3(.067,.009,.017),iron)
		for j in [-1,1]:
			for y in [.618,.802]:
				b.ball(p,Vector3(j*.429,y,front*1.02),Vector3.ONE*.015,iron)
	b.box(p,Vector3(0,.596,0),Vector3(.923,.016,.411),"metal")
	b.box(p,Vector3(0,.614,0),Vector3(.909,.034,.405),ash)
	for i in 106:
		var r := rng.randf_range(.017,.056)
		b.box(p,Vector3(rng.randf_range(-.411,.411),rng.randf_range(.621,.647),rng.randf_range(-.16,.16)),Vector3(r,.7*r,1.04*r),ash if i%3==0 else coal,Vector3(rng.randf(),rng.randf()*3,rng.randf()))
	b.solid(p,Vector3(0,.42,0),Vector3(.934,.84,.424))


func shed():
	var p := group(self,"Shed",Vector3(6.08,0,-24),-.31)
	# North-sloping lean-to, ventilated cladding and an inset door.
	b.box(p,Vector3(0,1.055,0),Vector3(3.96,2.39,2.954),'dark')
	b.solid(p,Vector3(0,1.21,0),Vector3(4.05,2.63,3.054))
	var roof_angle := -atan(.164)
	for j in [-1,1]:
		var y: float = 2.45+.246*j
		for i in 28:
			var x := (i-13.5)/7.
			b.box(p,Vector3(x,y*.5-.061,j*1.49+rng.randf_range(-.008,.008)),Vector3(.138,y+.13,.056),"plank" if i%7 else "wood",Vector3(0,0,rng.randf_range(-.0014,.0014)))
		for i in 21:
			var z := (i-10)/7.
			var high := 2.45+.164*z
			b.box(p,Vector3(j*1.994+rng.randf_range(-.004,.004),high*.5-.061,z),Vector3(.056,high+.13,.137),"plank" if i%5 else "wood")
		b.box(p,Vector3(j*2.025,2.37,0),Vector3(.106,.13,3.495),"dark",Vector3(roof_angle,0,0))
		b.box(p,Vector3(0,y-.109,j*1.53),Vector3(4.185,.101,.1),'wood')
		b.box(p,Vector3(0,.098,j*1.528),Vector3(4.066,.133,.071),'dark')
		b.box(p,Vector3(j*2.017,.098,0),Vector3(.07,.133,3.),'dark')
		for side in [-1,1]:
			var post: float = j*1.978
			var h: float = 2.433+side*.246
			b.box(p,Vector3(post,h*.5-.053,side*1.5),Vector3(.146,h+.113,.142),'wood')
	b.box(p,Vector3(-.69,1.046,1.55),Vector3(1.191,2.137,.063),"dark")
	for i in 7:
		b.box(p,Vector3(-.69+(i-3)*.151,1.018,1.59),Vector3(.146,2.006,.052),"plank")
	for i in [-1,1]:
		var y: float = 1.055+.796*i
		b.box(p,Vector3(-.69+.579*i,1.049,1.583),Vector3(.088,2.084,.097),'wood')
		b.box(p,Vector3(-.69,y,1.636),Vector3(1.066,.125,.043),'wood')
		b.box(p,Vector3(-1.106,y,1.668),Vector3(.332,.048,.024),'metal')
		b.cyl(p,Vector3(-1.232,y,1.66),.018,.146,'metal')
		for j in 4:
			b.ball(p,Vector3(-1.182+j*.066,y,1.681),Vector3.ONE*.016,'steel')
	b.box(p,Vector3(-.689,1.062,1.635),Vector3(.111,1.674,.034),'wood',Vector3(0,0,-.572))
	b.box(p,Vector3(-.69,2.116,1.575),Vector3(1.326,.115,.133),'wood')
	b.ball(p,Vector3(-.69,2.177,1.585),Vector3(1.229,.049,.107),"snow")
	b.box(p,Vector3(-.211,.972,1.644),Vector3(.268,.063,.045),'metal')
	b.box(p,Vector3(-.147,.904,1.676),Vector3(.059,.068,.035),'steel')
	b.beam(p,Vector3(-.287,1.062,1.694),Vector3(-.287,1.195,1.694),.014,'metal')
	for y in [1.062,1.195]:
		b.beam(p,Vector3(-.287,y,1.612),Vector3(-.287,y,1.694),.013,'metal')
	var pane := enamel("383f3d",.28,.42)
	b.box(p,Vector3(.919,1.63,1.55),Vector3(.952,.54,.037),pane)
	for j in [-1,1]:
		b.box(p,Vector3(.919+.498*j,1.63,1.562),Vector3(.077,.667,.107),'wood')
		b.box(p,Vector3(.919,1.63+.29*j,1.593),Vector3(1.096,.072,.118),'plank')
		b.ball(p,Vector3(.919,1.673+.291*j,1.627),Vector3(1.115,.067,.124),'snow')
	b.box(p,Vector3(.92,1.63,1.574),Vector3(.033,.538,.032),'wood')
	for i in range(-4,5):
		b.box(p,Vector3(i*.48,2.394,0),Vector3(.106,.117,3.613),'wood',Vector3(roof_angle,0,0))
	for i in range(-4,5):
		var z := i*.428
		b.box(p,Vector3(0,2.476+z*.164,z),Vector3(4.499,.045,.434),'dark',Vector3(roof_angle,0,0))
	var roof: StandardMaterial3D = b.mat('metal').duplicate()
	roof.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch(p,roof,273,3,Vector2(4.55,3.76),func(u,v):
		var z: float = (v-.5)*3.76
		return Vector3((u-.5)*4.55,2.522+.164*z+.021*cos(TAU*39*u),z)
	)
	var snow: StandardMaterial3D = b.mat("snow").duplicate()
	snow.cull_mode = BaseMaterial3D.CULL_DISABLED
	patch(p,snow,88,68,Vector2(4.55,3.76),func(u,v):
		var x: float = (u-.5)*4.56
		var z: float = (v-.5)*3.773
		var wave: float = sin(x*4.4+sin(z*14.)*.5)+.57*cos(x*23-z*15)+.15*sin(x*44+z*4)
		var border := minf(2.28-abs(x),1.886-abs(z))
		var y: float = 2.485+.164*z+.202*pow(smoothstep(0,.19,maxf(0,border)),.36)
		var offset: float = .017*wave+.004*sin(63*x-z)
		return Vector3(x+offset*(v-.5),y+offset,z-offset)
	)
	barrel(p)
	woodpile(p)


func barrel(shed_node: Node3D):
	var drum := group(shed_node,"Drum",Vector3(1.073,-.074,1.977))
	var blue: StandardMaterial3D = b.mat('metal').duplicate()
	blue.albedo_color = Color(.79,1.15,1.36)
	b.cyl(drum,Vector3(0,.447,0),.307,.894,blue,Vector3.ZERO,52)
	for y in [.012,.291,.591,.888]:
		ring(drum,y,.308,.011,b.mat("metal"))
	b.cyl(drum,Vector3(0,.901,0),.32,.044,"snow",Vector3.ZERO,52)
	b.ball(drum,Vector3(0,.909,0),Vector3(.649,.158,.646),'snow')
	b.solid(drum,Vector3(0,.46,0),Vector3(.626,.925,.626))


func woodpile(shed_node: Node3D):
	var pile := group(shed_node,"Woodpile",Vector3(-2.446,0,.104))
	b.solid(pile,Vector3(0,.545,0),Vector3(.857,1.218,2.788))
	for j in [-1,1]:
		b.box(pile,Vector3(0,.528,1.362*j),Vector3(.146,1.257,.137),'wood')
		b.box(pile,Vector3(.244*j,.031,0),Vector3(.098,.07,2.837),'dark')
	for i in 7:
		for j in range(16-i%2):
			var z := .156*(j-7.5+.5*(i%2))
			var x := rng.randf_range(-.054,.044)
			var y := .135+i*.134+rng.randf_range(-.006,.006)
			var radius := rng.randf_range(.067,.084)
			var length := rng.randf_range(.325,.427)
			var tilt := Vector3(rng.randf(),rng.randf_range(-.038,.036),PI/2)
			b.cyl(pile,Vector3(x,y,z),radius,length*2,"dark",tilt,11)
			var end := Vector3(x,y,z)+Basis.from_euler(tilt)*Vector3.UP*length
			b.cyl(pile,end,radius-.006,.004,"wood",tilt,11)
			if i==6:
				b.ball(pile,Vector3(x,1.009,z),Vector3(.828,.153,.245),"snow")
	b.ball(pile,Vector3(.009,1.069,0),Vector3(.81,.184,2.582),"snow")


# Small radial occlusion on the resting surface. Hidden while carrying.
func contact(parent: Node3D, width: float, depth: float) -> MeshInstance3D:
	var texture := GradientTexture2D.new()
	texture.width = 64
	texture.height = 64
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0,.36,.53,.73,1])
	texture.gradient.colors = PackedColorArray([
		Color(0,0,0,.7),Color(0,0,0,.58),Color(0,0,0,.29),Color(0,0,0,.085),Color(0,0,0,0)
	])
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1,.5)
	var shade := StandardMaterial3D.new()
	shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shade.albedo_texture = texture
	var quad := PlaneMesh.new()
	quad.size = Vector2(width,depth)
	quad.material = shade
	var mesh := MeshInstance3D.new()
	parent.add_child(mesh)
	mesh.name = "Contact"
	mesh.mesh = quad
	mesh.position = Vector3.UP*.004
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh
