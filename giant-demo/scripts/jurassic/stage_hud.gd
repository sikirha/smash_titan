extends "res://scripts/brawl/brawl_hud.gd"
# Fight HUD plus what a journey needs: the goal of the moment, spoken lines, a
# ruler that shows how the giant measures up, a pointer to the next rival, and
# the growth nodes (Tab).

signal node_bought(id:String)

const GrowthTree := preload("res://scripts/growth_tree.gd")
const Growth := preload("res://scripts/growth.gd")

var stage
var growth
var speech := ""
var speech_left := 0.
var speech_age := 0.
var queue := []
var card := ""
var card_sub := ""
var card_left := 0.
var flash_white := 0.
var blackout := 0.              # 1 = the picture has gone dark
var black_card := ""           # and what stands in the dark
var card_open := false          # end card showing
var can_resume := false
var time := 0.
var continue_btn:Button
var fresh_btn:Button
var tree_panel:Control
var tree
var tree_detail:Label
var tree_totals:Label
var tree_buy:Button
var tree_pick := ""
var end_card:Control

func line(text:String,seconds:float) -> void:
	if speech_left>.6 and speech!="": queue.append([text,seconds])
	else: _speak(text,seconds)

func _speak(text:String,seconds:float) -> void:
	speech=text
	speech_left=seconds
	speech_age=0.

func clear_lines(card_too:=true) -> void:
	queue.clear()
	speech=""
	speech_left=0.
	if card_too: card_left=0.

func title_card(top:String,name:String) -> void:
	card=name
	card_sub=top
	card_left=3.4

static func weight(m:float) -> String:
	if m<1.: return "%d g" % maxi(1,roundi(m*1000.))
	if m<100.: return "%.1f kg" % m
	if m<1000.: return "%d kg" % roundi(m)
	if m<1e7: return "%.1f t" % (m/1000.)
	return "%.1f만 t" % (m/1e7) if m<1e9 else "%d만 t" % roundi(m/1e7)

func _height(f) -> String:
	return tall(f.h)

func _weight(f) -> String:
	# People are light only next to the size law of giants; their weight says nothing.
	return "" if f.has_method("person") and f.person() and stage.era in ["medieval","egypt"] else "  ·  "+weight(f.mass)

static func tall(h:float) -> String:
	if h<1.: return "%d cm" % roundi(h*100.)
	if h<100.: return "%.1f m" % h
	return "%d m" % roundi(h) if h<999.5 else "%.2f km" % (h/1000.)

func refresh(dt:float) -> void:
	time+=dt
	speech_left-=dt
	speech_age+=dt
	if speech_left<=0.:
		speech=""
		if not queue.is_empty():
			var next:Array=queue.pop_front()
			_speak(next[0],next[1])
	card_left=maxf(0.,card_left-dt)
	flash_white=maxf(0.,flash_white-dt*.9)
	super.refresh(dt)

