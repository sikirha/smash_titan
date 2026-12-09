extends CanvasLayer
# 쥬라기 튜토리얼 화면 안내 (요즘 액션 게임 방식).
#   위 가운데: 얇은 반투명 목표 띠. 완료하면 ✓로 반짝이고 다음 목표가 미끄러져 들어온다.
#   그 아래: 한 줄 자막. 게임을 멈추지 않고 잠깐 떴다 사라진다.
#   대상 옆: 마우스·키 아이콘 안내. 대상(또는 거인)을 따라다니고 버튼이 눌리는 애니메이션.
#   오른쪽: 새 기술 카드 (아이콘·이름·키·한 줄 설명) 몇 초.
#   월드: 대상 바닥의 얇은 링, 화면 밖이면 가장자리 작은 방향 표시.
# 무엇을 언제 보여 줄지는 prologue.gd의 LESSONS 표가 정한다.

const GOLD := Color("f3c460")
const INK := Color(.05,.055,.06,.62)
const TEXT := Color("f5f1e8")
const DIM := Color(1,1,1,.55)

var font: SystemFont
var queue:Array[Dictionary]=[]
var line:Dictionary={}
var shown := 0.0
var hold := 0.0
var root: Control
var box: Control # subtitle
var speaker: Label
var words: Label
var goal_panel: PanelContainer
var goal_title: Label
var goal_text: Label
var goal_tween: Tween
var keys_row: PanelContainer
var keys_list: VBoxContainer
var keys_alpha := 0.0
var card: PanelContainer
var card_icon: Label
var card_name: Label
var card_desc: Label
var card_left := 0.0
var arrow: Control
var beacon: Node3D
# Built on first use: making meshes at start-up shifts physics resource ids,
# which other modes' recorded results depend on.
var beacon_parent: Node3D
var beacon_at := Vector3.INF
var beacon_scale := 1.0
var player_at := Vector3.INF
var clock := 0.0

# --- Small drawn icons ---------------------------------------------------------

# Drawn icons live in their own scripts, loaded with the overlay (see _ensure).
var MouseIcon: GDScript
var KeyCap: GDScript

# --- Layout --------------------------------------------------------------------

func _ready() -> void:
	layer=20

# The whole overlay is built the first time the tutorial uses it: creating
# fonts, styles and meshes at start-up shifts resource ids, and other modes'
# recorded physics results depend on those.
var built := false
func _ensure() -> void:
	if built: return
	built=true
	MouseIcon=load("res://scripts/ui_mouse_icon.gd")
	KeyCap=load("res://scripts/ui_key_cap.gd")
	font=SystemFont.new()
	font.font_names=PackedStringArray(["Pretendard","Malgun Gothic","Apple SD Gothic Neo","Noto Sans CJK KR","Noto Sans KR","sans-serif"])
	font.font_weight=600
	root=Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter=Control.MOUSE_FILTER_IGNORE
	add_child(root)
	# Objective strip, top centre.
	goal_panel=PanelContainer.new()
	goal_panel.add_theme_stylebox_override("panel",_pill(INK,Color(1,1,1,.10),18))
	goal_panel.anchor_left=.5
	goal_panel.anchor_right=.5
	goal_panel.grow_horizontal=Control.GROW_DIRECTION_BOTH
	goal_panel.offset_top=16
	goal_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(goal_panel)
	var g:=HBoxContainer.new()
	g.add_theme_constant_override("separation",12)
	goal_panel.add_child(g)
	goal_title=_label(13,GOLD)
	g.add_child(goal_title)
	goal_text=_label(17,TEXT)
	g.add_child(goal_text)
	# Subtitle, upper third, no box: just shadowed text.
	box=VBoxContainer.new()
	box.anchor_left=.5
	box.anchor_right=.5
	box.anchor_top=.17
	box.anchor_bottom=.17
	box.offset_left=-460
	box.offset_right=460
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	speaker=_label(13,GOLD)
	speaker.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(speaker)
	words=_label(21,TEXT)
	words.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_theme_constant_override("shadow_offset_y",2)
	words.add_theme_color_override("font_shadow_color",Color(0,0,0,.75))
	words.add_theme_constant_override("shadow_outline_size",8)
	box.add_child(words)
	# Context prompt that follows the target in the world.
	keys_row=PanelContainer.new()
	keys_row.add_theme_stylebox_override("panel",_pill(Color(.05,.055,.06,.55),Color(1,1,1,.12),12))
	keys_row.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(keys_row)
	keys_list=VBoxContainer.new()
	keys_list.add_theme_constant_override("separation",6)
	keys_row.add_child(keys_list)
	# New-skill card, right side.
	card=PanelContainer.new()
	card.add_theme_stylebox_override("panel",_pill(INK,Color(GOLD,.5),14))
	card.anchor_left=1.
	card.anchor_right=1.
	card.anchor_top=.30
	card.anchor_bottom=.30
	card.offset_left=-300
	card.offset_right=-24
	card.mouse_filter=Control.MOUSE_FILTER_IGNORE
	root.add_child(card)
	var c:=HBoxContainer.new()
	c.add_theme_constant_override("separation",12)
	card.add_child(c)
	card_icon=_label(30,GOLD)
	c.add_child(card_icon)
	var cv:=VBoxContainer.new()
	c.add_child(cv)
	var new_tag:=_label(11,GOLD)
	new_tag.text="새 기술"
	cv.add_child(new_tag)
	card_name=_label(18,TEXT)
	cv.add_child(card_name)
	card_desc=_label(13,DIM)
	card_desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	card_desc.custom_minimum_size=Vector2(190,0)
	cv.add_child(card_desc)
	# Small chevron at the screen edge toward an off-screen target.
	arrow=_label(26,GOLD)
	arrow.text="›"
	root.add_child(arrow)
	_hide_all()

