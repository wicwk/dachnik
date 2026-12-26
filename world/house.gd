extends Node3D
## The house is built in metres. Only the door, switches and lamps are dynamic.

const FRONT := -16.6
const FLOOR_Y := 0.51
const CEILING := 3.08
const IRON := Color("352f29")
const BRASS := Color("8c724c")
const LINEN := Color("c9bfa9")

var b
var door: StaticBody3D
var switches: Array[StaticBody3D] = []
var lights: Array[OmniLight3D] = []
var bulbs: Array[StandardMaterial3D] = []
var rng := RandomNumberGenerator.new()
var lace: StandardMaterial3D
var snow_cap: StandardMaterial3D
var pack: StandardMaterial3D
var roof_noise := FastNoiseLite.new()

var finishes := {}
var patina := Shader.new()

# Static diffuse occlusion is fitted to the room, window and eaves. It also
# works with the Compatibility renderer, where SSAO is unavailable.
const TIMBER_SHADER := """
shader_type spatial;
uniform sampler2D grain : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D rough : filter_linear_mipmap, repeat_enable;
uniform vec4 glaze : source_color = vec4(0.0);
uniform bool lining = false;
uniform bool siding = false;
varying vec3 p;
varying vec3 n;
void vertex() {
	p = (MODEL_MATRIX * vec4(VERTEX, 1.)).xyz;
	n = abs(MODEL_NORMAL_MATRIX * NORMAL);
}
float near_box(vec2 d, vec2 extent, float penumbra) {
	return 1. - smoothstep(0.,penumbra,length(max(abs(d)-extent,vec2(0.))));
}
void fragment() {
	vec3 wood = texture(grain, UV).rgb;
	vec3 albedo = wood;
	float ao = 1.;
	if(lining){
		vec2 uv = vec2(p.x*n.z+p.z*n.x,p.y);
		vec2 wt = fract(uv*vec2(7.5,4.0))*2.-1.;
		float stripe = abs(sin(uv.x*23.56));
		float flower = 1.-smoothstep(.05,.1,abs(length(wt)+cos(atan(wt.y,wt.x)*6.)*.11-.49));
		albedo = vec3(.81,.758,.641)*(.78+wood.r*.26+stripe*.051-flower*.076);
	}
	if(p.z < -16.636 && p.z > -22.54 && abs(p.x+4.05)<3.452 && p.y<3.115){
		// Attenuate away from the daylight openings, then shade the edges.
		vec3 d = vec3(3.41,1.28,2.9)-abs(p-vec3(-4.05,1.795,-19.6))+n;
		vec2 dist = (p.xz+vec2(5.48,16.76))*vec2(.73,.58);
		float light = max(1.-smoothstep(0.,1.62,length(dist)),
			.72*(1.-smoothstep(.0,1.66,length(p.xz+vec2(2.24,16.77)))));
		ao *= .557+light*.31;
		ao *= .67+.33*smoothstep(.0,.48,min(d.x,min(d.y,d.z)));
		if(p.y<.556){
			ao *= 1.-.55*near_box(p.xz+vec2(6.552,20.56),vec2(.47,.414),.52);
			ao *= 1.-.38*near_box(p.xz+vec2(3.17,21.64),vec2(.79,.48),.52);
			ao *= 1.-.31*near_box(p.xz+vec2(3.92,17.1),vec2(.07,.53),.26);
		}
		if(p.y<1.304 && p.y>1.253 && p.z>-17.){
			ao *= 1.-.56*(1.-smoothstep(.078,.181,length(p.xz+vec2(5.02,16.779))));
		}
		if(lining){
			ao *= .68+.32*smoothstep(1.37,1.55,p.y);
			ao *= 1.-.28*near_box(p.xy+vec2(5.48,-2.03),vec2(.986,.85),.18)*step(-17.,p.z);
		}
	} else {
		ao *= .74+.26*smoothstep(.01,.38,p.y);
		if(siding) {
			ao *= .62+.38*smoothstep(.0,.024,mod(p.y,.15));
			ao *= .97-.29*smoothstep(2.59,3.05,p.y);
		}
		if(p.z> -16.7 && p.z< -14.1 && p.y<3.12){
			float porch = near_box(p.xz+vec2(2.14,15.998),vec2(1.14,.656),.77);
			ao *= 1.-porch*(.26+.26*smoothstep(2.1,3.06,p.y));
			if(p.y<.55){
				ao *= 1.-.42*near_box(vec2(abs(p.x+2.195)-1.285,p.z+15.065),vec2(.092),.335);
				float lip = -14.575-.375*step(.23,p.y);
				ao *= 1.-.41*(1.-smoothstep(0.,.16,abs(p.z-lip)))*step(.89,n.y);
			}
			if(siding){
				ao *= 1.-.24*near_box(p.xy+vec2(5.48,-2.03),vec2(.98,.85),.16);
			}
		}
	}
	if(glaze.a>.5){
		vec3 daylight = normalize(mat3(VIEW_MATRIX)*vec3(-.42,.51,1.));
		float broad = max(0.,dot(daylight,NORMAL));
		float spot = pow(max(dot(normalize(daylight+VIEW),NORMAL),0.),10.);
		float reflected = pow(1.-clamp(dot(NORMAL,VIEW),0.,1.),4.);
		albedo = glaze.rgb*(.72+.57*broad+.29*wood.r)+vec3(.195*spot+.099*reflected);
		ao = mix(ao,1.,.51);
	}
	ALBEDO = albedo*COLOR.rgb*ao;
	ROUGHNESS = texture(rough, UV).r;
	SPECULAR = .14;
	NORMAL_MAP = texture(relief, UV).rgb;
	NORMAL_MAP_DEPTH = (lining || glaze.a>.5) ? .045 : .57;
}
"""

