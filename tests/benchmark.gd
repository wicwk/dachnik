extends Node
## Invoked only with -- --benchmark. Real frame intervals include rendering,
## scene updates and scheduling. The camera travels the same route every pass.
const SIZE := Vector2i(1920, 1080)
const RUNS := 3
const WARMUP_US := 8_000_000
const DURATION_US := 60_000_000
const OUTPUT := "user://benchmark.txt"

# One knot every two seconds. Values are eye position, yaw and pitch in degrees.
# The path closes at the gate and preserves the 1.68 m eye height above the deck.
const ROUTE := [
	[Vector3(0, 1.68, 1), 8, -3],
	[Vector3(-.12, 1.68, -.75), 14, -6],
	[Vector3(-.6, 1.68, -3.58), 8, -4],
	[Vector3(-1.07, 1.68, -6.45), -28, -11],
	[Vector3(-1.53, 1.68, -9.24), -5, -8],
	[Vector3(-1.97, 1.68, -11.9), 23, -5],
	[Vector3(-2.28, 1.68, -13.91), 14, -19],
	[Vector3(-2.35, 2.19, -15.36), 0, -9],
	[Vector3(-2.35, 2.19, -17.32), 32, -8],
	[Vector3(-3.29, 2.19, -18.29), 84, -5],
	[Vector3(-4.78, 2.19, -18.46), 57, -8],
	[Vector3(-5.41, 2.19, -19.08), 26, -16],
	[Vector3(-5.22, 2.19, -19.89), -31, -15],
	[Vector3(-4.93, 2.19, -19.2), -94, -8],
	[Vector3(-4.84, 2.19, -18.48), -160, -11],
	[Vector3(-5.16, 2.19, -17.95), -173, -13],
	[Vector3(-5.32, 2.19, -18.1), -199, -7],
	[Vector3(-5.07, 2.19, -18.34), -129, -5],
	[Vector3(-3.96, 2.19, -18.36), -91, -6],
	[Vector3(-2.58, 2.19, -18.24), -136, -11],
	[Vector3(-2.35, 2.19, -16.96), -179, -8],
	[Vector3(-2.35, 2.19, -15.32), -163, -12],
	[Vector3(-2.31, 1.68, -13.91), -171, -21],
	[Vector3(-1.93, 1.68, -11.66), -154, -10],
	[Vector3(-1.57, 1.68, -9.42), -137, -12],
	[Vector3(-1.14, 1.68, -6.84), -167, -6],
	[Vector3(-.71, 1.68, -4.28), -191, -5],
	[Vector3(-.34, 1.68, -2.04), -173, -7],
	[Vector3(-.03, 1.68, -.2), -140, -8],
	[Vector3(.04, 1.68, .87), -54, -5],
	[Vector3(0, 1.68, 1), 8, -3],
]

var camera: Camera3D
var report := PackedStringArray()

func _ready():
	_run.call_deferred()

func _prepare():
	var yard = get_parent()
	yard.player.set_physics_process(false)
	yard.player.set_process_unhandled_input(false)
	yard.menu.visible = false
	yard.menu.set_process_input(false)
	camera = yard.player.cam
	camera.fov = 65.
	for leaf in [yard.gate, yard.house.door]:
		var hinge = yard.actions[leaf]
		hinge.opened = true
		hinge.moving = false
		leaf.rotation.y = -PI * .5
	for i in 2:
		yard.house.lights[i].visible = true
		yard.house.bulbs[i].emission_energy_multiplier = 1.8
	for i in 12:
		yard.snow.clear_section(i)
	Engine.max_fps = 0
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	# Keep the render target at 1080p even on a smaller desktop.
	var window := get_window()
	window.content_scale_size = SIZE
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.scaling_3d_scale = 1.
	window.size = SIZE
	_look(0.)

func _look(t: float):
	var f := clampf(t, 0., 1.) * (ROUTE.size() - 1)
	var i := mini(floori(f), ROUTE.size() - 2)
	var w := f - i
	var a: Array = ROUTE[maxi(0, i - 1)]
	var b: Array = ROUTE[i]
	var c: Array = ROUTE[i + 1]
	var d: Array = ROUTE[mini(i + 2, ROUTE.size() - 1)]
	camera.global_position = b[0].cubic_interpolate(c[0], a[0], d[0], w)
	var yaw := cubic_interpolate(b[1], c[1], a[1], d[1], w)
	var pitch := cubic_interpolate(b[2], c[2], a[2], d[2], w)
	camera.global_rotation_degrees = Vector3(pitch, yaw, 0.)

func _run():
	if DisplayServer.get_name() == "headless":
		push_error("Для замера нужен графический режим.")
		get_tree().quit(1)
		return
	_prepare()
	await RenderingServer.frame_post_draw
	var actual := Vector2i(get_viewport().get_texture().get_size())
	if actual != SIZE:
		push_error("Размер кадра %s не совпадает с заданным %s." % [actual, SIZE])
		get_tree().quit(1)
		return
	report.append("Дачник 0.1  •  %s" % Time.get_datetime_string_from_system(false, true))
	report.append("%s  •  %s  •  %s" % [OS.get_name(), OS.get_processor_name(), RenderingServer.get_video_adapter_name()])
	report.append("1920 × 1080  •  %s  •  Godot %s" % [RenderingServer.get_current_rendering_method(), Engine.get_version_info().string])
	report.append("Маршрут камеры от калитки через дом и обратно. Обе лампы включены, тропа очищена.")
	report.append("Прогрев 8 с исключён. 1% low равен 1000 / среднее время самого медленного 1% кадров в мс.")
	print("Прогрев перед тремя проходами по 60 секунд…")
	var start := Time.get_ticks_usec()
	while Time.get_ticks_usec() - start < WARMUP_US:
		_look(float(Time.get_ticks_usec() - start) / WARMUP_US)
		await RenderingServer.frame_post_draw
	for run in RUNS:
		var times := PackedInt64Array()
		_look(0.)
		await RenderingServer.frame_post_draw
		start = Time.get_ticks_usec()
		var last := start
		while last - start < DURATION_US:
			_look(float(last - start) / DURATION_US)
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			times.append(now - last)
			last = now
		var line := _summary(run + 1, times, last - start)
		report.append(line)
		print(line)
	var output := FileAccess.open(OUTPUT, FileAccess.WRITE)
	if output == null:
		push_error("Не удалось создать файл %s." % ProjectSettings.globalize_path(OUTPUT))
		get_tree().quit(1)
		return
	output.store_string("\n".join(report) + "\n")
	output.close()
	print("Результаты сохранены в ", ProjectSettings.globalize_path(OUTPUT))
	get_tree().quit()

func _summary(run: int, frames: PackedInt64Array, elapsed: int) -> String:
	frames.sort()
	var count := frames.size()
	var tail := ceili(count * .01)
	var slow_us := 0
	for i in tail:
		slow_us += frames[count - i - 1]
	var mean := count * 1_000_000. / elapsed
	var low := tail * 1_000_000. / slow_us
	return "Проход %d  •  %.3f с  •  %d кадров  •  средний FPS %.2f  •  1%% low %.2f FPS" % [run, elapsed / 1_000_000., count, mean, low]