func _pill(fill:Color,edge:Color,radius:int) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left=16
	s.content_margin_right=16
	s.content_margin_top=7
	s.content_margin_bottom=7
	s.shadow_color=Color(0,0,0,.25)
	s.shadow_size=6
	return s

func _label(size:int,color:Color) -> Label:
	var l:=Label.new()
	l.add_theme_font_override("font",font)
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l

func clear() -> void:
	queue.clear()
	line={}
	player_at=Vector3.INF
	beacon_at=Vector3.INF
	if beacon!=null: beacon.hide()
	if built: _hide_all()

func _hide_all() -> void:
	box.hide()
	box.modulate.a=0.
	keys_row.hide()
	keys_alpha=0.
	goal_panel.hide()
	card.hide()
	card_left=0.
	arrow.hide()

# --- Subtitles -------------------------------------------------------------------
# Lines never stop the game. `wait` only keeps an important line up longer.

func say(who:String,text:String,wait:=false) -> void:
	_ensure()
	queue.append({"who":who,"text":text,"wait":wait})
	if line.is_empty(): _next()

func say_now(who:String,text:String,wait:=false) -> void:
	queue.clear()
	line={}
	say(who,text,wait)

func busy() -> bool:
	return not line.is_empty() or not queue.is_empty()

func waiting() -> bool:
	return false

# Enter skips to the next line.
func advance() -> void:
	if not line.is_empty(): _next()

func _next() -> void:
	if queue.is_empty():
		line={}
		return
	line=queue.pop_front()
	shown=0.
	hold=0.
	speaker.text=line.who if line.who!="안내" else ""
	speaker.visible=speaker.text!=""
	var text:String=line.text
	words.text=("“%s”" % text) if line.who=="거인" else text
	words.add_theme_font_size_override("font_size",24 if line.who=="" else 21)
	words.add_theme_color_override("font_color",GOLD.lightened(.35) if line.who=="거인" else TEXT)
	box.show()

# --- Objective strip -------------------------------------------------------------

func set_goal(title:String,items:Array) -> void:
	_ensure()
	var text:String=items[0][0] if not items.is_empty() else ""
	var changed:=goal_text.text!=text or goal_title.text!=title.to_upper()
	goal_title.text=title.to_upper()
	goal_text.text=text
	goal_panel.show()
	if changed and goal_title.text!="":
		if goal_tween: goal_tween.kill()
		goal_panel.modulate.a=0.
		goal_panel.offset_top=-10
		goal_tween=create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
		goal_tween.tween_property(goal_panel,"modulate:a",1.,.35)
		goal_tween.tween_property(goal_panel,"offset_top",16.,.35)

func complete_flash() -> void:
	if not built: return
	goal_text.text="✓  "+goal_text.text
	if goal_tween: goal_tween.kill()
	goal_panel.modulate=Color(1.5,1.4,1.,1.)
	goal_tween=create_tween()
	goal_tween.tween_property(goal_panel,"modulate",Color.WHITE,.5)
	keys_alpha=0.

# --- Context prompts -------------------------------------------------------------
# prompts: ["키|설명", ...]. 좌클릭/우클릭(+유지) become mouse icons, the rest key caps.

func set_keys(prompts:Array) -> void:
	_ensure()
	for c in keys_list.get_children():
		keys_list.remove_child(c)
		c.queue_free()
	for p in prompts:
		var parts:=String(p).split("|")
		var key:=parts[0].strip_edges()
		var row:=HBoxContainer.new()
		row.add_theme_constant_override("separation",8)
		row.mouse_filter=Control.MOUSE_FILTER_IGNORE
		for token in key.split("→"):
			token=token.strip_edges()
			if token.begins_with("좌클릭") or token.begins_with("우클릭"):
				row.add_child(MouseIcon.new(1 if token.begins_with("좌") else 2,token.contains("유지")))
				if token.contains("유지"):
					var hold_tag:=_label(12,DIM)
					hold_tag.text="길게"
					row.add_child(hold_tag)
			elif token=="떼기":
				var tag:=_label(12,DIM)
				tag.text="→ 떼기"
				row.add_child(tag)
			elif token=="커서":
				var fist:=_label(20,TEXT)
				fist.text="✊"
				row.add_child(fist)
			else:
				row.add_child(KeyCap.new(token.replace(" 유지","").replace("스페이스","Space"),font))
				if token.contains("유지"):
					var held:=_label(12,DIM)
					held.text="길게"
					row.add_child(held)
		if parts.size()>1:
			var what:=_label(15,TEXT)
			what.text=parts[1]
			row.add_child(what)
		keys_list.add_child(row)
	keys_row.visible=not prompts.is_empty()
	keys_row.reset_size()
	keys_alpha=0.

