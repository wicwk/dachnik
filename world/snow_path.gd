extends Node3D
const SURFACE := preload("res://world/snow.gdshader")
var shader := ShaderMaterial.new()

func build(b):
	shader.shader = SURFACE
	var maps := {"crystals":"snow","relief":"snow_normal","rough":"snow_rough","noise_map":"cloud"}
	for key in maps:
		shader.set_shader_parameter(key,b.tex(maps[key]))
	var surface := MeshInstance3D.new()
	var grid := PlaneMesh.new()
	grid.center_offset = Vector3(0,0,-13)
	grid.size = Vector2(26,42)
	grid.subdivide_width = 324
	grid.subdivide_depth = 524
	var data := grid.get_mesh_arrays()
	var colors := PackedColorArray()
	for p in data[Mesh.ARRAY_VERTEX]:
		var shade := 1.
		var q := Vector2(p.x,p.z)
		var dist := minf(absf(10-absf(p.x)),absf(p.z+30))
		dist = minf(dist,maxf(absf(p.z),.88-absf(p.x)))
		var delta := (q-Vector2(-4.05,-19.6)).abs()-Vector2(3.5,3.)
		dist = minf(dist,delta.max(Vector2.ZERO).length())
		delta = (q-Vector2(-2.35,-15.65)).abs()-Vector2(.86,1.45)
		dist = minf(dist,delta.max(Vector2.ZERO).length())
		delta = (q-Vector2(6.08,-24)).abs()-Vector2(2,1.5)
		dist = minf(dist,delta.max(Vector2.ZERO).length())
		dist = minf(dist,q.distance_to(Vector2(5.1,-13.2))-.19)
		dist = minf(dist,q.distance_to(Vector2(-6.7,-8))-.14)
		dist = minf(dist,q.distance_to(Vector2(.05,-15.3))-.25)
		shade -= .36*exp(-maxf(dist,0.)*4.)
		shade -= .22*exp(-q.distance_squared_to(Vector2(2.55,-7.65))*1.65)
		shade -= .25*exp(-q.distance_squared_to(Vector2(.9,-8.5))*3.)
		colors.append(Color(shade,shade,shade))
	data[Mesh.ARRAY_COLOR] = colors
	var packed := ArrayMesh.new()
	packed.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)
	surface.mesh = packed
	surface.material_override = shader
	surface.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(surface)
	for i in [-1,1,0]:
		var field := PlaneMesh.new()
		field.size = Vector2(140,140) if i else Vector2(26,140)
		field.center_offset = Vector3(i*83,-.045,36 if i else 78)
		field.subdivide_width = 88
		field.subdivide_depth = 88
		var m := MeshInstance3D.new()
		m.mesh = field
		m.material_override = shader
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(m)
	var floor_body = b.solid(self,Vector3(0,-.3,-13),Vector3(28,.6,44))
	floor_body.name = "Ground"

# One direction vector in plan for animation, footfalls and the rendering mask.
const AXIS := Vector2(-.1633,-.986576)
const ACROSS := Vector2(.986576,-.1633)
const COUNT := 12
const SPAN := 1.2
const RES := 64
const OFFSET := Vector2(12.,32.)
var cleared := 0
var depths := PackedFloat32Array()
var footprints: Array[Dictionary] = []
var imprint := Image.create_empty(24*RES,36*RES,false,Image.FORMAT_L8)
var print_map: ImageTexture

func _ready():
	depths.resize(COUNT)
	depths.fill(.105)
	print_map = ImageTexture.create_from_image(imprint)
	shader.set_shader_parameter("treads",print_map)

func section(p: Vector3, tolerance:=.0) -> int:
	var q := Vector2(p.x,p.z)
	var along := AXIS.dot(q)
	if absf(ACROSS.dot(q)) > .6+tolerance or along<0. or along>=COUNT*SPAN:
		return -1
	return floori(along/SPAN)

func packed(p: Vector3) -> bool:
	var i := section(p)
	return i>=0 and depths[i]==0.

func clear_section(i:int) -> bool:
	if i<0 or i>=COUNT or depths[i]==0.: return false
	depths[i] = 0.
	cleared |= 1<<i
	shader.set_shader_parameter("cut",cleared)
	for j in range(footprints.size()-1,-1,-1):
		if footprints[j].sector==i: footprints.remove_at(j)
	_rebuild()
	return true

func stamp(at:Vector3, direction:Vector3, left:bool):
	var f := Vector2(direction.x,direction.z).normalized()
	var sign_foot := -1. if left else 1.
	var q := Vector2(at.x,at.z)+Vector2(-f.y,f.x)*sign_foot*.105
	var sector := section(Vector3(q.x,0.,q.y))
	var mark := {"center":(q+OFFSET)*RES,"along":f.rotated(sign_foot*.105),"left":left,
			"sector":sector,"weight":.46 if sector>=0 and depths[sector]==0. else .95}
	# Retire only the affected patch, preserving newer overlapping steps.
	if footprints.size()>=160:
		var old:Vector2 = footprints.pop_front().center
		imprint.fill_rect(Rect2i(Vector2i(old)-Vector2i(12,12),Vector2i(25,25)),Color.BLACK)
		for other in footprints:
			if old.distance_squared_to(other.center)<1300.: _stamp(other)
	footprints.append(mark)
	_stamp(mark)
	print_map.update(imprint)

func _rebuild():
	imprint.fill(Color.BLACK)
	for mark in footprints: _stamp(mark)
	print_map.update(imprint)

func _stamp(mark:Dictionary):
	var c: Vector2 = mark.center
	var dir: Vector2 = mark.along
	var side := Vector2(-dir.y,dir.x) * (-1. if mark.left else 1.)
	for y in range(int(c.y)-12,int(c.y)+13):
		for x in range(int(c.x)-12,int(c.x)+13):
			if x<0 or y<0 or x>=imprint.get_width() or y>=imprint.get_height(): continue
			var d := (Vector2(x+.5,y+.5)-c)/RES
			var u := d.dot(side)
			var v := d.dot(dir)
			var toe := Vector2((u+.004)/.061,(v-.064)/.093).length()
			var heel := Vector2(u/.051,(v+.093)/.061).length()
			var radius := minf(toe,heel)
			if radius>=1.26: continue
			var lug := .58 if fposmod(v-absf(u)*.55,.043)<.016 and radius<.82 else 1.
			var strength:float = (1.-smoothstep(.76,1.26,radius))*mark.weight*lug
			imprint.set_pixel(x,y,Color(maxf(strength,imprint.get_pixel(x,y).r),0,0))
