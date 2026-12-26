extends Node3D
## Mixed winter grove. All trees are grown in local metres. The same geometry
## can be reused by many stands, with different sizes, tints and orientations.

var rng := RandomNumberGenerator.new()
var brush := Limbs.new()
var bark: StandardMaterial3D
var sprig: StandardMaterial3D
var far_sprig: StandardMaterial3D
var matte: StandardMaterial3D
const UP := Vector3.UP
const WOOD := Color("534941")

class Limbs:
	var xyz := PackedVector3Array()
	var normal := PackedVector3Array()
	var uv := PackedVector2Array()
	var colors := PackedColorArray()
	var idx := PackedInt32Array()
	var tangents := PackedFloat32Array()

	func finish(material: Material) -> ArrayMesh:
		var data := []
		data.resize(Mesh.ARRAY_MAX)
		data[Mesh.ARRAY_VERTEX] = xyz
		data[Mesh.ARRAY_NORMAL] = normal
		data[Mesh.ARRAY_COLOR] = colors
		data[Mesh.ARRAY_TEX_UV] = uv
		if not tangents.is_empty():
			data[Mesh.ARRAY_TANGENT] = tangents
		data[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data)
		m.surface_set_material(0, material)
		return m

	func panel(p: Vector3, q: Vector3, l: Vector3, r: Vector3, tint: Color):
		var n := xyz.size()
		var up := (q-p).cross(l).normalized()
		xyz.append_array(PackedVector3Array([p-l,p+l,q-r,q+r]))
		normal.append_array(PackedVector3Array([up,up,up,up]))
		colors.append_array(PackedColorArray([tint,tint,tint,tint]))
		uv.append_array(PackedVector2Array([Vector2.ZERO, Vector2.DOWN, Vector2.RIGHT, Vector2.ONE]))
		idx.append_array(PackedInt32Array([n,n+1,n+2,n+2,n+1,n+3]))

	# Oriented triangles for round branches. Repeat the last ring on the
	# bark only, so the texture can wrap without an interpolation seam.
	func stem(p: Vector3, q: Vector3, thick: float, taper: float, color: Color, sides := 3, v := -1.0, end_color := Color.BLACK):
		var n := xyz.size()
		var along := (q-p).normalized()
		var x := Vector3.FORWARD.cross(along)
		if x.length_squared() < .000001:
			x = Vector3.RIGHT.cross(along)
		x = x.normalized()
		var z := along.cross(x)
		var mapped := v >= 0
		if end_color == Color.BLACK:
			end_color = color
		var span := p.distance_to(q)
		for i in sides+int(mapped):
			var u := float(i)/sides
			var out := cos(TAU*u)*x + sin(TAU*u)*z
			xyz.append(p+thick*out)
			xyz.append(q+taper*out)
			normal.append(out)
			normal.append(out)
			colors.append(color)
			colors.append(end_color)
			uv.append(Vector2(u,v))
			uv.append(Vector2(u,v + span*.68))
			if mapped:
				var t := along.cross(out)
				for k in 2:
					tangents.append(t.x)
					tangents.append(t.y)
					tangents.append(t.z)
					tangents.append(1.)
			if i < sides:
				var a := n+i*2
				var c := n+(i+1)%(sides+int(mapped))*2
				idx.append(a)
				idx.append(a+1)
				idx.append(c)
				idx.append(c)
				idx.append(a+1)
				idx.append(c+1)

func dice(low: float, high: float) -> float:
	return rng.randf_range(low,high)

func radial(angle: float) -> Vector3:
	return Vector3(cos(angle),0,sin(angle))

func scatter() -> Vector3:
	return Vector3(dice(-1,1),dice(-1,1),dice(-1,1))