func _panel(parent, p: Vector3, size: Vector3, finish, rot := Vector3.ZERO):
	b.box(parent, p, size, finishes.get(finish, finish), rot)

func _materials():
	patina.code = TIMBER_SHADER
	for key in ["paint","plank","trim","dark","wood","brick",LINEN]:
		var mat := ShaderMaterial.new()
		mat.shader = patina
		var m: StandardMaterial3D = b.mat("plank" if key is Color else key)
		mat.set_shader_parameter("grain", m.albedo_texture)
		mat.set_shader_parameter("rough", m.roughness_texture)
		mat.set_shader_parameter("relief", m.normal_texture)
		mat.set_shader_parameter("lining", key is Color)
		mat.set_shader_parameter("siding", key is String and key == "paint")
		finishes[key] = mat

func _glaze(color:Color) -> ShaderMaterial:
	if not finishes.has(color):
		var mat: ShaderMaterial = finishes["plank"].duplicate()
		mat.set_shader_parameter("glaze",color)
		finishes[color] = mat
	return finishes[color]

func build(builder):
	b = builder
	_materials()
	rng.seed = 2858
	roof_noise.frequency = 1.7
	snow_cap = b.mat("snow").duplicate()
	snow_cap.cull_mode = BaseMaterial3D.CULL_DISABLED
	pack = snow_cap.duplicate()
	pack.albedo_color = Color(.83,.82,.795)
	pack.normal_scale = .68
	lace = _make_lace()
	_shell()
	_roofs()
	_window(Vector3(-5.48, 1.27, FRONT), 1.76, 1.52, true)
	_window(Vector3(-1.23, 1.39, FRONT), .68, 1.26)
	_porch()
	_entrance()
	_interior()

func _box(p: Vector3, size: Vector3, m, rot := Vector3.ZERO):
	_panel(self, p, size, m, rot)

func _piece(p: Vector3, size: Vector3, m):
	_box(p, size, m)
	b.solid(self, p, size)

func _frame_node(id: String, p: Vector3, angle := 0.0) -> Node3D:
	var frame := Node3D.new()
	frame.name = id
	add_child(frame)
	frame.position = p
	frame.rotation.y = angle
	return frame

