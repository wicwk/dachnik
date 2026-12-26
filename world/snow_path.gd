extends Node3D
const SURFACE := preload("res://world/snow.gdshader")
var shader := ShaderMaterial.new()

func build(b):
	shader.shader = SURFACE
	for k in {"crystals":"snow","relief":"snow_normal","rough":"snow_rough","noise_map":"cloud"}:
		shader.set_shader_parameter(k,b.tex({"crystals":"snow","relief":"snow_normal","rough":"snow_rough","noise_map":"cloud"}[k]))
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
		delta = (q-Vector2(5,-24)).abs()-Vector2(2,1.5)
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