func mount(group_name: String, mesh: Mesh, at := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.name = group_name
	part.mesh = mesh
	part.position = at
	if not shadows:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return part

func batch(mesh: Mesh, points: Array, shadows := false):
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = points.size()
	for i in points.size():
		var height: float = points[i].y
		var base: Vector3 = points[i]
		base.y = -.21
		var width := height*dice(.76,1.28)
		var axes := Basis(UP,dice(0,TAU)).scaled(Vector3(width,height,width))
		mm.set_instance_transform(i, Transform3D(axes, base))
		var value := dice(.8,1.1)
		mm.set_instance_color(i,Color(value,value,value))
	var node := MultiMeshInstance3D.new()
	node.multimesh = mm
	if not shadows:
		node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(node)

# Leading shoots rise first, then arch out, then thin secondary shoots hang down.
func offshoot(p: Vector3, heading: Vector3, radius: float, length: float, order: int, droop: float):
	var steps := 3 + order*2
	var dir := heading.normalized()
	var r := radius
	var side := 1.
	var tone := WOOD * dice(.82,1.18)
	for j in steps:
		var t := float(j+1)/steps
		dir = (dir + scatter() * (.35-order*.066) - UP*droop/steps).normalized()
		var q := p+dir*(length/steps*dice(.78,1.22))
		var tip := lerpf(radius, .007 if order else .003, t)
		brush.stem(p-(q-p)*.08,q,r,tip,tone,5 if order==2 else 3)
		if order and j > 0:
			var fork := dir.rotated(UP,side*dice(.36,1.26)) + UP*dice(-.38,.42)
			var stretch := length*dice(.31,.77)*(1.-.56*t)
			offshoot(q,fork,maxf(.008,r*.74),stretch,order-1,dice(.32,1.19))
			side = -side
		elif order == 0 and j == 1:
			var twig := (dir + scatter()*.8).normalized()
			brush.stem(q,q+twig*length*.48,r*.8,.0029,tone)
		p = q
		r = tip

func birch_model(full: bool) -> Array:
	var trunk := Limbs.new()
	brush = Limbs.new()
	var p := Vector3.ZERO
	var axis := radial(dice(0,TAU))*dice(.03,.13)
	var a := dice(0,TAU)
	var segments := 26
	var v := dice(0,1)
	var radius := .20
	for i in segments:
		var t := float(i+1)/segments
		var q := p + (UP+axis+scatter()*(.049+t*.208))*.46
		var tip := .159*pow(1.-t,.79)+.004
		var root_hue := Color(.38,.37,.35)
		var top_hue := Color(.81,.8,.785)
		var start := root_hue.lerp(top_hue,clampf(i*.49,0,1))
		var end := root_hue.lerp(top_hue,clampf((i+1)*.49,0,1))
		trunk.stem(p-UP*.027,q,radius,tip,start,12 if full else 6,v,end)
		v += (q.y-p.y)*.68
		p = q
		radius = tip
		a += dice(1.7,2.85)
		if i<4:
			continue
		var reach := dice(2.7,4.6)*(1.-t*.72)
		var stretch := radial(a) + UP*dice(.44,1.42+t)
		if p.y<3.7:
			stretch += UP*1.08
		var thickness := dice(.026,.054)*(1.-t*.57)
		offshoot(p,stretch,thickness,reach,2 if full else 1,dice(.26,.78))
		if i%2 == 0 and full:
			offshoot(p,radial(a+PI)+UP*.45,.013,dice(.38,1.78),1,.86)
		if i==6:
			# A second thinner leader breaks the silhouette of the crown.
			var leader := p
			for k in 12:
				var end_p := leader+(UP+radial(a)*.38+scatter()*.12)*.59
				var w := .075-k*.0058
				trunk.stem(leader-UP*.04,end_p,w,w-.0058,Color(.77,.74,.72),7,k*.43)
				leader = end_p
				if k>1:
					offshoot(end_p,radial(a+k*2.35)+UP*dice(.46,1.28),w*.56,dice(1.,2.8),2 if full else 1,.68)
	return [trunk.finish(bark), brush.finish(matte)]

func fir(origin: Vector3, height: float):
	brush = Limbs.new()
	var needles := Limbs.new()
	brush.stem(origin,origin+UP*height,height*.024,.005,WOOD,9)
	var a := 0.
	for i in 12:
		var t := (i+.65)/12.
		var level := origin + UP*height*t
		for j in 6:
			a += dice(.84,1.25)
			var span := ((1.-t)*.32+.04)*height*dice(.79,1.2)
			var branch := radial(a)
			var across := branch.cross(UP)
			var p := level
			for k in 4:
				var q := p+(branch+UP*((k-2.)*.19+t*.64)+scatter()*.1)*span*.25
				brush.stem(p,q,.009,.006,WOOD)
				for side: int in [-1,1]:
					var tip := (branch + across*side*dice(.37,1.09) + UP*dice(-.68,.37)).normalized()
					var len := (.095+.34*span)*dice(.76,1.18)
					var w := tip.cross(UP)*len*.27
					var tint := Color(.66,.65,.6).lerp(Color.WHITE,t*dice(.62,1.2))
					needles.panel(q,q+tip*len,w,w,tint)
					needles.panel(q,q+tip*len,UP*len*.22,UP*len*.22,tint)
					if rng.randf() < .22:
						var s := q+UP*.024
						brush.stem(s,s+tip*len*.67,.016,.005,Color("d9dcdc"),5)
				p = q
	mount("Spruce",brush.finish(matte))
	mount("Needles",needles.finish(sprig))

# Small angular sweeps of foliage at individual branch heights, not solid cones.
func pine_model(detailed: bool) -> ArrayMesh:
	brush = Limbs.new()

	var a := dice(0,TAU)
	var count := 95 if detailed else 39
	for j in count:
		a += dice(1.97,2.6)
		var t := float(j)/count
		var r := radial(a)
		var length := (.15*(1.-t)+.01)*dice(.66,1.35)
		var p := UP*(.17+.84*t)
		var dir := r-UP*dice(.23,.82)
		var q := p + dir*length
		var w := r.cross(UP)*(.007+length*.43)
		var c := Color("939995").lerp(Color("e6e9e9"),dice(0.,.68)+t*.13)
		if detailed:
			# Each needle spray twists around a woody branch. A second,
			# crossing shoot preserves volume from above and from the side.
			c = Color(.71,.74,.72).lerp(Color.WHITE, t*.6+dice(0,.29))
			var v := w.rotated(r,dice(-1.,1.))
			var tip := p + dir*length*1.19
			brush.panel(p,tip,v,v,c)
			brush.panel(p,tip,UP*w.length()*.9,UP*w.length()*.9,c)
		else:
			var blade := UP.rotated(r,sin(a*6.)*.82)*(.028+length*.53)
			brush.panel(p-UP*.031,q-UP*.027,blade,blade*.81,c)
	return brush.finish(sprig if detailed else far_sprig)

func tuft(origin: Vector3, height: float, count: int, cattails: bool):
	for i in count:
		var r := radial(dice(0, TAU))
		var p := origin+r*height*dice(.0,.37)
		var d := r*dice(.03,.75)
		var h := height*dice(.42,1.12)
		var c := Color("755d48").lerp(Color("ac926e"),dice(0,1))
		for k in 3:
			var q := p + (UP+d*(k+.6)*.68)*h/3.
			var w := r.cross(UP)*(.004+h*.006)
			brush.panel(p,q,w,w*.81,c)
			brush.panel(p,q,r*.005,r*.003,c)
			p = q
		if cattails and i % 4 == 0:
			brush.stem(p,p+(UP+d*.8)*.16,.016,.013,Color("584437"),5)
		elif not cattails and i % 7 == 0:
			for j in 4:
				var q := p + radial(j*1.26)*.036 + UP*dice(.013,.029)
				brush.stem(p,q,.0019,.0015,c)
				brush.stem(q,q+UP*.012,.008,.006,Color("543e32"))

func grass():
	brush = Limbs.new()
	for i in 32:
		var p := Vector3(dice(-27,27),-.15,dice(-36,-32))
		if absf(p.x) < 3.: continue
		tuft(p,dice(.52,1.2),13,true)
	for i in 34:
		var side := 1. if i%2 else -1.
		var p := Vector3(side*dice(8.7,10.),-.055,dice(-30,0))
		tuft(p,dice(.33,.86),9,false)
	for p in [Vector3(-3.86,0,-13.7),Vector3(-4.89,0,-14.53),Vector3(.32,0,-16.1),Vector3(1.7,0,-9.6),Vector3(5.3,0,-13.32),Vector3(-6.43,0,-7.76),Vector3(-4.7,0,-4.24),Vector3(2.2,0,-1.34),Vector3(-1.9,0,-.65),Vector3(-8.,0,-23.9),Vector3(7.4,0,-21.45)]:
		for j in 3:
			tuft(p+radial(j*2.15)*dice(.06,.3)-UP*.036,dice(.31,.62),8,false)
	mount("Bent grass and reeds",brush.finish(matte),Vector3.ZERO,false)

func pine_stand(points):
	batch(pine_model(false),points)
	brush = Limbs.new()
	brush.stem(Vector3.ZERO,UP*1.01,.012,.002,Color("3b403b"),4)
	batch(brush.finish(matte),points)

func distant_bank(b):
	var points := []
	for i in 396:
		var x := -164. + float(i)*.83+dice(-.41,.41)
		var z := -131. + sin(x*.05)*9 + sin(x*.122)*4
		var h := dice(6.7,13.4) + sin(x*.21)
		points.append(Vector3(x,h,z+dice(-7,1)))
	pine_stand(points)
	# Tangled dark brush along the far bank hides bare lower trunks.
	brush = Limbs.new()
	for i in 240:
		var x := float(i)*1.5-180.
		var p := Vector3(x,-.3,-131.+sin(x*.05)*9+sin(x*.122)*4+dice(-2.,1.))
		brush.panel(p,p+UP*dice(2.4,5.9),Vector3.RIGHT*2.,Vector3.RIGHT*.63,Color("8e9593").lerp(Color("acb1ae"),dice(0,1)))
	mount("Far bank brush",brush.finish(far_sprig),Vector3.ZERO,false)
	# More distant trees break the skyline and separate the shore in the fog.
	points.clear()
	for i in 108:
		var x := dice(-176,176)
		points.append(Vector3(x,dice(10,17)+2.*sin(x*.07),dice(-174,-149)))
	pine_stand(points)
	b.box(self,Vector3(0,-.42,-164),Vector3(380,.64,82),"snow")
	for layer in 2:
		points.clear()
		for i in 111:
			var a := lerpf(-2.87,2.87,float(i)/110.)
			var p := Vector3(sin(a),0,cos(a))*dice(53.+layer*18.,74.+layer*19.)
			if p.z < -33.:
				p.x = signf(p.x)*(46.+layer*21.+dice(-6.,6.))
				p.z = dice(-135.,-32.)
			points.append(Vector3(p.x,dice(6.,13.),p.z))
		pine_stand(points)
	# Snow on the lake is wind-scoured, with smooth, streaked, darker patches.
	var ice: StandardMaterial3D = b.mat("snow").duplicate()
	ice.albedo_color *= Color("cdd2d3")
	ice.roughness = .77
	ice.uv1_scale = Vector3(.052,.13,.087)
	b.box(self,Vector3(0,-.36,-97),Vector3(420,.48,128),ice)

func roofs(b):
	for p in [Vector3(-23,0,-10),Vector3(20,0,-12),Vector3(-12,0,23),Vector3(14,0,27)]:
		var yard := Node3D.new()
		yard.position = p
		yard.rotation.y = dice(-.25,.25) + PI*.5*rng.randi_range(0,2)
		add_child(yard)
		var tint := "dark" if rng.randf() > .5 else "plank"
		for i in 17:
			b.box(yard,Vector3(0,i*.16,0),Vector3(8.,.157,6.),tint)
		for j in 13:
			b.box(yard,Vector3(0,2.73+j*.16,0),Vector3((13-j)*.614,.158,6.),tint)
		for sign_x: int in [-1,1]:
			var tilt := Vector3(0,0,-sign_x*.493)
			b.box(yard,Vector3(sign_x*2.21,3.55,0),Vector3(5.11,.16,7.),"dark",tilt)
			b.box(yard,Vector3(sign_x*2.24,3.66,0),Vector3(5.12,.154,7.01),"snow",tilt)
			for sign_z: int in [-1,1]:
				var ctr := Vector3(sign_x*1.86,1.54,sign_z*3.03)
				b.box(yard,ctr,Vector3(1.44,1.45,.09),"trim")
				b.box(yard,ctr+Vector3.BACK*sign_z*.04,Vector3(1.24,1.22,.08),Color("404544"))
				b.box(yard,ctr+Vector3.BACK*sign_z*.1,Vector3(.06,1.22,.04),"trim")
		b.box(yard,Vector3(1.,4.47,-1.),Vector3(.4,2.,.43),"brick")
		b.box(yard,Vector3(1.,5.46,-1.),Vector3(.52,.19,.52),"dark")

func paint() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.vertex_color_is_srgb = true
	m.vertex_color_use_as_albedo = true
	m.roughness = .94
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func build(b):
	rng.seed = 190234
	matte = paint()
	bark = paint()
	bark.albedo_texture = preload("res://assets/birch.png")
	bark.normal_enabled = true
	bark.normal_texture = preload("res://assets/birch_n.png")
	bark.normal_scale = .68
	sprig = paint()
	sprig.albedo_texture = preload("res://assets/sprig.png")
	sprig.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	sprig.alpha_scissor_threshold = .34
	sprig.alpha_antialiasing_mode = BaseMaterial3D.ALPHA_ANTIALIASING_ALPHA_TO_COVERAGE
	far_sprig = sprig.duplicate()
	far_sprig.alpha_scissor_threshold = .21
	far_sprig.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var near := [Vector3(5.1,1.22,-13.2),Vector3(-6.7,.98,-8.),Vector3(3.43,.94,-27.9),Vector3(-1.95,1.04,-26.4),Vector3(-8.67,1.22,-25.9)]
	for i in 2:
		var meshes := birch_model(true)
		var row := []
		for j in range(i,near.size(),2):
			var p: Vector3 = near[j]
			row.append(p)
			b.solid(self,Vector3(p.x,1.,p.z),Vector3(.31*p.y,2.4,.31*p.y))
		var seed_cache := rng.state
		batch(meshes[0],row,true)
		rng.state = seed_cache
		batch(meshes[1],row)
	var offsite := []
	for i in 20:
		var side := 1. if i%2 else -1.
		var p := Vector3(dice(11.,18.)*side,dice(.59,1.5),dice(-30.,7.))
		if i<8:
			p.x = dice(-20.,20.)
			p.z = dice(9.,19.)
		offsite.append(p)
	var pair := birch_model(false)
	var sync := rng.state
	batch(pair[0],offsite)
	rng.state = sync
	batch(pair[1],offsite)
	fir(Vector3(.05,-.012,-15.3),1.57)
	b.solid(self,Vector3(.05,.46,-15.3),Vector3(.4,1.,.4))
	var medium := []
	for i in 38:
		var side := 1. if i%2 else -1.
		medium.append(Vector3(side*dice(11.,42.),dice(4.,14.),dice(-30.,36.)))
	batch(pine_model(true),medium)
	brush = Limbs.new()
	brush.stem(Vector3.ZERO,UP,.014,.002,WOOD,6)
	batch(brush.finish(matte),medium)
	grass()
	distant_bank(b)
	roofs(b)
