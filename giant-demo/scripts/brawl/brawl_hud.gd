extends CanvasLayer
# Only what a fight needs: two health bars, own grip strength while climbing,
# skill timers, the keys that work right now, words over heads, and the lean ring
# (drawn on the ground by LeanRing).

signal start_requested(choice:Dictionary)
signal resume_requested
signal leave_requested

const INK := Color("#1d2320")
const CREAM := Color("#fff3d6")
const GOOD := Color("#9be8b4")
const BAD := Color("#ff9d84")
const HIT := Color("#ffd46b")
const Moves := preload("res://scripts/brawl/brawl_moves.gd")
const MiniMap := preload("res://scripts/brawl/mini_map.gd")

var canvas:Control
var hero
var rivals := []
var camera:Camera3D
var words := []                 # {who, text, tone, age}
var hint_text := ""
var banner := ""
var banner_sub := ""
var menu:Control
var menu_title:Label
var resume_btn:Button
var pick := {"mode":"equal","level":.5,"upper":.5,"skills":["inhale","laser"]}
var groups := {}
var bold:Font
var shown_hp := {}
var map := MiniMap.new()
var stage_world                 # houses and such for the map
var slam_key := "1"
var skill_keys := ["2","3"]
var by_weight := true           # weight is life: the bar shows what is left of the body

func _ready() -> void:
	var f:=FontVariation.new()
	f.base_font=ThemeDB.fallback_font
	f.variation_embolden=1.
	bold=f
	canvas=Control.new()
	canvas.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.draw.connect(_draw_hud)
	add_child(canvas)
	_build_menu()

func say(who,text:String,tone:String) -> void:
	for w in words:
		if w.who==who and w.text==text and w.age<.5: return
	var lane:=0
	for w in words:
		if w.who==who and w.age<.45: lane+=1
	words.append({"who":who,"text":text,"tone":tone,"age":0.,"lane":lane})

func refresh(dt:float) -> void:
	for w in words: w.age+=dt
	words=words.filter(func(w): return w.age<1.25 and is_instance_valid(w.who))
	for f in [hero]+rivals:
		if f==null: continue
		var id:int=f.get_instance_id()
		shown_hp[id]=move_toward(shown_hp.get(id,f.hp),f.hp,dt*45.) if shown_hp.get(id,f.hp)>f.hp else f.hp
	canvas.queue_redraw()

func _text(at:Vector2,text:String,size:int,color:Color,align:=HORIZONTAL_ALIGNMENT_LEFT,width:=-1.) -> void:
	canvas.draw_string_outline(bold,at,text,align,width,size,6,Color(INK,.85*color.a))
	canvas.draw_string(bold,at,text,align,width,size,color)

func _bar(rect:Rect2,value:float,trail:float,color:Color) -> void:
	canvas.draw_rect(rect.grow(3.),Color(INK,.78))
	canvas.draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(trail,0.,1.),rect.size.y)),Color("#fff0c8",.75))
	canvas.draw_rect(Rect2(rect.position,Vector2(rect.size.x*clampf(value,0.,1.),rect.size.y)),color)

