extends CanvasLayer
# 쥬라기 튜토리얼 화면 안내: 아래쪽 대사 상자(타자 효과), 왼쪽 위 목표 패널,
# 대사 위 키 안내, 목표 지점의 바닥 표지와 화면 밖 방향 화살표.
# 무엇을 언제 보여 줄지는 prologue.gd의 LESSONS 표가 정한다.

const TYPE_SPEED := 38.0 # characters per second
const BOX := Color(.06,.07,.06,.86)
const GOLD := Color("ffd36b")
const MINT := Color("9dffc4")

var queue:Array[Dictionary]=[]
var line:Dictionary={}
var shown := 0.0
var hold := 0.0
var box: PanelContainer
var speaker: Label
var words: Label
var more: Label
var goal_panel: PanelContainer
var goal_title: Label
var goal_list: VBoxContainer
var keys_row: HBoxContainer
var arrow: Label
var beacon: Node3D
var beacon_at := Vector3.INF
var beacon_scale := 1.0
var done_flash := 0.0

func _ready() -> void:
	layer=20
	var root:=Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Dialogue box along the bottom.
	box=PanelContainer.new()
	box.add_theme_stylebox_override("panel",_style(BOX,GOLD.darkened(.35)))
	box.anchor_left=.5
	box.anchor_right=.5
	box.anchor_top=1.
	box.anchor_bottom=1.
	box.offset_left=-430
	box.offset_right=430
	box.offset_top=-150
	box.offset_bottom=-24
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var inner:=VBoxContainer.new()
	inner.add_theme_constant_override("separation",6)
	box.add_child(inner)
	speaker=_label(17,GOLD)
	inner.add_child(speaker)
	words=_label(21,Color("f4efe2"))
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.size_flags_vertical=Control.SIZE_EXPAND_FILL
	inner.add_child(words)
	more=_label(14,Color(1,1,1,.6))
	more.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	more.text="클릭 또는 Enter ▶"
	inner.add_child(more)
	# Key prompts just above the box.
	keys_row=HBoxContainer.new()
	keys_row.alignment=BoxContainer.ALIGNMENT_CENTER
	keys_row.add_theme_constant_override("separation",10)
	keys_row.anchor_left=0.
	keys_row.anchor_right=1.
	keys_row.anchor_top=1.
	keys_row.anchor_bottom=1.
	keys_row.offset_top=-200
	keys_row.offset_bottom=-160
	keys_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(keys_row)
	# Objective panel, top left under the HUD's own line.
	goal_panel=PanelContainer.new()
	goal_panel.add_theme_stylebox_override("panel",_style(Color(.05,.06,.05,.78),MINT.darkened(.4)))
	goal_panel.position=Vector2(18,118)
	goal_panel.custom_minimum_size=Vector2(330,0)
	goal_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(goal_panel)
	var g:=VBoxContainer.new()
	g.add_theme_constant_override("separation",4)
	goal_panel.add_child(g)
	goal_title=_label(15,MINT)
	g.add_child(goal_title)
	goal_list=VBoxContainer.new()
	g.add_child(goal_list)
	# Off-screen pointer toward the beacon.
	arrow=_label(34,MINT)
	arrow.text="➤"
	arrow.pivot_offset=Vector2(14,22)
	root.add_child(arrow)
	clear()

func _style(fill:Color,edge:Color) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(2)
	s.set_corner_radius_all(10)
	s.content_margin_left=18
	s.content_margin_right=18
	s.content_margin_top=10
	s.content_margin_bottom=10
	return s

func _label(size:int,color:Color) -> Label:
	var l:=Label.new()
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.add_theme_color_override("font_outline_color",Color(0,0,0,.8))
	l.add_theme_constant_override("outline_size",4)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func clear() -> void:
	queue.clear()
	line={}
	box.hide()
	keys_row.hide()
	goal_panel.hide()
	arrow.hide()
	set_beacon(Vector3.INF)

# Queue a line. wait=true holds it until the player clicks or presses Enter.
func say(who:String,text:String,wait:=false) -> void:
	queue.append({"who":who,"text":text,"wait":wait})
	if line.is_empty(): _next()

func say_now(who:String,text:String,wait:=false) -> void:
	queue.clear()
	line={}
	say(who,text,wait)

func busy() -> bool:
	return not line.is_empty() or not queue.is_empty()

func waiting() -> bool:
	return not line.is_empty() and bool(line.wait)

# A click or Enter: finish typing, or move on from a held line.
func advance() -> void:
	if line.is_empty(): return
	if shown<String(line.text).length(): shown=String(line.text).length()
	else: _next()

