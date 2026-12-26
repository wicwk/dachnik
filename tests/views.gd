extends Node

func _ready():
	call_deferred("_shoot")

func _shoot():
	var yard := get_parent()
	var cam:Camera3D = yard.player.cam
	yard.player.set_physics_process(false)
	yard.menu.visible = false
	var folder := OS.get_environment("DACHNIK_VIEWS")
	if folder.is_empty(): folder = OS.get_user_data_dir().path_join("views")
	DirAccess.make_dir_recursive_absolute(folder)
	yard.gate.rotation.y = -PI*.5
	for view in [
		["gate",Vector3(0,1.68,1),Vector3(-1.12,1.,-12)],
		["porch",Vector3(-1.96,1.68,-12.36),Vector3(-3.17,1.04,-15.21)],
		["room",Vector3(-4.84,2.19,-18.48),Vector3(-5.58,1.81,-16.55)],
		["return",Vector3(0,1.68,1),Vector3(-1.12,1.,-12)],
		["path",Vector3(-.57,1.68,-6.32),Vector3(-.78,1.28,-14.5)],
		["lights",Vector3(-1.96,1.68,-12.36),Vector3(-3.17,1.04,-15.21)]]:
		if view[0]=="return":
			for i in 12: yard.snow.clear_section(i)
			for i in 21:
				var p:Vector2 = yard.snow.AXIS*(i*.61+.48)
				yard.snow.stamp(Vector3(p.x,0,p.y),Vector3(.16,0,.99),i%2==0)
			for sw in yard.house.switches: yard.actions[sw].use(yard.player)
		if view[0]=="lights":
			yard.set_physics_process(false)
			yard.foley.queue_free()
		cam.global_position = view[1]
		cam.look_at(view[2])
		await RenderingServer.frame_post_draw
		var path := folder.path_join(view[0]+".png")
		var error := get_viewport().get_texture().get_image().save_png(path)
		print("View ",path,"  ",error_string(error))
	get_tree().quit()