func _draw_hud() -> void:
	if hero==null or menu.visible: return
	var view:=canvas.size
	var w:=minf(360.,view.x*.32)
	_text(Vector2(26,36),"나  ·  %s%s" % [_height(hero),_weight(hero)],19,CREAM)
	_bar(Rect2(28,46,w,17),hero.hp/hero.max_hp,shown_hp.get(hero.get_instance_id(),hero.hp)/hero.max_hp,Color("#4fbf9f"))
	if hero.state=="climb" or hero.stamina<99.:
		_text(Vector2(28,92),"매달리는 힘",14,CREAM if hero.stamina>25. else BAD)
		_bar(Rect2(112,81,w-84,10),hero.stamina/100.,hero.stamina/100.,Color("#e8c25a") if hero.stamina>25. else Color("#e06a4a"))
	for i in rivals.size():
		var r=rivals[i]
		var y:=36.+i*50.
		_text(Vector2(view.x-28-w,y),"%s  ·  %s%s" % [r.title,_height(r),_weight(r)],19,CREAM,HORIZONTAL_ALIGNMENT_RIGHT,w)
		_bar(Rect2(view.x-28-w,y+10,w,17),r.hp/r.max_hp,shown_hp.get(r.get_instance_id(),r.hp)/r.max_hp,Color("#d4644c"))
	_skills(view)
	map.draw(canvas,bold,Vector2(28.+MiniMap.SIZE,view.y-108.-MiniMap.SIZE),hero,map_marks())
	_energy()
	_grapple()
	if hint_text!="":
		var size:=18
		var len_:=bold.get_string_size(hint_text,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
		var box:=Rect2((view.x-len_)*.5-18,view.y-58,len_+36,36)
		canvas.draw_rect(box,Color(INK,.72))
		_text(Vector2(box.position.x+18,view.y-33),hint_text,size,CREAM)
	for word in words:
		var at:Vector3=word.who.head_point()+Vector3.UP*word.who.h*.14
		if camera.is_position_behind(at): continue
		var p:=camera.unproject_position(at)-Vector2(0,26.*word.age+26.*word.lane)
		p=p.clamp(Vector2(150,110),view-Vector2(150,90))
		var a:=1.-smoothstep(.85,1.25,word.age)
		var tone:Color={"good":GOOD,"bad":BAD,"hit":HIT}.get(word.tone,CREAM)
		tone.a=a
		var pop:=1.+.35*(1.-smoothstep(0.,.12,word.age))
		_text(p-Vector2(200,0),word.text,int(24*pop),tone,HORIZONTAL_ALIGNMENT_CENTER,400)
	if banner!="":
		_text(Vector2(0,view.y*.30),banner,54,CREAM,HORIZONTAL_ALIGNMENT_CENTER,view.x)
		_text(Vector2(0,view.y*.30+42),banner_sub,20,HIT,HORIZONTAL_ALIGNMENT_CENTER,view.x)

# What the map shows; a journey adds where to go next.
func map_marks() -> Array:
	var out:=[]
	if hero.arena==null: return out
	if stage_world!=null:
		for house in stage_world.houses:
			if not house.down: out.append({"kind":"house","at":house.at})
	var reach:float=MiniMap.REACH*hero.h
	for p in hero.arena.props:
		if p.gone or p.held_by!=null or not edible(p): continue
		var at:=Vector2(p.position.x,p.position.z)
		if at.distance_to(hero.at())<reach: out.append({"kind":"food","at":at})
	for f in hero.arena.foes(hero):
		out.append({"kind":"foe","at":f.at(),"band":hero.arena.threat_band(hero,f),"size":f.h/hero.h})
	return out

func edible(p) -> bool:
	return p.food>0. or p.flesh>0.

# The energy of the run, right under the runner's feet.
func _energy() -> void:
	if hero.rush<.04 or hero.state not in ["move","arm","slide"] or camera.is_position_behind(hero.position): return
	var p:=camera.unproject_position(hero.position)+Vector2(-55,16)
	var hot:bool=hero.charged or hero.state=="slide"
	_bar(Rect2(p,Vector2(110,8)),hero.rush,0.,Color("#ff8a3d") if hot else Color("#e8c25a"))
	# Where the shoulder drops.
	var x:float=p.x+110.*hero.CHARGE_ON
	canvas.draw_line(Vector2(x,p.y-2),Vector2(x,p.y+10),CREAM,2.)
	if hero.charged: _text(p+Vector2(-45,28),"어깨치기!",17,Color("#ffb070"),HORIZONTAL_ALIGNMENT_CENTER,200)

# Over the head of whoever is held or sat on: how near it is to getting loose. Blows
# push it back, and once it is empty the body hangs there out cold.
func _grapple() -> void:
	var foe=null
	var free_:=0.
	var text:="풀려나는 힘"
	if hero.state in ["hold","finish"] and hero.carry!=null and is_instance_valid(hero.carry) and hero.carry.has_method("take_blow") and not hero.light_load():
		foe=hero.carry
		free_=1.-hero.grip
	elif hero.state=="mount" and hero.spent and hero.pinning!=null and is_instance_valid(hero.pinning):
		foe=hero.pinning
		free_=clampf(foe.pin_escape*.6+.4*(1.-foe.pummel),0.,1.)
	elif hero.state=="held" and hero.holder!=null and is_instance_valid(hero.holder):
		foe=hero
		free_=1.-hero.holder.grip
		text="빠져나오기"
	if foe==null or not foe.alive(): return
	var at:Vector3=foe.head_point()+Vector3.UP*foe.h*.16
	if camera.is_position_behind(at): return
	var view:=canvas.size
	var p:=camera.unproject_position(at).clamp(Vector2(110,150),view-Vector2(110,130))
	if foe.limp>0.:
		for i in 5:
			var a:=TAU*i/5.+Time.get_ticks_msec()*.005
			_star(p+Vector2(cos(a)*46.,sin(a)*12.-4.),9.+2.*sin(a),HIT)
		_bar(Rect2(p+Vector2(-50,18),Vector2(100,7)),foe.limp/foe.DAZE,0.,HIT)
		_text(p+Vector2(-100,-22),"기절!",24,HIT,HORIZONTAL_ALIGNMENT_CENTER,200)
		return
	var mine:bool=foe==hero
	var color:=(GOOD if mine else (BAD if free_>.7 else Color("#e8c25a")))
	_bar(Rect2(p+Vector2(-80,0),Vector2(160,13)),free_,0.,color)
	_text(p+Vector2(-100,-8),text,16,CREAM,HORIZONTAL_ALIGNMENT_CENTER,200)
	if hero.state=="mount": _answer(p)

# What the animal under the knees is up to, and the one key that answers it.
func _answer(p:Vector2) -> void:
	var prey=hero.pinning
	if not "tussle" in prey or prey.tussle==null or prey.tussle.what=="" or prey.limp>0.: return
	var fight=prey.tussle
	var at:=p+Vector2(0,-62)
	if fight.what=="buck":
		var key:String=camera.key_against(fight.dir)
		var done:=clampf(fight.leaned/fight.LEAN,0.,1.)
		var way:Vector2={"A":Vector2.LEFT,"D":Vector2.RIGHT,"W":Vector2.UP,"S":Vector2.DOWN}[key]
		at+=way*(5.+5.*sin(Time.get_ticks_msec()*.02))
		canvas.draw_arc(at,34.,-PI*.5,-PI*.5+TAU*done,32,GOOD,6.,true)
		_cap(at,key,GOOD if done>=1. else CREAM)
		canvas.draw_colored_polygon(PackedVector2Array([at+way*60.,at+way*42.+way.orthogonal()*12.,at+way*42.-way.orthogonal()*12.]),CREAM)
	else:
		# The ring closes on the mark; from there on a fist stops the jaws.
		var ready:bool=fight.open_to_fist()
		canvas.draw_arc(at,lerpf(66.,30.,clampf(fight.t/fight.OPEN,0.,1.)),0.,TAU,40,BAD if not ready else HIT,5.,true)
		_cap(at,"좌클릭",HIT if ready else CREAM)

func _cap(at:Vector2,key:String,color:Color) -> void:
	var w:=maxf(44.,bold.get_string_size(key,HORIZONTAL_ALIGNMENT_LEFT,-1,22).x+18.)
	canvas.draw_rect(Rect2(at-Vector2(w*.5,22),Vector2(w,44)),Color(INK,.9))
	canvas.draw_rect(Rect2(at-Vector2(w*.5,22),Vector2(w,44)),color,false,3.)
	canvas.draw_string(bold,at+Vector2(-w*.5,8),key,HORIZONTAL_ALIGNMENT_CENTER,w,22,color)

func _star(at:Vector2,r:float,color:Color) -> void:
	var pts:=PackedVector2Array()
	for i in 10: pts.append(at+Vector2.from_angle(TAU*i/10.-PI*.5)*(r if i%2==0 else r*.45))
	canvas.draw_colored_polygon(pts,color)

func _height(f) -> String:
	return "%.1f m" % f.h

func _weight(f) -> String:
	return "  ·  질량 %d" % roundi(f.mass) if by_weight and f.full() else ""

func _skills(view:Vector2) -> void:
	var list:=[[slam_key,"내려찍기",hero.cooldown.slam,Moves.TABLE.slam.cooldown]]
	for i in hero.skills.size():
		var s:Dictionary=Moves.SKILLS[hero.skills[i]]
		list.append([skill_keys[i],s.name,hero.cooldown[["skill_a","skill_b"][i]],s.cooldown])
	for i in list.size():
		var c:=Vector2(56.+i*92.,view.y-62.)
		var left:float=clampf(list[i][2]/list[i][3],0.,1.)
		canvas.draw_circle(c,26.,Color(INK,.8))
		canvas.draw_arc(c,24.,-PI*.5,-PI*.5+TAU*(1.-left),40,GOOD if left<=0. else Color("#8f9a8c"),4.,true)
		_text(c+Vector2(-20,9),list[i][0] if left<=0. else "%d" % ceili(list[i][2]),22,CREAM if left<=0. else Color("#b8bfae"),HORIZONTAL_ALIGNMENT_CENTER,40)
		_text(c+Vector2(-46,46),list[i][1],13,CREAM,HORIZONTAL_ALIGNMENT_CENTER,92)

# --- menu ---------------------------------------------------------------------------------------------

func _build_menu() -> void:
	menu=ColorRect.new()
	menu.color=Color(.07,.09,.08,.62)
	menu.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(menu)
	var center:=CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu.add_child(center)
	var panel:=PanelContainer.new()
	var box:=StyleBoxFlat.new()
	box.bg_color=Color("#26302b")
	box.set_corner_radius_all(10)
	box.set_content_margin_all(26)
	panel.add_theme_stylebox_override("panel",box)
	center.add_child(panel)
	var rows:=VBoxContainer.new()
	rows.add_theme_constant_override("separation",11)
	panel.add_child(rows)
	menu_title=_label("거인 대전 연습장",30,CREAM)
	rows.add_child(menu_title)
	_choices(rows,"상대","mode",[["equal","비슷한 거인"],["colossus","5배 큰 거인"],["both","둘 다"],["reverse","내가 5배 큰 쪽"]])
	_choices(rows,"상대 실력","level",[[.15,"쉬움"],[.5,"보통"],[.9,"어려움"]])
	_choices(rows,"내 몸","upper",[[.36,"하체형 · 안 넘어짐"],[.5,"균형형"],[.64,"상체형 · 힘이 셈"]])
	_choices(rows,skill_keys[0]+" 스킬","skill0",[["inhale","들이마시기"],["laser","눈 레이저"],["harden","돌몸"],["roar","포효"]])
	_choices(rows,skill_keys[1]+" 스킬","skill1",[["inhale","들이마시기"],["laser","눈 레이저"],["harden","돌몸"],["roar","포효"]])
	var keys:=_label("WASD 이동  ·  마우스 겨누기  ·  좌클릭 주먹 3연타, 길게 밀기, 달리며 누르고 있기: 팔 뻗고 달리기  ·  우클릭 발차기, 한 번 더 다리 걸기, 달리는 중엔 태클\nR 잡기: 상대, 물건, 쓰러진 상대에게는 올라타기, 큰 거인은 커서로 가리킨 부위로 뛰어 매달리기  ·  잡은 채로 좌클릭 때리기, 우클릭 무릎차기, 누르면 돌려 던지기\n잡은 상대를 때려 바를 비우면 기절해요. 그때 E로 머리 내려찍기, 올라탄 채면 두 주먹으로 마무리\nE 덮치기, 꾹 누르면 높이. 공중에서 좌클릭 두 주먹, 우클릭 두 발 차기, R 붙잡기  ·  Q 막기, 뛰어드는 상대 밑에서 떼면 받아치기  ·  F 손에 든 작은 상대 삼키기  ·  C 내려놓기  ·  1 내려찍기  ·  2 3 스킬\n질량이 곧 체력이에요. 맞으면 작아지고, 떨어진 살점을 흡수하면 다시 커져요. 작을수록 빠르고 높이 뛰어요.",15,Color("#cfd6c4"))
	rows.add_child(keys)
	var foot:=HBoxContainer.new()
	foot.add_theme_constant_override("separation",10)
	rows.add_child(foot)
	var go:=_button("시작   Enter")
	go.pressed.connect(begin)
	foot.add_child(go)
	resume_btn=_button("계속하기   Esc")
	resume_btn.pressed.connect(func(): resume_requested.emit())
	foot.add_child(resume_btn)
	var back:=_button("기존 게임으로")
	back.pressed.connect(func(): leave_requested.emit())
	foot.add_child(back)

func begin() -> void:
	start_requested.emit(choice())

func choice() -> Dictionary:
	var c:=pick.duplicate(true)
	c.skills=[pick.get("skill0","inhale"),pick.get("skill1","laser")]
	return c

func _label(text:String,size:int,color:Color) -> Label:
	var l:=Label.new()
	l.text=text
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",color)
	return l

func _button(text:String) -> Button:
	var b:=Button.new()
	b.text=text
	b.focus_mode=Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size",18)
	b.custom_minimum_size=Vector2(150,42)
	return b

func _choices(rows:Control,title:String,key:String,options:Array) -> void:
	var line:=HBoxContainer.new()
	line.add_theme_constant_override("separation",7)
	var l:=_label(title,17,CREAM)
	l.custom_minimum_size=Vector2(96,0)
	line.add_child(l)
	var group:=ButtonGroup.new()
	if not pick.has(key): pick[key]={"skill0":"inhale","skill1":"laser"}[key]
	for o in options:
		var b:=_button(o[1])
		b.toggle_mode=true
		b.button_group=group
		b.custom_minimum_size=Vector2(128,36)
		b.add_theme_font_size_override("font_size",16)
		b.button_pressed=typeof(o[0])==typeof(pick[key]) and o[0]==pick[key]
		b.toggled.connect(func(on): if on: pick[key]=o[0])
		line.add_child(b)
	rows.add_child(line)

func open(title:String,can_resume:bool) -> void:
	menu_title.text=title
	resume_btn.visible=can_resume
	menu.show()
	canvas.queue_redraw()

func close() -> void:
	menu.hide()
