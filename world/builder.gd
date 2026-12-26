extends RefCounted

# One mesh per material and movable group. All dimensions in metres.
var materials := {}
var batches := {}
var shapes := {}
var rng := RandomNumberGenerator.new()

func _init():
	rng.seed = 1873

func tex(key: String) -> Texture2D:
	return load("res://assets/" + key + ".png")

func mat(key) -> StandardMaterial3D:
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.roughness = 0.88
	m.metallic_specular = 0.25
	if key is Color:
		m.albedo_color = key
	elif key == "glass":
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(.64,.69,.69,.085)
		m.roughness = .25
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	else:
		var family = "metal"
		if key in ["paint","trim"]: family = "paint"
		if key in ["plank","wood","dark"]: family = "wood"
		if key == "snow": family = "snow"
		m.albedo_texture = tex(key)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.normal_enabled = true
		m.normal_texture = tex(family + "_normal")
		m.normal_scale = .64 if family != "snow" else .4
		m.roughness_texture = tex(family + "_rough")
		m.metallic = .34 if key in ["metal","steel"] else 0
		if key == "snow":
			m.metallic_specular = .13
			m.albedo_color = Color(.854,.854,.854)
	materials[key] = m
	return m

func box(parent, pos: Vector3, size: Vector3, material, rot:=Vector3.ZERO):
	if not shapes.has("box"):
		shapes.box = BoxMesh.new().get_mesh_arrays()
	_append(parent,pos,size,material,rot,shapes.box,true)

func ball(parent, pos: Vector3, size: Vector3, material, rot:=Vector3.ZERO):
	if not shapes.has("sphere"):
		var s := SphereMesh.new()
		s.radial_segments = 12
		s.rings = 6
		shapes.sphere = s.get_mesh_arrays()
	_append(parent,pos,size,material,rot,shapes.sphere)

func cyl(parent,pos:Vector3,radius:float,height:float,material,rot:=Vector3.ZERO,segments:=16,top_radius:=-1.0):
	var ratio: float = 1 if top_radius < 0 else top_radius / radius
	var key := Vector2(segments,snappedf(ratio,.01))
	if not shapes.has(key):
		var s := CylinderMesh.new()
		s.radial_segments = segments
		s.rings = 0
		s.height = 1
		s.bottom_radius = .5
		s.top_radius = .5 * key.y
		shapes[key] = s.get_mesh_arrays()
	_append(parent,pos,Vector3(2*radius,height,2*radius),material,rot,shapes[key])

func beam(parent,a:Vector3,b:Vector3,radius:float,material,segments:=8,top_radius:=-1.0):
	var axis := b-a
	if axis.length_squared() < .00000001: return
	cyl(parent,(a+b)*.5,radius,axis.length(),material,Quaternion(Vector3.UP,axis.normalized()).get_euler(),segments,top_radius)

func _append(parent, pos:Vector3, size:Vector3, key, rot:Vector3, data:Array, plank:=false):
	var material: Material = key if key is Material else mat(key)
	if not batches.has(parent): batches[parent] = {}
	var group: Dictionary = batches[parent]
	if not group.has(material):
		var s := SurfaceTool.new()
		s.begin(Mesh.PRIMITIVE_TRIANGLES)
		s.set_material(material)
		group[material] = [s,0]
	var batch: Array = group[material]
	var st: SurfaceTool = batch[0]
	var origin: int = batch[1]
	var basis := Basis.from_euler(rot)
	var verts: PackedVector3Array = data[Mesh.ARRAY_VERTEX]
	var norms: PackedVector3Array = data[Mesh.ARRAY_NORMAL]
	var uvs: PackedVector2Array = data[Mesh.ARRAY_TEX_UV]
	var offset := Vector2(rng.randf(),rng.randf())
	var timber: bool = key is String and key in ["paint","plank","wood","dark","trim"]
	var shade := rng.randf_range(.876,1.05) if timber else 1.0
	var wood_size := 2.45 if timber else 1.35
	for i in verts.size():
		var p := verts[i] * size
		var n := norms[i]
		var uv := uvs[i]
		var ao := shade
		if plank:
			var a := Vector2(p.x,p.y)
			var span := Vector2(size.x,size.y)
			if abs(n.x) > .5:
				a.x = p.z
				span.x = size.z
			elif abs(n.y) > .5:
				a.y = p.z
				span.y = size.z
			if span.y > span.x:
				a = Vector2(a.y,a.x)
			uv = offset + a / wood_size
			if timber and minf(span.x,span.y) < .055: ao *= .8
		elif key is String:
			uv = offset + Vector2(uv.y*size.y,uv.x*size.x*PI)/wood_size
		var normal := (basis * (n/size).normalized()).normalized()
		st.set_normal(normal)
		st.set_uv(uv)
		st.set_color(Color(ao,ao,ao))
		st.add_vertex(pos + basis * p)
	for idx in data[Mesh.ARRAY_INDEX]:
		st.add_index(origin+idx)
	batch[1] += verts.size()

func finish():
	for parent in batches:
		for m in batches[parent]:
			var st: SurfaceTool = batches[parent][m][0]
			st.generate_tangents()
			var instance := MeshInstance3D.new()
			instance.mesh = st.commit()
			parent.add_child(instance)
	batches.clear()

func shape(body, pos: Vector3, size: Vector3, rot:=Vector3.ZERO) -> CollisionShape3D:
	var c := CollisionShape3D.new()
	var box_shape := BoxShape3D.new()
	box_shape.size = size
	c.shape = box_shape
	c.position = pos
	c.rotation = rot
	body.add_child(c)
	return c

func solid(parent,pos:Vector3,size:Vector3,rot:=Vector3.ZERO) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = pos
	body.rotation = rot
	parent.add_child(body)
	shape(body,Vector3.ZERO,size)
	return body