# Vertical span of wall. Front openings cut through both skins.
func _wall(node: Node3D, l: float, r: float, lo: float, hi: float):
	var p := Vector3((l+r)*.5, (lo+hi)*.5, 0)
	var w := r-l
	var h := hi-lo
	_panel(node, p, Vector3(w, h, .16), "dark")
	b.solid(node, p, Vector3(w, h, .222))
	for k in 21:
		var low := maxf(lo, k*.15)
		var high := minf(hi, (k+1)*.15)
		if high-low < .006:
			continue
		var m := "paint" if k >= 3 else "dark"
		var pos := Vector3(p.x, (low+high)*.5, rng.randf_range(.092,.097))
		_panel(node, pos, Vector3(w-.001, high-low-.003,.035), m, Vector3(.078,0,0))
		if w > .34 and k >= 3:
			for x in [l+.092, r-.092]:
				b.cyl(node, Vector3(x, low+.041, .118),.004,.003, IRON,Vector3(PI/2,0,0),6)
	# Yellowed wall covering and narrow tongue-and-groove wainscot.
	if hi > 1.36:
		_lining(node, l,r, maxf(lo,1.36),hi)
	if lo < 1.36:
		var height := minf(hi,1.36)-lo
		var n := ceili(w/.126)
		for i in n:
			_panel(node,Vector3(l+w*(i+.5)/n, lo+height*.5,-.091),
				Vector3(w/n-.002, height,.025),"wood")
		if hi >= 1.36:
			_panel(node,Vector3(p.x,1.36,-.105),Vector3(w,.044,.035),"dark")
	if lo < .59 and hi >= .59:
		_panel(node,Vector3(p.x,.566,-.106),Vector3(w,.11,.033),"dark")

func _lining(node: Node3D, l: float,r: float,lo: float,hi: float):
	_panel(node,Vector3((l+r)*.5,(lo+hi)*.5,-.09), Vector3(r-l,hi-lo,.023),LINEN)

func _shell():
	var front := _frame_node("Front",Vector3(0,0,FRONT))
	var x := -7.55
	for opening in [[-6.36,-4.60,1.27,2.79],[-2.85,-1.85,0,2.51],[-1.57,-.89,1.39,2.65]]:
		_wall(front,x,opening[0],0,3.15)
		if opening[2] > 0:
			_wall(front,opening[0],opening[1],0,opening[2])
		_wall(front,opening[0],opening[1],opening[3],3.15)
		x = opening[1]
	_wall(front,x,-.55,0,3.15)
	_wall(_frame_node("West",Vector3(-7.55,0,-19.6),-PI/2),-3,3,0,3.15)
	_wall(_frame_node("East",Vector3(-.55,0,-19.6),PI/2),-3,3,0,3.15)
	_wall(_frame_node("North",Vector3(-4.05,0,-22.6),PI),-3.5,3.5,0,3.15)
	for ax in [-7.55,-.55]:
		for az in [FRONT,-22.6]:
			_box(Vector3(ax,1.59,az),Vector3(.269,3.19,.269),"plank")
	_box(Vector3(-4.05,.427,-19.6),Vector3(6.97,.116,6.03),"dark")
	b.solid(self,Vector3(-4.05,.252,-19.6),Vector3(6.97,.516,6.03))
	for i in 45:
		_box(Vector3(-7.47+i*.155,.4975,-19.6),Vector3(.153,.025,6),"wood")
	_box(Vector3(-4.05,CEILING+.05,-19.6),Vector3(7,.1,6),"plank")
	for i in 6:
		_box(Vector3(-4.05,CEILING-.06,-17.1-i),Vector3(7,.122,.112),"dark")
	# The vestibule opens west, leaving a continuous floor.
	for interval in [[-19.92,-19.03],[-17.69,-16.70]]:
		_piece(Vector3(-3.92,1.805,(interval[0]+interval[1])*.5),Vector3(.12,2.59,interval[1]-interval[0]),"wood")
	_piece(Vector3(-3.92,2.84,-18.36),Vector3(.12,.48,1.34),"wood")
	_piece(Vector3(-2.27,1.8,-19.87),Vector3(3.21,2.6,.12),"wood")
	for z in [-17.667,-19.052]:
		_box(Vector3(-3.92,1.56,z),Vector3(.176,2.12,.096),"dark")
	_box(Vector3(-3.92,2.64,-18.36),Vector3(.176,.13,1.48),"dark")

# Grid used for the undulating snow sheets and hanging fabric.
func _sheet(node: Node3D, u_steps: int, v_steps: int, points: PackedVector3Array,
		mat: Material, flip := false, uv_scale := Vector2.ONE):
	var indices := PackedInt32Array()
	var uvs := PackedVector2Array()
	var normals := PackedVector3Array()
	var tangents := PackedFloat32Array()
	var row := u_steps+1
	for j in v_steps+1:
		for i in u_steps+1:
			var a := j*row+i
			var du := points[a+int(i<u_steps)]-points[a-int(i>0)]
			var dv := points[a+row*int(j<v_steps)]-points[a-row*int(j>0)]
			normals.append((du.cross(dv) if flip else dv.cross(du)).normalized())
			var tangent := du.normalized()
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,1 if flip else -1]))
			uvs.append(Vector2(float(i)/u_steps,float(j)/v_steps)*uv_scale)
			if i < u_steps and j < v_steps:
				if flip:
					indices.append_array(PackedInt32Array([a,a+row,a+1,a+1,a+row,a+row+1]))
				else:
					indices.append_array(PackedInt32Array([a,a+1,a+row,a+1,a+row+1,a+row]))
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = points
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = normals
	arr[Mesh.ARRAY_TANGENT] = tangents
	arr[Mesh.ARRAY_INDEX] = indices
	var surface := ArrayMesh.new()
	surface.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr)
	var mesh := MeshInstance3D.new()
	mesh.mesh = surface
	mesh.material_override = mat
	node.add_child(mesh)