func _draw_hud() -> void:
	if hero==null or menu.visible or card_open or growth_open(): return
	var view:=canvas.size
	if stage.scene!="":
		_bars_of_film(view)
		_speech(view,view.y-22.)
		if flash_white>0.: canvas.draw_rect(Rect2(Vector2.ZERO,view),Color(1.,.96,.86,clampf(flash_white*1.3,0.,1.)))
		if blackout>0.:
			canvas.draw_rect(Rect2(Vector2.ZERO,view),Color(0,0,0,clampf(blackout,0.,1.)))
			_text(Vector2(0,view.y*.5),black_card,30,Color(CREAM,smoothstep(.7,1.,blackout)),HORIZONTAL_ALIGNMENT_CENTER,view.x)
		_text(Vector2(view.x-150,34),"Enter 건너뛰기",15,Color(CREAM,.7))
		return
	var hint:=hint_text
	hint_text=""
	super._draw_hud()
	hint_text=hint
	_ruler(view)
	_goal(view)
	_pointer(view)
	_speech(view,view.y-112.)
	if hero.state=="lock" and hero.lock_with!=null: _contest(view)
	if hint!="":
		var len_:=bold.get_string_size(hint,HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
		var box:=Rect2((view.x-len_)*.5-18,view.y-58,len_+36,36)
		canvas.draw_rect(box,Color(INK,.72))
		_text(Vector2(box.position.x+18,view.y-33),hint,18,CREAM)
	if card_left>0.:
		var a:=smoothstep(0.,.7,card_left)*(1.-smoothstep(2.9,3.4,card_left))
		_text(Vector2(0,view.y*.29),card_sub,22,Color(HIT,a),HORIZONTAL_ALIGNMENT_CENTER,view.x)
		_text(Vector2(0,view.y*.29+50),card,46,Color(CREAM,a),HORIZONTAL_ALIGNMENT_CENTER,view.x)

func edible(p) -> bool:
	return not p.lost and p.worth>0. and 2.*p.r<1.3*hero.h

func map_marks() -> Array:
	var out:=super.map_marks()
	if stage.lesson>=0 or not stage.busy_chapter(): return out
	var best=null
	for b in stage.targets():
		if best==null or b.at().distance_to(hero.at())<best.at().distance_to(hero.at()): best=b
	if best!=null: out.append({"kind":"goal","at":best.at(),"size":best.h/hero.h,"label":tall(best.at().distance_to(hero.at()))})
	return out

# Who is winning a contest of strength, and how far it still is.
func _contest(view:Vector2) -> void:
	var lead:float=clampf((hero.lock_meter-hero.lock_with.lock_meter)/.6,-1.,1.)
	var w:=360.
	var box:=Rect2((view.x-w)*.5,view.y*.70,w,20)
	canvas.draw_rect(box.grow(4.),Color(INK,.85))
	canvas.draw_rect(Rect2(box.position,Vector2(w*(.5+.5*lead),20)),Color("#4fbf9f"))
	canvas.draw_rect(Rect2(box.position+Vector2(w*(.5+.5*lead),0),Vector2(w*(.5-.5*lead),20)),Color("#d4644c"))
	canvas.draw_line(Vector2(view.x*.5,box.position.y-6),Vector2(view.x*.5,box.end.y+6),CREAM,2.)
	_text(Vector2(0,box.position.y-12),"힘겨루기!",26,HIT,HORIZONTAL_ALIGNMENT_CENTER,view.x)

func _bars_of_film(view:Vector2) -> void:
	canvas.draw_rect(Rect2(0,0,view.x,view.y*.085),Color.BLACK)
	canvas.draw_rect(Rect2(0,view.y*.915,view.x,view.y*.085),Color.BLACK)

func _speech(view:Vector2,y:float) -> void:
	if speech=="": return
	var a:=minf(clampf(speech_age*5.,0.,1.),clampf(speech_left*3.,0.,1.))
	if stage.words.get("bright",false) and stage.scene=="":
		var w:=bold.get_string_size(speech,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x+36.
		canvas.draw_rect(Rect2((view.x-w)*.5,y-27,w,39),Color(INK,.50*a))
	_text(Vector2(0,y),speech,23,Color(CREAM,a),HORIZONTAL_ALIGNMENT_CENTER,view.x)

func _goal(view:Vector2) -> void:
	var text:String=stage.goal_text()
	if text=="": return
	var keys:Array=stage.goal_keys()
	var size:=20
	var w:=bold.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	var chips:=0.
	for k in keys: chips+=_chip_width(k)+6.
	if chips>0.: chips+=8.
	var x:=(view.x-w-chips)*.5
	var y:=30.
	canvas.draw_rect(Rect2(x-18,y-4,w+chips+36,42),Color(INK,.66))
	for k in keys:
		var cw:=_chip_width(k)
		var pulse:=.5+.5*sin(time*5.)
		canvas.draw_rect(Rect2(x,y+3,cw,28),Color("#f6e3b4").lerp(Color.WHITE,pulse*.5))
		canvas.draw_string(bold,Vector2(x,y+24),k,HORIZONTAL_ALIGNMENT_CENTER,cw,17,INK)
		x+=cw+6.
	if chips>0.: x+=8.
	_text(Vector2(x,y+25),text,size,CREAM)
	var share:float=stage.goal_share()
	if share>=0.:
		var full:=w+chips+36.
		canvas.draw_rect(Rect2((view.x-full)*.5,y+38,full,5),Color(INK,.8))
		canvas.draw_rect(Rect2((view.x-full)*.5,y+38,full*share,5),HIT)
	var more:String=stage.status_text()
	if more!="":
		var wide:=bold.get_string_size(more,HORIZONTAL_ALIGNMENT_LEFT,-1,16).x+24.
		canvas.draw_rect(Rect2((view.x-wide)*.5,y+48,wide,25),Color(INK,.55))
		_text(Vector2(0,y+66),more,16,CREAM,HORIZONTAL_ALIGNMENT_CENTER,view.x)

func _chip_width(k:String) -> float:
	return maxf(28.,bold.get_string_size(k,HORIZONTAL_ALIGNMENT_LEFT,-1,17).x+18.)

func _ruler_y(h:float,top:float,bottom:float) -> float:
	return lerpf(bottom,top,clampf(log(h/stage.ruler[0])/log(stage.ruler[1]/stage.ruler[0]),0.,1.))

# Everybody's height on one line: the next rival above, the beaten ones below.
func _ruler(view:Vector2) -> void:
	var x:=view.x-34.
	var top:=view.y*.34
	var bottom:=view.y-46.
	if stage.words.get("bright",false): canvas.draw_rect(Rect2(x-118,top-20,142,bottom-top+32),Color(INK,.42))
	canvas.draw_line(Vector2(x,top),Vector2(x,bottom),Color(INK,.7),7.)
	canvas.draw_line(Vector2(x,top),Vector2(x,bottom),Color(CREAM,.55),2.)
	var tallest:={}
	for a in stage.animals:
		if a.role!="": tallest[a.role]=maxf(tallest.get(a.role,0.),stage.stature(a.kind)*.1*pow(a.mass,.4))
	tallest.merge(stage.landmarks())
	for role in tallest:
		var f:float=tallest[role]
		var y:=_ruler_y(f,top,bottom)
		var i:int=stage._index(role)
		var done:bool=i<stage.chapter
		var now:bool=i==stage.chapter
		var c:=Color(GOOD,.75) if done else (HIT if now else Color(CREAM,.6))
		canvas.draw_circle(Vector2(x,y),5. if now else 4.,c)
		_text(Vector2(x-172,y+5),("✓ " if done else "")+stage.words.short[role]+(" "+tall(f) if now else ""),17 if now else 15,c,HORIZONTAL_ALIGNMENT_RIGHT,160)
	var me:=_ruler_y(hero.h,top,bottom)
	canvas.draw_colored_polygon(PackedVector2Array([Vector2(x+3,me),Vector2(x+17,me-9),Vector2(x+17,me+9)]),Color("#53ffd8"))
	canvas.draw_line(Vector2(x-7,me),Vector2(x+6,me),Color("#53ffd8"),3.)

func _pointer(view:Vector2) -> void:
	if stage.lesson>=0 or not stage.busy_chapter(): return
	var best=null
	for b in stage.targets():
		if best==null or b.at().distance_to(hero.at())<best.at().distance_to(hero.at()): best=b
	if best==null or best in rivals: return
	var ready_:bool=hero.mass>=stage.chapters[stage.chapter].ready
	var c:=HIT if ready_ else Color(CREAM,.55)
	var at:Vector3=best.position+Vector3.UP*best.h*1.25
	var p:=camera.unproject_position(at)
	var behind:=camera.is_position_behind(at)
	var frame:=Rect2(Vector2(90,110),view-Vector2(300,240))
	if behind or not frame.has_point(p):
		var mid:=view*.5
		var local:Vector3=camera.global_transform.affine_inverse()*at
		var dir:=Vector2(local.x,-local.y if not behind else absf(local.y)+absf(local.z)).normalized()
		var k:=minf((frame.size.x*.5)/maxf(.001,absf(dir.x)),(frame.size.y*.5)/maxf(.001,absf(dir.y)))
		p=(mid+dir*k).clamp(frame.position,frame.end)
		var side:=dir.orthogonal()
		canvas.draw_colored_polygon(PackedVector2Array([p+dir*20,p-dir*6+side*12,p-dir*6-side*12]),c)
		p-=dir*22
	else:
		p.y-=10.+4.*sin(time*4.)
		canvas.draw_colored_polygon(PackedVector2Array([p+Vector2(0,12),p+Vector2(11,-6),p+Vector2(-11,-6)]),c)
		p.y-=16
	_text(p+Vector2(-120,0),"%s  %s" % [stage.words.short[stage.chapters[stage.chapter].id],tall(best.at().distance_to(hero.at()))],15,c,HORIZONTAL_ALIGNMENT_CENTER,240)

# --- menus ------------------------------------------------------------------------------------------

func _panel(host:Control) -> VBoxContainer:
	var center:=CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	host.add_child(center)
	var panel:=PanelContainer.new()
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#26302b")
	box.set_corner_radius_all(10)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel",box)
	center.add_child(panel)
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",12)
	panel.add_child(rows)
	return rows

func _cover() -> ColorRect:
	var c:=ColorRect.new()
	c.color=Color(.07,.09,.08,.58)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(c)
	return c

func _build_menu() -> void:
	menu=_cover()
	var rows:=_panel(menu)
	menu_title=_label(stage.words.title,32,CREAM)
	rows.add_child(menu_title)
	rows.add_child(_label(stage.words.intro,17,Color("#dfe6d2")))
	rows.add_child(_label("WASD 이동  ·  마우스 겨누기, 휠 거리  ·  좌클릭 주먹, 길게 밀기, 달리며 누르고 있기: 팔 뻗고 달리기  ·  우클릭 발차기, 달리는 중엔 태클\nR 잡기: 커서로 가리킨 곳. 꼬리는 손에 쥐고, 다리·허리·등·목에는 매달려요. 정면은 이빨에 막히니 옆이나 뒤로, 물기가 빗나갔거나 휘청일 때는 앞에서 머리  ·  C 놓기\n잡고 때려 바를 비우면 기절해요. 그때 E 머리 내려찍기, 우클릭 꾹 돌려 던져 나무에 박기, 올라탄 채면 E 두 주먹 마무리\n꼬리를 쥐면 Q로 버티며 마우스를 좌우로 크게 당겨 넘어뜨리고, 우클릭을 누르고 있다가 떼면 돌려 던져요\nE 덮치기, 꾹 누르면 높이. 공중에서 좌클릭 두 주먹, 우클릭 두 발 차기, R 붙잡기. 바위 위에서 뛰면 더 세요  ·  Q 막기  ·  F 손에 든 작은 상대 삼키기, 남의 음식 훔쳐 먹기  ·  1 내려찍기  ·  2 3 스킬  ·  Tab 성장 노드\n질량이 곧 체력이에요. 맞으면 작아지고, 먹거나 살점을 흡수하면 다시 커져요. 훨씬 작은 상대는 밟고 지나가요."+stage.words.tips,15,Color("#cfd6c4")))
	var eras:=HBoxContainer.new()
	eras.add_theme_constant_override("separation",10)
	rows.add_child(eras)
	eras.add_child(_label("시대",17,CREAM))
	var done:Array=stage.cleared()
	for e in stage.ERAS:
		var b:=_button(("✓ " if e.id in done else "")+e.name)
		b.disabled=e.id==stage.era
		b.pressed.connect(func(): get_tree().change_scene_to_file(e.scene))
		eras.add_child(b)
	var foot:=HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	rows.add_child(foot)
	resume_btn=_button("계속하기   Esc")
	resume_btn.pressed.connect(func(): resume_requested.emit())
	foot.add_child(resume_btn)
	continue_btn=_button("이어하기   Enter")
	continue_btn.pressed.connect(func(): start_requested.emit({}))
	foot.add_child(continue_btn)
	fresh_btn=_button("처음부터")
	fresh_btn.pressed.connect(func(): start_requested.emit({"fresh":true}))
	foot.add_child(fresh_btn)
	var back:=_button("기존 게임으로")
	back.pressed.connect(func(): leave_requested.emit())
	foot.add_child(back)

func open(title:String,resume:bool) -> void:
	can_resume=resume
	menu_title.text=title
	resume_btn.visible=resume
	continue_btn.visible=not resume and not stage.saved().is_empty()
	fresh_btn.text="처음부터" if resume or continue_btn.visible else "시작   Enter"
	if end_card!=null: end_card.hide()
	card_open=false
	menu.show()
	canvas.queue_redraw()

func close() -> void:
	super.close()
	card_open=false
	if end_card!=null: end_card.hide()

func begin() -> void:
	if can_resume: resume_requested.emit()
	elif continue_btn.visible: start_requested.emit({})
	else: start_requested.emit({"fresh":true})

func go_on() -> void:
	if card_open and stage.words.next_scene!="": get_tree().change_scene_to_file(stage.words.next_scene)

func victory() -> void:
	card_open=true
	if end_card!=null: end_card.queue_free()
	end_card=_cover()
	var rows:=_panel(end_card)
	rows.add_child(_label(stage.words.end,34,CREAM))
	rows.add_child(_label(stage.words.grown % tall(hero.h),19,HIT))
	var minutes:=int(stage.stats.time/60.)
	rows.add_child(_label("걸린 시간  %d분 %d초\n몸무게  %s\n%s  %d\n먹은 것  %d\n다시 일어난 횟수  %d" % [minutes,int(stage.stats.time)%60,weight(hero.mass),stage.words.kills,stage.kills,stage.eaten,stage.defeats],18,Color("#dfe6d2")))
	rows.add_child(_label(stage.words.next_line,16,Color("#a9c3b4")))
	var foot:=HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	rows.add_child(foot)
	if stage.words.next_scene!="":
		var on:=_button(stage.words.next+"   Enter")
		on.pressed.connect(go_on)
		foot.add_child(on)
	var stay:=_button(stage.words.stay+"   Esc")
	stay.pressed.connect(func(): stage.roam_on())
	foot.add_child(stay)
	var again:=_button("처음부터 다시")
	again.pressed.connect(func(): start_requested.emit({"fresh":true}))
	foot.add_child(again)
	var back:=_button("기존 게임으로")
	back.pressed.connect(func(): leave_requested.emit())
	foot.add_child(back)
	canvas.queue_redraw()

# --- growth nodes -------------------------------------------------------------------------------------

func growth_open() -> bool:
	return tree_panel!=null and tree_panel.visible

func show_growth(on:bool) -> void:
	if not on:
		if tree_panel!=null: tree_panel.hide()
		return
	if tree_panel==null: _build_tree()
	tree_panel.show()
	_refresh_tree()
	canvas.queue_redraw()

func _build_tree() -> void:
	tree_panel=_cover()
	var rows:=_panel(tree_panel)
	rows.add_child(_label("성장 노드",28,CREAM))
	tree_totals=_label("",17,HIT)
	rows.add_child(tree_totals)
	tree=GrowthTree.new()
	tree.growth=growth
	rows.add_child(tree)
	tree_detail=_label("",16,Color("#dfe6d2"))
	tree_detail.custom_minimum_size=Vector2(0,48)
	rows.add_child(tree_detail)
	var foot:=HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	rows.add_child(foot)
	tree_buy=_button("열기")
	tree_buy.pressed.connect(func():
		node_bought.emit(tree_pick)
		_refresh_tree())
	foot.add_child(tree_buy)
	var back:=_button("돌아가기   Tab")
	back.pressed.connect(func(): stage.close_growth())
	foot.add_child(back)
	tree.node_chosen.connect(func(id):
		tree_pick=id
		_refresh_tree())

# The nodes were written for the older controls; name the keys of this mode.
const NOTES := {
	"quake":"1 · 땅을 내려찍어 주변을 밀어내고 사물을 부숴요",
	"inhale":"2 · 앞의 적과 먹을 것을 끌어당겨요",
	"headbutt":"잡은 상대에게 좌클릭 박치기가 35% 세져요",
	"eye_laser":"2 또는 3 · 겨눈 곳을 태우며 밀어내요",
	"quake_plus":"내려찍기 범위 +35%",
	"inhale_plus":"들이마시기 범위 +40%",
	"headbutt_plus":"박치기 피해 +60%",
	"laser_plus":"레이저 위력 +50%, 사거리 증가",
}

func _refresh_tree() -> void:
	tree.refresh()
	var parts:=[]
	for m in Growth.MATERIALS: parts.append("%s %s" % [Growth.MATERIAL_NAMES[m],Growth.amount_text(growth.totals[m])])
	tree_totals.text="모은 재료   "+"   ·   ".join(parts)
	var n:Dictionary=Growth.node_by_id(tree_pick)
	tree_buy.disabled=n.is_empty() or not growth.can_unlock(tree_pick)
	tree_detail.text="노드를 골라 보세요. 한번 연 노드는 다음 판에도 남아요." if n.is_empty() else "%s   ·   %s\n%s" % [n.name,GrowthTree.cost_text(n),NOTES.get(n.id,n.desc)]
