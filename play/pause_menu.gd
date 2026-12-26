extends CanvasLayer
## One overlay for the sight, contextual action and pause screen.
## The two options survive a scene restart only for this process.
const PAPER := Color("f0f3ef")
const NIGHT := Color("1b2929")
const GOLD := Color("eec589")
const MUTED := Color("c2cfca")
const LINE := Color("566865")
const BASE_LOOK := .0021

static var look_percent := 100
static var view_degrees := 65

var hud := Control.new()
var sheet := Control.new()
var hint_box := PanelContainer.new()
var hint_label: Label
var player: CharacterBody3D

func _ready():
	process_mode = Node.PROCESS_MODE_ALWAYS
	layer = 8
	player = get_parent().player
	player.sensitivity = BASE_LOOK * look_percent * .01
	player.cam.fov = view_degrees
	for panel in [hud, sheet]:
		add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_sight()
	_build_menu()
	sheet.hide()

func hint(value: String):
	hint_box.visible = not value.is_empty()
	if hint_label.text != value:
		hint_label.text = value
		hint_box.reset_size()

func pause():
	hud.hide()
	sheet.show()
	get_tree().paused = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func resume():
	get_viewport().gui_release_focus()
	sheet.hide()
	hud.show()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_tree().paused = false

func restart():
	resume()
	get_tree().reload_current_scene()

func _input(event: InputEvent):
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if sheet.visible:
			resume()
		else:
			pause()

func _box(fill: Color, radius: int, edge := Color.TRANSPARENT, border := 0) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.set_corner_radius_all(radius)
	style.border_color = edge
	style.set_border_width_all(border)
	return style

func _place(parent: Control, child: Control, x: float, y: float, w: float, h: float):
	parent.add_child(child)
	child.position = Vector2(x, y)
	child.size = Vector2(w, h)

func _label(text: String, height: int, tint := PAPER, bold := false, spacing := 0) -> Label:
	var label := Label.new()
	label.text = text
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", height)
	label.add_theme_color_override("font_color", tint)
	if bold or spacing:
		var font := FontVariation.new()
		font.base_font = ThemeDB.fallback_font
		font.variation_embolden = .48 if bold else 0.
		font.spacing_glyph = spacing
		label.add_theme_font_override("font", font)
	return label

func _key(text: String, light := false) -> Label:
	var key := _label(text, 18, NIGHT if light else PAPER, true)
	var frame := Color("84958f")
	var trim := _box(Color("17232315") if light else Color("ffffff0b"), 5, frame, 1)
	trim.border_width_bottom = 2
	trim.content_margin_left = 10
	trim.content_margin_right = 10
	key.add_theme_stylebox_override("normal", trim)
	key.custom_minimum_size = Vector2(36,34)
	key.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return key

func _build_sight():
	var dot := Control.new()
	hud.add_child(dot)
	dot.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dot.draw.connect(func():
		dot.draw_circle(Vector2.ZERO, 4.5, Color("101b1bbb"), true, -1, true)
		dot.draw_circle(Vector2.ZERO, 2.85, PAPER, true, -1, true)
	)
	var center := CenterContainer.new()
	hud.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.offset_top = 120
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(hint_box)
	var frame := _box(Color("172222e6"), 8, Color("ffffff40"), 1)
	frame.content_margin_left = 11
	frame.content_margin_right = 18
	frame.content_margin_top = 9
	frame.content_margin_bottom = 9
	hint_box.add_theme_stylebox_override("panel", frame)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 13)
	hint_box.add_child(line)
	line.add_child(_key("E"))
	hint_label = _label("", 23)
	line.add_child(hint_label)
	hint_box.hide()

func _rule(parent: Control, x: int, y: int, width: int):
	var rule := ColorRect.new()
	rule.color = LINE
	_place(parent, rule, x, y, width, 1)

func _header(parent: Control):
	# A cabin and a lit four-pane window above the frozen lake.
	var signet := Control.new()
	_place(parent, signet, 0, 0, 72, 72)
	signet.draw.connect(func():
		signet.draw_polyline(PackedVector2Array([Vector2(2,34),Vector2(33,8),Vector2(64,34)]), PAPER, 3.2,true)
		signet.draw_polyline(PackedVector2Array([Vector2(46,18),Vector2(46,10),Vector2(54,10),Vector2(54,25)]), PAPER, 3.,true)
		for x in [11,55]:
			signet.draw_line(Vector2(x,27),Vector2(x,53),PAPER,3.,true)
		for i in 4:
			signet.draw_rect(Rect2(25 + 9*(i%2),31 + 9*floori(i*.5),7,7), GOLD)
		signet.draw_line(Vector2(2,53),Vector2(64,53),PAPER,3.,true)
		signet.draw_line(Vector2(17,61),Vector2(49,61),MUTED,2.,true)
	)
	_place(parent, _label("Дачник", 48, PAPER, true), 86, -2, 290, 72)
	var badge := _label("ПАУЗА", 18, GOLD, true, 3)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(parent, badge, 352, 4, 122, 64)