func _slope(frame: Node3D, w: float, depth: float, rise: float, side: int):
	var angle := atan(rise/depth)*side
	var dist := sqrt(depth*depth+rise*rise)
	var center := Vector3(0,-rise*.5,depth*.5*side)
	_panel(frame,center,Vector3(w,.112,dist),"dark",Vector3(angle,0,0))
	var n := ceili(w/.335)
	for i in n+1:
		_panel(frame,center+Vector3(w*(float(i)/n-.5),.067,0),
			Vector3(.022,.048,dist),"metal",Vector3(angle,0,0))
	for dx in [-1,1]:
		_panel(frame,center+Vector3(dx*w*.5,-.033,0),Vector3(.068,.206,dist+.07),"plank",Vector3(angle,0,0))
	_panel(frame,Vector3(0,-rise-.08,side*depth),Vector3(w,.164,.073),"plank")
	var points := PackedVector3Array()
	var cols := ceili(w*12)
	var rows := ceili(depth*12)
	for j in rows+1:
		for i in cols+1:
			var x := (float(i)/cols-.5)*w
			var t := float(j)/rows
			var z := depth*t*side
			var edge := minf(minf(i,cols-i),rows-j)
			var noise_val := roof_noise.get_noise_2d(x+frame.position.x,z+frame.position.z)
			var bulge := .078*(1-smoothstep(0,2,edge))+.025*noise_val
			var thickness := .23+noise_val*.096-.044*smoothstep(0,.35,1-t)
			var drop := .19*pow(1.0-smoothstep(0,2,edge),2)
			if j == rows:
				drop += rng.randf_range(0,.04)
			points.append(Vector3(x+signf(x)*bulge*pow(2*absf(x)/w,8),
				-rise*t+thickness-drop,z+side*(bulge*pow(t,9)-.068*(1-t))))
	_sheet(frame,cols,rows,points,snow_cap,side<0,Vector2(w*.59,dist*.59))

func _roofs():
	var main := _frame_node("Roof",Vector3(-4.05,5.08,-19.6))
	var gable := _frame_node("Dormer", Vector3(-2.35,4.52,-16.68), PI/2)
	for side in [-1,1]:
		_slope(main,7.94,3.54,1.96,side)
		_slope(gable,4.09,1.81,1.407,side)
		# Vertically sawn planks across the two ends of the attic.
		for i in 43:
			var z := (i-21)*.141
			var h := 1.95-absf(z)*1.96/3.54
			_panel(main,Vector3(side*3.5,-1.96+h*.5,z),Vector3(.133,h,.14),"plank")
	for i in 23:
		var z := (i-11)*.143
		var h := 1.46-absf(z)*1.407/1.81
		_panel(gable,Vector3(-1.929,-1.47+h*.5,z),Vector3(.102,h,.142),"plank")
	_panel(gable,Vector3(-1.922,-1.454,0),Vector3(.148,.153,3.49),"dark")
	_box(Vector3(-6.552,4.61,-20.56),Vector3(.408,2.092,.408),"brick")
	_box(Vector3(-6.552,5.61,-20.56),Vector3(.49,.126,.49),"brick")
	b.cyl(self,Vector3(-6.552,5.81,-20.56),.147,.285,"metal")
	b.cyl(self,Vector3(-6.552,5.95,-20.56),.163,.041,"metal")