func show_card(icon:String,title:String,key:String,desc:String) -> void:
	_ensure()
	card_icon.text=icon
	card_name.text="%s   [%s]" % [title,key]
	card_desc.text=desc
	card_left=4.
	card.show()
	card.modulate.a=0.
	card.offset_left=-260
	var t:=create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	t.tween_property(card,"modulate:a",1.,.3)
	t.tween_property(card,"offset_left",-300.,.3)

# --- World marker ----------------------------------------------------------------

func set_beacon(at:Vector3,scale:=1.0) -> void:
	beacon_at=at
	beacon_scale=scale
	if at!=Vector3.INF: _build_beacon()
	if beacon!=null: beacon.visible=at!=Vector3.INF

# A thin ring on the floor with a soft inner disc, at the giant's scale.
func make_beacon(parent:Node3D) -> void:
	beacon_parent=parent

func _build_beacon() -> void:
	if beacon!=null or beacon_parent==null: return
	var parent:=beacon_parent
	beacon=Node3D.new()
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color=Color(GOLD,.85)
	mat.no_depth_test=true
	var ring:=MeshInstance3D.new()
	var torus:=TorusMesh.new()
	torus.inner_radius=.46
	torus.outer_radius=.5
	torus.rings=48
	torus.ring_segments=4
	ring.mesh=torus
	ring.material_override=mat
	ring.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(ring)
	var disc:=MeshInstance3D.new()
	var plane:=CylinderMesh.new()
	plane.top_radius=.46
	plane.bottom_radius=.46
	plane.height=.002
	disc.mesh=plane
	var soft:StandardMaterial3D=mat.duplicate()
	soft.albedo_color=Color(GOLD,.12)
	disc.material_override=soft
	disc.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	beacon.add_child(disc)
	parent.add_child(beacon)
	beacon.visible=beacon_at!=Vector3.INF

# --- Per frame -------------------------------------------------------------------

func tick(dt:float,camera:Camera3D) -> void:
	if not built: return
	clock+=dt
	# Subtitle: fade in, hold for its reading time, fade out.
	if not line.is_empty():
		hold+=dt
		var length:=String(line.text).length()
		var life:=(2.6 if line.wait else 1.6)+length*.055
		shown=length
		box.modulate.a=clampf(minf(hold/.25,(life-hold)/.35),0.,1.)
		if hold>=life: _next()
	if line.is_empty(): box.modulate.a=0.
	box.visible=box.modulate.a>.01
	if card_left>0.:
		card_left-=dt
		if card_left<=.4: card.modulate.a=maxf(0.,card_left/.4)
		if card_left<=0.: card.hide()
	if camera==null: return
	var view:=get_viewport().get_visible_rect().size
	# The prompt sits beside its target (or the giant) and eases toward it.
	if keys_row.visible:
		# Beside the target while it is on screen, otherwise beside the giant.
		var anchor:=beacon_at
		if anchor==Vector3.INF or not Rect2(Vector2.ZERO,view).grow(-40.).has_point(camera.unproject_position(anchor)): anchor=player_at
		keys_alpha=minf(1.,keys_alpha+dt*3.)
		keys_row.modulate.a=keys_alpha
		if anchor!=Vector3.INF:
			var at:=camera.unproject_position(anchor)+Vector2(34,-keys_row.size.y*.5)
			at=at.clamp(Vector2(12,80),view-keys_row.size-Vector2(12,12))
			keys_row.position=keys_row.position.lerp(at,1.-exp(-dt*10.)) if keys_alpha>.1 else at
		else:
			keys_row.position=Vector2(view.x*.5-keys_row.size.x*.5,view.y*.72)
	if beacon==null: return
	if beacon_at==Vector3.INF:
		beacon.hide()
		arrow.hide()
		return
	beacon.show()
	beacon.position=beacon_at+Vector3.UP*.01*beacon_scale
	beacon.scale=Vector3(1,.3,1)*beacon_scale*(1.+.05*sin(clock*3.))
	var screen:=camera.unproject_position(beacon_at)
	var margin:=40.
	var inside:=Rect2(Vector2(margin,margin),view-Vector2(margin,margin)*2.).has_point(screen)
	arrow.visible=not inside
	if not inside:
		var centre:=view*.5
		var dir:=(screen-centre).normalized()
		var edge:=centre+dir*minf((view.x*.5-margin)/maxf(.001,absf(dir.x)),(view.y*.5-margin)/maxf(.001,absf(dir.y)))
		arrow.pivot_offset=arrow.size*.5
		arrow.position=edge-arrow.size*.5
		arrow.rotation=dir.angle()