func _button(parent: Control, y: int, title: String, action: Callable, strong := false):
	var control := Button.new()
	control.text = title
	control.alignment = HORIZONTAL_ALIGNMENT_LEFT
	control.add_theme_font_size_override("font_size", 25 if strong else 23)
	var normal := _box(PAPER if strong else Color("ffffff09"), 7, LINE, 0 if strong else 1)
	var hover := _box(Color("ffdaa2") if strong else Color("405250"), 7)
	var down := _box(GOLD if strong else LINE, 7)
	for style in [normal, hover, down]:
		style.content_margin_left = 24
	control.add_theme_stylebox_override("normal", normal)
	control.add_theme_stylebox_override("hover", hover)
	control.add_theme_stylebox_override("pressed", down)
	control.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT,7,GOLD,2))
	for state in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		control.add_theme_color_override(state, NIGHT if strong else PAPER)
	control.pressed.connect(action)
	_place(parent,control,0,y,474,70 if strong else 60)
	if strong:
		_place(control,_key("Esc",true),391,18,59,34)

func _knob(tint: Color, width: int) -> Texture2D:
	var texture := GradientTexture2D.new()
	texture.width = width
	texture.height = width
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(.5,.5)
	texture.fill_to = Vector2(1.,.5)
	texture.gradient = Gradient.new()
	texture.gradient.offsets = PackedFloat32Array([0.,.9,1.])
	texture.gradient.colors = PackedColorArray([tint,tint,Color(tint,0.)])
	return texture

func _slider(parent: Control, y: int, title: String, minimum: int, maximum: int, initial: int, step: int, suffix: String, apply: Callable):
	_place(parent,_label(title,23),0,y,365,36)
	var number := _label(str(initial) + suffix,23,GOLD,true)
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(parent,number,358,y,116,36)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = maximum
	slider.step = step
	slider.value = initial
	for key in ["slider","grabber_area","grabber_area_highlight"]:
		var track := _box(LINE if key == "slider" else GOLD, 3)
		track.content_margin_top = 3
		track.content_margin_bottom = 3
		slider.add_theme_stylebox_override(key, track)
	slider.add_theme_stylebox_override("focus",_box(Color.TRANSPARENT,4,LINE,1))
	slider.add_theme_icon_override("grabber",_knob(PAPER,23))
	slider.add_theme_icon_override("grabber_highlight",_knob(GOLD,27))
	slider.value_changed.connect(func(value):
		number.text = str(int(value)) + suffix
		apply.call(int(value))
	)
	_place(parent,slider,0,y+40,474,38)

func _binding(parent: Control, x: int, y: int, key: String, caption: String):
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_place(parent,row,x,y,0,36)
	row.add_child(_key(key))
	row.add_child(_label(caption, 21, MUTED))

func _build_menu():
	var veil := ColorRect.new()
	veil.color = Color("101b1b50")
	sheet.add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := ColorRect.new()
	panel.color = Color("192727f8")
	sheet.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	panel.offset_right = 626
	var column := Control.new()
	panel.add_child(column)
	column.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	column.position += Vector2(76,-422)
	column.size = Vector2(474,844)
	_header(column)
	_button(column,118,"Продолжить",resume,true)
	_slider(column,238,"Чувствительность мыши",25,250,look_percent,5," %",func(value):
		look_percent = value
		player.sensitivity = BASE_LOOK * value * .01
	)
	_slider(column,342,"Угол обзора",55,85,view_degrees,1,"°",func(value):
		view_degrees = value
		player.cam.fov = value
	)
	_place(column,_label("УПРАВЛЕНИЕ",17,MUTED,true,2),0,468,210,32)
	_rule(column,164,485,310)
	_binding(column,0,524,"W A S D","Ходьба")
	_binding(column,260,524,"Мышь","Обзор")
	_binding(column,0,578,"E","Действие")
	_binding(column,260,578,"Q","Положить")
	_binding(column,0,632,"ЛКМ","Взмах лопатой")
	_button(column,714,"Начать заново",restart)
	_button(column,788,"Выйти из игры",_exit_game)

func _exit_game():
	if not is_inside_tree() or not sheet.visible: return
	set_process_input(false)
	get_parent().foley.queue_free()
	await get_tree().create_timer(.18,true).timeout
	get_tree().quit()