func _make_lace() -> StandardMaterial3D:
	# Embroidered petals, a stem and a fine diamond net in a repeating weave.
	var tex := Image.create(128,128,false,Image.FORMAT_RGBA8)
	for y in 128:
		for x in 128:
			var v := Vector2(x-64,y-64)/64
			var angle := v.angle()
			var radius := v.length()
			var net := (x+y)%8 == 0 or (x-y)%8 == 0
			var a := .38 if net else .22
			if absf(radius-(.307+.186*cos(6*angle)))<.064 or radius <.08:
				a=.93
			if absf(absf(v.x)-.24*sin(PI*absf(v.y)))<.031:
				a=.91
			if absf(radius-1.0)<.034:
				a=.68
			tex.set_pixel(x,y,Color(.94,.91,.846,a))
	tex.generate_mipmaps()
	var fabric := StandardMaterial3D.new()
	fabric.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fabric.albedo_texture = ImageTexture.create_from_image(tex)
	fabric.cull_mode = BaseMaterial3D.CULL_DISABLED
	fabric.roughness = 1
	return fabric

func _window(p: Vector3, w: float, h: float, main := false):
	var f := _frame_node("Window",p)
	_panel(f,Vector3(0,h/2.,0),Vector3(w,h,.008),"glass")
	b.solid(f,Vector3(0,h/2.,0),Vector3(w,h,.125))
	_panel(f,Vector3(0,-.013,-.024),Vector3(w+.319,.063,.549),"trim")
	for dx in [-1,1]:
		_panel(f,Vector3(dx*(w/2.-.022),h*.5,0),Vector3(.056,h,.226),"trim")
		_panel(f,Vector3(dx*(w/2.+.038),h*.5,0),Vector3(.112,h+.19,.279),"trim")
		_panel(f,Vector3(dx*(w/2.+.094),h*.5,.135),Vector3(.023,h+.19,.041),"plank")
		_panel(f,Vector3(0,h*.5+dx*(h*.5+.02),0),Vector3(w+.203,.106,.279),"trim")
		_panel(f,Vector3(0,h*.5+dx*(h*.5+.073),.134),Vector3(w+.237,.025,.054),"plank")
		for y in [.146,h-.116]:
			b.cyl(f,Vector3(dx*(w/2.-.024),y,.121),.011,.089,"metal")
	_panel(f,Vector3(0,h*.5,0),Vector3(.053,h,.165),"trim")
	_panel(f,Vector3(0,h*.685,0),Vector3(w,.051,.165),"trim")
	_panel(f,Vector3(0,h+.115,.097),Vector3(w+.347,.059,.197),"trim")
	b.ball(f,Vector3(0,h+.159,.117),Vector3(w+.314,.078,.164),"snow")
	for i in 15:
		var pos := Vector3((i-7)*w/15,.023,.163)
		b.ball(f,pos, Vector3(.178,rng.randf_range(.023,.055),.098),"snow")
	b.beam(f,Vector3(-w*.584,h+.101,-.211),Vector3(w*.584,h+.101,-.211),.017,BRASS)
	for dx in [-1,1]:
		var points := PackedVector3Array()
		for j in 17:
			for i in 41:
				var u := i/40.
				var v := j/16.
				var width := .521-.158*sin(2.42*v)
				var x: float = w*dx*(.559-u*width)
				var y := (1.-v)*h+.075-.012*cos(19*u)
				var z := -.2-.036*sin(29*u+v*.481)
				points.append(Vector3(x,y,z))
		_sheet(f,40,16,points,lace,dx<0,Vector2(w*2.35,h*5))
	if main:
		_flowerpot(f)

func _flowerpot(f:Node3D):
	var origin := Vector3(.46,.018,-.179)
	b.cyl(f,origin+Vector3.UP*.018,.132,.034,_glaze(Color("653622")),Vector3.ZERO,32,.14)
	b.cyl(f,origin+Vector3.UP*.1,.099,.206,_glaze(Color("984e30")),Vector3.ZERO,24,.135)
	b.cyl(f,origin+Vector3.UP*.19,.14,.037,_glaze(Color("b86341")),Vector3.ZERO,24)
	b.cyl(f,origin+Vector3.UP*.215,.124,.012,"dark")
	for i in 27:
		var angle := i*2.39
		var d := Vector3(sin(angle),0,cos(angle))
		var dist := rng.randf_range(.08,.184)
		var h := .495-dist+rng.randf_range(-.057,.069)
		var end := origin+d*dist+Vector3.UP*h
		b.beam(f,origin+Vector3.UP*.2,end,.004,Color("424629"))
		var fold := Vector3(-.429,angle,rng.randf_range(-.39,.39))
		var vein := Basis.from_euler(fold)*Vector3(0,0,.065)
		var hue := Color("455733").lightened((i%5)*.021)
		b.ball(f,end,Vector3(.105,.019,.167),_glaze(hue),fold)
		b.beam(f,end-vein+Vector3.UP*.009,end+vein+Vector3.UP*.009,.0013,Color("798453"),5)

