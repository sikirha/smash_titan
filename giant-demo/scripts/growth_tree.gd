extends Control
# 성장 노드 트리 화면. 가지마다 한 열, 단계마다 한 줄로 타일을 놓고 선행 노드에서 선을 잇는다.
# 타일 색: 개방됨(가지 색으로 채움) · 지금 개방 가능(밝은 테두리) · 재료 부족(흐린 테두리) · 잠김(회색).

signal node_chosen(id:String)

const Growth := preload("res://scripts/growth.gd")
const TILE := Vector2(150,58)
const GAP := Vector2(18,26)
const HEAD := 30.0
const LOCKED := Color("#5d6b66")
const CREAM := Color("#f9eed5")
const SUB := Color("#c0cec0")

var growth
var tiles := {}
var selected := ""

func _init() -> void:
	var tiers:=0
	for n in Growth.NODES: tiers=maxi(tiers,int(n.tier)+1)
	custom_minimum_size=Vector2(Growth.COLUMNS.size()*TILE.x+(Growth.COLUMNS.size()-1)*GAP.x,HEAD+tiers*TILE.y+(tiers-1)*GAP.y)
	mouse_filter=Control.MOUSE_FILTER_PASS
	for c in Growth.COLUMNS.size():
		var heading:=Label.new()
		heading.text=Growth.COLUMNS[c]
		heading.add_theme_font_size_override("font_size",14)
		heading.add_theme_color_override("font_color",column_tint(c))
		heading.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		heading.position=Vector2(c*(TILE.x+GAP.x),0)
		heading.size=Vector2(TILE.x,HEAD-6)
		add_child(heading)
	for n in Growth.NODES:
		var b:=Button.new()
		b.position=tile_origin(n)
		b.size=TILE
		b.custom_minimum_size=TILE
		b.clip_text=true
		b.add_theme_font_size_override("font_size",13)
		b.focus_mode=Control.FOCUS_NONE
		var id:String=n.id
		b.pressed.connect(func(): choose(id))
		b.mouse_entered.connect(func(): if selected.is_empty(): node_chosen.emit(id))
		add_child(b)
		tiles[id]=b

static func column_tint(c:int) -> Color:
	match c:
		0: return Growth.MATERIAL_COLORS.wood
		1: return Growth.MATERIAL_COLORS.protein
		2: return Growth.MATERIAL_COLORS.mineral
		4: return Growth.MATERIAL_COLORS.special
	return Color("#efc17f")

static func tile_origin(n:Dictionary) -> Vector2:
	return Vector2(int(n.col)*(TILE.x+GAP.x),HEAD+int(n.tier)*(TILE.y+GAP.y))

static func cost_text(n:Dictionary) -> String:
	var parts:=[]
	for m in n.cost: parts.append("%s %d" % [Growth.MATERIAL_NAMES[m],int(n.cost[m])])
	return " · ".join(parts) if not parts.is_empty() else "기본"

func choose(id:String) -> void:
	selected=id
	node_chosen.emit(id)
	refresh()

func _style(fill:Color, edge:Color, width:int) -> StyleBoxFlat:
	var s:=StyleBoxFlat.new()
	s.bg_color=fill
	s.border_color=edge
	s.set_border_width_all(width)
	s.set_corner_radius_all(6)
	s.content_margin_left=6
	s.content_margin_right=6
	return s

func refresh() -> void:
	if growth==null: return
	for n in Growth.NODES:
		var b:Button=tiles[n.id]
		var state:String=growth.node_state(n.id)
		var tint:=column_tint(int(n.col))
		var fill:=Color("#1d302c")
		var edge:=LOCKED
		var text_color:=SUB
		var width:=2
		match state:
			"owned":
				fill=tint.darkened(.45)
				edge=tint
				text_color=CREAM
			"open":
				edge=tint.lightened(.25)
				text_color=CREAM
				width=3
			"short":
				edge=tint.darkened(.35)
		if n.id==selected: width+=2
		var normal:=_style(fill,edge,width)
		var hover:=_style(fill.lightened(.08),edge.lightened(.2),width)
		b.add_theme_stylebox_override("normal",normal)
		b.add_theme_stylebox_override("hover",hover)
		b.add_theme_stylebox_override("pressed",hover)
		b.add_theme_color_override("font_color",text_color)
		b.add_theme_color_override("font_hover_color",CREAM)
		var second:String={"owned":"개방됨"}.get(state,cost_text(n))
		b.text=str(n.name)+"\n"+second
		b.tooltip_text=str(n.desc)
	queue_redraw()

func _draw() -> void:
	if growth==null: return
	for n in Growth.NODES:
		var box:=tile_origin(n)
		for r in n.requires:
			var from_node:=Growth.node_by_id(r)
			var from_box:=tile_origin(from_node)
			var lit:bool=growth.has(r)
			var color:=column_tint(int(n.col)) if lit else LOCKED
			color.a=.9 if lit else .55
			var width:=3. if lit else 2.
			var points:=PackedVector2Array()
			if int(n.tier)==int(from_node.tier):
				# Same row: side to side.
				var y:=box.y+TILE.y*.5
				var left:=from_box.x<box.x
				points=[Vector2(from_box.x+(TILE.x if left else 0.),y),Vector2(box.x+(0. if left else TILE.x),y)]
			elif int(n.col)==int(from_node.col):
				points=[from_box+Vector2(TILE.x*.5,TILE.y),box+Vector2(TILE.x*.5,0)]
			else:
				# Other branch: drop into the row gap, run along the column gap, then in from above.
				var start:=from_box+Vector2(TILE.x*.5,TILE.y)
				var end:=box+Vector2(TILE.x*.5,0)
				var lane:=box.x-GAP.x*.5 if box.x>from_box.x else box.x+TILE.x+GAP.x*.5
				var drop:=start.y+GAP.y*.5
				var over:=end.y-GAP.y*.5
				points=[start,Vector2(start.x,drop),Vector2(lane,drop),Vector2(lane,over),Vector2(end.x,over),end]
			draw_polyline(points,color,width)