func _next() -> void:
	if queue.is_empty():
		line={}
		box.hide()
		return
	line=queue.pop_front()
	shown=0.
	hold=0.
	speaker.text=line.who
	speaker.visible=line.who!=""
	words.text=line.text
	words.visible_characters=0
	box.show()

func set_goal(title:String,items:Array) -> void:
	# items: [[text, done:bool], ...]
	goal_title.text="목표 · "+title
	for c in goal_list.get_children(): c.queue_free()
	for item in items:
		var l:=_label(16,Color("e9e6dc"))
		l.text=("✔ " if item[1] else "□ ")+String(item[0])
		if item[1]: l.add_theme_color_override("font_color",MINT)
		goal_list.add_child(l)
	goal_panel.show()

func complete_flash() -> void:
	done_flash=.6

func set_keys(prompts:Array) -> void:
	# prompts: ["키|설명", ...]
	for c in keys_row.get_children(): c.queue_free()
	for p in prompts:
		var parts:=String(p).split("|")
		var chip:=PanelContainer.new()
		chip.add_theme_stylebox_override("panel",_style(Color(.08,.09,.08,.82),Color(1,1,1,.25)))
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		chip.add_child(row)
		var key:=_label(16,Color("1b1b1b"))
		key.text=" "+parts[0]+" "
		var cap:=StyleBoxFlat.new()
		cap.bg_color=Color("f2ead8")
		cap.set_corner_radius_all(5)
		cap.content_margin_left=4
		cap.content_margin_right=4
		var key_box:=PanelContainer.new()
		key_box.add_theme_stylebox_override("panel",cap)
		key_box.add_child(key)
		row.add_child(key_box)
		if parts.size()>1:
			var what:=_label(16,Color("f4efe2"))
			what.text=parts[1]
			row.add_child(what)
		keys_row.add_child(chip)
	keys_row.visible=not prompts.is_empty()

func set_beacon(at:Vector3,scale:=1.0) -> void:
	beacon_at=at
	beacon_scale=scale
	if beacon==null: return
	beacon.visible=at!=Vector3.INF

# A tall soft light column with a ring on the floor, at the giant's scale.
func make_beacon(parent:Node3D) -> void:
	if beacon!=null: return
	beacon=Node3D.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(.6,1.,.78,.28)
	mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	var column:=MeshInstance3D.new()
	var tube:=CylinderMesh.new()
	tube.top_radius=.18
	tube.bottom_radius=.3
	tube.height=3.
	tube.cap_top=false
	tube.cap_bottom=false
	column.mesh=tube
	column.position.y=1.5
	column.material_override=mat
	column.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(column)
	var ring:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=.42
	torus.outer_radius=.55
	ring.mesh=torus
	var solid:=mat.duplicate()
	solid.albedo_color=Color(.6,1.,.78,.85)
	ring.material_override=solid
	ring.position.y=.02
	beacon.add_child(ring)
	parent.add_child(beacon)
	beacon.visible=beacon_at!=Vector3.INF

func tick(dt:float,camera:Camera3D) -> void:
	if not line.is_empty():
		var length:=String(line.text).length()
		if shown<length:
			shown=minf(length,shown+dt*TYPE_SPEED)
			words.visible_characters=int(shown)
		else:
			hold+=dt
			if not line.wait and hold>1.6+length*.035: _next()
		more.visible=not line.is_empty() and bool(line.get("wait",false)) and shown>=String(line.get("text","")).length()
	if done_flash>0.:
		done_flash-=dt
		goal_panel.modulate=Color(1,1,1).lerp(Color(1.6,2.,1.6),clampf(done_flash/.6,0.,1.))
	else: goal_panel.modulate=Color.WHITE
	if beacon==null or camera==null: return
	if beacon_at==Vector3.INF:
		beacon.hide()
		arrow.hide()
		return
	beacon.show()
	beacon.position=beacon_at
	beacon.scale=Vector3.ONE*beacon_scale*(1.+.06*sin(Time.get_ticks_msec()*.006))
	var view:=get_viewport().get_visible_rect().size
	var screen:=camera.unproject_position(beacon_at+Vector3.UP*.5*beacon_scale)
	var margin:=48.
	var inside:=Rect2(Vector2(margin,margin),view-Vector2(margin,margin)*2.).has_point(screen)
	arrow.visible=not inside
	if not inside:
		var centre:=view*.5
		var dir:=(screen-centre).normalized()
		var edge:=centre+dir*minf((view.x*.5-margin)/maxf(.001,absf(dir.x)),(view.y*.5-margin)/maxf(.001,absf(dir.y)))
		arrow.position=edge-arrow.pivot_offset
		arrow.rotation=dir.angle()