func _tread_snow(x:float,y:float,z:float):
	var points := PackedVector3Array()
	var cols := 82
	var rows := 19
	for j in rows+1:
		for i in cols+1:
			var ax := 1.607*(float(i)/cols-.5)
			var az := .352*(float(j)/rows-.5)
			var noise_val := roof_noise.get_noise_2d(8*ax,8*(az+z))
			var edge := smoothstep(.33,.79,absf(ax))
			var h := .046*noise_val+.034*edge-.022-.006*az
			if i==0 or j==0 or i==cols or j==rows:
				h = -.01
			points.append(Vector3(x+ax,y+h,z+az))
	_sheet(self,cols,rows,points,pack,false,Vector2(2.1,.48))

func _porch():
	# Horizontal floor, risers and tread boards are separate to show end grain.
	for i in 3:
		var y := (i+1)*.17
		var d := .375 if i < 2 else 1.65
		var x := -2.35 if i < 2 else -2.195
		var w := 1.64 if i < 2 else 2.81
		var z := -14.2-i*.375-d*.5
		b.solid(self,Vector3(x,y*.5,z),Vector3(w,y,d))
		_box(Vector3(x,y*.5-.022,z),Vector3(w-.079,y-.044,d-.065),"dark")
		var n := 3 if i < 2 else 13
		for k in n:
			var az := z+d*(.5-(k+.5)/n)
			_box(Vector3(x,y-.023,az),Vector3(w,.046,d/n-.003),"plank")
			for dx in [-1,1]:
				b.cyl(self,Vector3(x+dx*(w*.5-.116),y,az),.005,.002,IRON)
		if i<2:
			_tread_snow(x,y,z)
	for i in 20:
		_box(Vector3(-3.522+.14*i,.226,-14.96),Vector3(.138,.476,.051),"plank")
	for x in [-3.48,-.91]:
		_piece(Vector3(x,1.76,-15.065),Vector3(.131,2.52,.131),"plank")
		b.solid(self,Vector3(x,1.016,-15.784),Vector3(.15,1.02,1.45))
		_box(Vector3(x,1.452,-15.78),Vector3(.139,.063,1.46),"plank")
		_box(Vector3(x,.646,-15.78),Vector3(.083,.064,1.46),"dark")
		for i in 9:
			_box(Vector3(x,1.045,-15.208-i*.144),Vector3(.047,.817,.067),"plank")
		_box(Vector3(x,2.919,-15.816),Vector3(.143,.186,1.744),"plank")
		b.ball(self,Vector3(x,1.49,-15.53),Vector3(.116,.033,.856),"snow")
		for y in [.65,1.456,2.88]:
			b.cyl(self,Vector3(x,y,-14.994),.014,.016,"metal",Vector3(PI/2,0,0),6)
	# Faded tea towel on the railing.
	for dx in [-1,1]:
		var x: float = -.91+.078*dx
		_box(Vector3(x,1.296,-15.43),Vector3(.014,.416,.397),Color("958a74"))
		for y in [1.124,1.139,1.179,1.35,1.395,1.408]:
			_box(Vector3(x,y,-15.43),Vector3(.019,.011,.397),Color("763e2e"))
		for i in 32:
			b.cyl(self,Vector3(x,1.08,-15.626+.0124*i),.003,rng.randf_range(.035,.065),LINEN)
	_box(Vector3(-.91,1.503,-15.43),Vector3(.166,.015,.397),Color("958a74"))
	_box(Vector3(-2.2,2.929,-15.068),Vector3(2.952,.153,.176),"plank")
	for i in 16:
		_box(Vector3(-3.566+i*.183,3.019,-15.724),Vector3(.18,.032,1.736),"wood")

func _entrance():
	for x in [-2.897,-1.803]:
		_box(Vector3(x,1.545,FRONT),Vector3(.128,2.067,.259),"plank")
		_box(Vector3(x,1.555,FRONT+.128),Vector3(.088,2.085,.024),"wood")
	_box(Vector3(-2.35,2.568,FRONT),Vector3(1.218,.133,.259),"plank")
	_box(Vector3(-2.35,.51,FRONT),Vector3(1.012,.025,.273),"wood")
	door = StaticBody3D.new()
	add_child(door)
	door.name = "Door"
	door.position = Vector3(-1.899,FLOOR_Y,FRONT-.05)
	b.shape(door,Vector3(-.451,1,0),Vector3(.903,1.955,.062))
	_panel(door,Vector3(-.451,1,0),Vector3(.946,1.973,.038),"dark")
	for i in 7:
		_panel(door,Vector3(-.856+.135*i,1,0),Vector3(.131,1.966,.052),"wood")
		_panel(door,Vector3(-.922+.135*i,1,0),Vector3(.004,1.966,.051),IRON)
	for s in [-1,1]:
		for x in [-.869,-.036]:
			_panel(door,Vector3(x,1,s*.027),Vector3(.106,1.971,.021),"dark")
		for y in [.099,.788,1.903]:
			_panel(door,Vector3(-.451,y,s*.027),Vector3(.732,.133,.022),"dark")
			for x in [-.116,-.782]:
				b.ball(door,Vector3(x,y,s*.038),Vector3(.012,.012,.007),IRON)
		# Latch, spindle and keyhole.
		_panel(door,Vector3(-.86,.989,s*.042),Vector3(.064,.207,.012),"metal")
		b.beam(door,Vector3(-.86,1.01,s*.041),Vector3(-.86,1.01,s*.111),.023,_glaze(BRASS),16)
		b.beam(door,Vector3(-.86,1.01,s*.11),Vector3(-.73,1.01,s*.11),.014,_glaze(BRASS),16,.019)
		b.ball(door,Vector3(-.858,.947,s*.052),Vector3(.015,.031,.013),IRON)
	for y in [.347,1.65]:
		b.cyl(door,Vector3(.02,y,-.041),.016,.139,"metal")
		_panel(door,Vector3(-.106,y,-.044),Vector3(.242,.044,.008),"metal")
	door.rotation.y = 0.
	for i in 2:
		var toggle := StaticBody3D.new()
		toggle.name = "RoomSwitch" if i==0 else "PorchSwitch"
		add_child(toggle)
		toggle.position = Vector3(-3.095-.211*i,1.89,-16.762)
		switches.append(toggle)
		b.shape(toggle, Vector3.ZERO,Vector3(.193,.193,.109))
		b.cyl(toggle,Vector3.ZERO,.082,.059,"wood",Vector3(PI/2,0,0),32)
		b.cyl(toggle,Vector3(0,0,-.035),.066,.051,LINEN if i==0 else IRON,Vector3(PI/2,0,0),32,.059)
		_panel(toggle,Vector3(0,0,-.066),Vector3(.058,.071,.036),Color("e3dac7") if i==0 else Color("534b41"),Vector3(-.188,0,0))
		for y in [-.043,.043]:
			b.ball(toggle,Vector3(0,y,-.062),Vector3(.009,.009,.005),BRASS)
		b.cyl(self,Vector3(toggle.position.x,2.50,-16.718),.007,1.16,IRON)
		for y in [2.216,2.927]:
			b.cyl(self,Vector3(toggle.position.x,y,-16.723),.013,.028,LINEN)
	_lamp(Vector3(-6.092,2.531,-17.548),true)
	_lamp(Vector3(-2.35,2.715,-16.211),false)

func _lamp(p:Vector3,inside:bool):
	var light := OmniLight3D.new()
	light.name = "RoomLight" if inside else "PorchLight"
	add_child(light)
	light.position = p-Vector3.UP*.135
	light.light_color = Color("ffbb65")
	light.light_energy = 1.8 if inside else 1.28
	light.omni_range = 3.91 if inside else 4.78
	light.omni_attenuation = .87
	light.shadow_enabled = true
	light.shadow_bias = .048
	light.shadow_blur = 2.45
	light.visible = false
	lights.append(light)
	var bulb := StandardMaterial3D.new()
	bulb.albedo_color = Color("f6f1dc")
	var frosting := GradientTexture2D.new()
	frosting.fill_from = Vector2(.5,0)
	frosting.fill_to = Vector2(.5,1)
	frosting.gradient = Gradient.new()
	frosting.gradient.offsets = PackedFloat32Array([0.,.26,.62,.84,1.])
	frosting.gradient.colors = PackedColorArray([Color("594e44"), Color("a5a096"),Color.WHITE,Color("dbdacf"), Color("b0a898")])
	bulb.albedo_texture = frosting
	bulb.emission_enabled = true
	bulb.emission = Color("ffdfad")
	bulb.emission_energy_multiplier = 0.0
	bulbs.append(bulb)
	b.ball(self,p,Vector3(.113,.149,.113),bulb)
	b.cyl(self,p+Vector3.UP*.097,.042,.084,"metal")
	b.cyl(self,p+Vector3.UP*.104,.218 if inside else .154,.106,
		_glaze(Color("345246")) if inside else "metal",Vector3.ZERO,32,.047)
	b.cyl(self,p+Vector3.UP*.052,.22 if inside else .158,.009,_glaze(Color("ada48e")),Vector3.ZERO,32)
	b.cyl(self,p+Vector3.UP*.048,.075,.028,"metal",Vector3.ZERO,24,.067)
	b.beam(self,p+Vector3.UP*.145,Vector3(p.x,3.061,p.z),.009,IRON)
	b.cyl(self,Vector3(p.x,3.038,p.z),.063,.043,"metal")

func _interior():
	# Wood-burning stove. The door remains closed and cold.
	var center := Vector3(-6.552,.524,-20.56)
	_box(center,Vector3(1.35,.027,1.53),"steel")
	_piece(center+Vector3.UP*.453,Vector3(.962,.909,.856),"brick")
	_box(center+Vector3.UP*.946,Vector3(1.025,.079,.891),"metal")
	_box(center+Vector3.UP*1.022,Vector3(.86,.08,.834),"brick")
	_piece(center+Vector3.UP*1.815,Vector3(.446,1.56,.441),"brick")
	for y in [.175,.573]:
		_box(center+Vector3(0,y,.442),Vector3(.598,.202 if y<.3 else .398,.058),"metal")
		_box(center+Vector3(0,y,.478),Vector3(.514,.124 if y<.3 else .318,.02),IRON)
		b.beam(self,center+Vector3(.198,y,.48),center+Vector3(.198,y,.59),.022,"metal")
		for i in 9:
			_box(center+Vector3(.041*(i-4),y,.493),Vector3(.014,.062 if y<.3 else .236,.016),"metal")
	# Table, bench and chair at the back wall.
	var table := Vector3(-3.17,FLOOR_Y,-21.733)
	_box(table+Vector3.UP*.735,Vector3(1.773,.073,.883),"wood")
	b.solid(self,table+Vector3.UP*.38,Vector3(1.774,.76,.884))
	for x in [-.733,.733]:
		for z in [-.327,.327]:
			_box(table+Vector3(x,.358,z),Vector3(.084,.715,.084),"dark")
		_box(table+Vector3(x,.216,.732),Vector3(.067,.443,.243),"dark")
	_piece(table+Vector3(0,.433,.732),Vector3(1.66,.07,.309),"plank")
	for i in 3:
		_box(table+Vector3(.531,.79+i*.033,.057),Vector3(.221,.032,.279),
			[Color("653824"),Color("434736"),Color("ae825e")][i],Vector3(0,.152*i,0))
	b.cyl(self,table+Vector3(-.573,.81,.054),.127,.087,LINEN,Vector3.ZERO,32,.184)
	# Boot mat and a row of coat pegs.
	var mat := Vector3(-2.351,.517,-18.323)
	_box(mat,Vector3(1.512,.012,1.249),Color("735341"))
	for i in 25:
		_box(mat+Vector3(0,.007,(i-12)*.049), Vector3(1.512,.003,.017 if i%4==0 else .006),
			LINEN if i%3==0 else IRON)
	_box(Vector3(-.684,2.22,-18.38),Vector3(.077,.143,1.59),"dark")
	for i in 5:
		var hook := Vector3(-.719,2.22,-17.764-.292*i)
		b.beam(self,hook,hook+Vector3(-.103,.057,0),.011,BRASS)
		b.ball(self,hook+Vector3(-.103,.057,0),Vector3.ONE*.042,BRASS)
	# A faded woven strip softens the floor in the living room.
	_box(Vector3(-5.473,.519,-18.977),Vector3(1.986,.016,2.904),Color("784539"))
	for j in 59:
		var shade := [Color("95664a"),Color("463930"),Color("c3976b"),Color("624638")]
		_box(Vector3(-5.473,.529,-20.393+j*.049),Vector3(1.986,.005,.034 if j%5==0 else .016),shade[j%4])
