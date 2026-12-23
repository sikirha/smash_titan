extends CanvasLayer

signal resume_requested
signal scenario_requested(index: int)
signal intervention_requested
signal pin_escape_requested
signal grip_practice_requested
signal restart_requested
signal growth_unlock_requested(id: String)
signal prologue_requested
signal city_requested
signal village_requested
signal dojo_requested
signal jurassic_requested

const CREAM = Color("#f9eed5")
const INK = Color("#182c29ed")
const SUB = Color("#c0cec0")
const GOLD = Color("#efc17f")
const MINT = Color("#85d4ba")
const RED = Color("#ff946d")
const MATCH_COLORS := [Color("#70ff94"), Color("#ffda55"), Color("#ff7272")]
const MATCH_NAMES := ["녹색 · 공격 우세", "노랑 · 대등한 공방", "빨강 · 공격 막힘"]
const Hunt := preload("res://scripts/dino_hunt.gd")
const Duel := preload("res://scripts/duel.gd")
const Growth := preload("res://scripts/growth.gd")
var growth
var growth_btn: Button
var growth_view: ColorRect
var growth_totals: Label
var growth_line: Label
const GrowthTree := preload("res://scripts/growth_tree.gd")
var growth_tree
var growth_chips: HBoxContainer
var growth_detail_title: Label
var growth_detail_desc: Label
var growth_detail_cost: Label
var growth_unlock: Button
var growth_focus := ""
var skill_box: PanelContainer
var skill_row: HBoxContainer
var skill_slots: Array = []
var skill_materials: Label
var hover_rig:Node3D

static func mass_units(kg:float) -> String:
	if kg>=1.e9: return "%.0f만 t" % (kg/1.e7)
	if kg>=1.e8: return "%.1f만 t" % (kg/1.e7)
	if kg>=1.e7: return "%.2f만 t" % (kg/1.e7)
	if kg>=1.e5: return "%.0f t" % (kg/1000.0)
	if kg<1.0: return "%d g" % roundi(kg*1000)
	if kg>=1000.0: return "%.2f t" % (kg/1000.0)
	return ("%.1f kg" if kg<100.0 else "%.0f kg") % kg

class HuntMap extends Control:
	var bodies:Array=[]
	var story:=false
	var crater:=Vector2.ZERO
	var half:=Vector2(17.,12.)
	func point(xz:Vector2) -> Vector2:
		return Vector2(4.0+(xz.x+half.x)/(half.x*2.)*(size.x-8.0),4.0+(xz.y+half.y)/(half.y*2.)*(size.y-8.0))
	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO,size),Color("#1d3530"))
		if story:
			# Crash site: the alien shards to regrow from.
			draw_circle(point(crater),5.,Color("#7fd8ee"))
			draw_arc(point(crater),7.,0.,TAU,24,Color("#d6f6ff"),1.,true)
		else:
			var zone:=Rect2(point(Hunt.TERRITORY.position),point(Hunt.TERRITORY.end)-point(Hunt.TERRITORY.position))
			draw_rect(zone,Color("#684638"))
			draw_rect(zone,Color("#d99768"),false,1.0)
		var supply:=point(Hunt.SUPPLY_CENTER if not story else crater)
		draw_circle(supply,5.,Color("#ffd778"))
		draw_arc(supply,7.,0.,TAU,24,Color("#ffedaf"),1.,true)
		for i in bodies.size():
			var f:Node=bodies[i]
			if not is_instance_valid(f) or f.eliminated(): continue
			var at:=point(f.planar_position())
			if i==0:
				var forward:Vector2=f.facing.normalized()
				draw_colored_polygon(PackedVector2Array([at+forward*5.5,at-forward*3.5+forward.orthogonal()*3.4,at-forward*3.5-forward.orthogonal()*3.4]),Color("#fff1b3"))
			elif f.get_meta("rex",false): draw_circle(at,4.0,Color("#ff8e65"))
			else: draw_circle(at,2.4 if f.get_meta("minor",false) else 3.1,Color("#94d8b4"))

# The body diagram shows static distribution and the current center separately.
# A lower crouch moves the marker without changing either mass percentage.
class BodyBalance extends Control:
	var upper := 0.57
	var center := 0.55
	func _ready() -> void:
		custom_minimum_size = Vector2(31,37)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
	func set_readout(ratio:float, height:float) -> void:
		if absf(ratio-upper)<0.005 and absf(height-center)<0.005: return
		upper=clampf(ratio,0,1)
		center=clampf(height,0,1)
		queue_redraw()
	func _draw() -> void:
		var h := size.y-4
		var divide := upper*h
		draw_rect(Rect2(9,2,11,h),Color("#86a99e"))
		draw_rect(Rect2(9,2,11,divide),Color("#dca77b"))
		draw_line(Vector2(6,2+divide),Vector2(22,2+divide),Color("#243934"),2)
		var y := 2+h*(1-center)
		draw_colored_polygon(PackedVector2Array([Vector2(3,y-3.4),Vector2(8,y),Vector2(3,y+3.4)]),Color("#fff6dc"))
		draw_line(Vector2(9,y),Vector2(20,y),Color("#fff6dc"),1.7)

class OpponentCues extends Control:
	var swallow_at:=Vector2(-100,-100)
	var swallow_phase:=0.
	var meal_id:=0
	var grip_at:=Vector2(-100,-100)
	var grip_twist:=0.
	var reticle := Vector2(-100,-100)
	var warnings: Array[Dictionary] = []
	var stun_tags: Array[Dictionary] = []
	var hit_tags: Array[Dictionary] = []
	var impact_font := FontVariation.new()
	func _ready() -> void:
		impact_font.base_font=get_theme_default_font()
		impact_font.variation_embolden=1.2

	func _draw_grade(tag:Dictionary,width:float,top:float) -> void:
		var left:=-width*.5
		var right:=width*.5
		var tint:Color=tag.color
		var glow:=Color(tint,tag.alpha*.6)
		var advance:float=1.-pow(1.-clampf(tag.age/.24,0.,1.),3.)
		var edge:=right-9.-(1.-advance)*width*.38
		var face:=PackedVector2Array([Vector2(left+11.,top),Vector2(right,top),Vector2(right-12.,top+33.),Vector2(left,top+33.)])
		draw_colored_polygon(face,Color(.065,.095,.105,.88*tag.alpha))
		draw_line(Vector2(left+12.,top+1.),Vector2(edge,top+1.),glow,1.6,true)
		draw_line(Vector2(right-13.,top+32.),Vector2(right-40.-31.*advance,top+32.),tint,2.2,true)
		if tag.word=="AWESOME":
			for side in [-1.,1.]:
				var x:float=side*(right+2.+advance*5.)
				draw_polyline(PackedVector2Array([Vector2(x,top+10.),Vector2(x+side*5.,top+16.),Vector2(x,top+22.)]),glow,2.,true)
		elif tag.word=="BLOCK":
			draw_arc(Vector2(left+19.,top+12.),8.,0.,PI,12,tint,2.2,true)
		else:
			draw_line(Vector2(left+8.,top+29.),Vector2(left+14.,top+10.),tint,2.6,true)

	func _draw() -> void:
		var font:=get_theme_default_font()
		if grip_at.x>=0. and meal_id==0:
			var radius:=8.+3.*absf(grip_twist)
			for i in 2:
				var angle:=i*PI+grip_twist
				draw_arc(grip_at,radius,angle-.82,angle+.82,9,Color("#3a251a"),4.,true)
				draw_arc(grip_at,radius,angle-.82,angle+.82,9,Color("#ffbd78"),2.,true)
		if meal_id!=0:
			var pulse:float=.5+.5*sin(swallow_phase*5.)
			var radius:=17.+pulse*5.
			for i in 4:
				var angle:=float(i)*PI*.5+swallow_phase*.7
				draw_arc(swallow_at,radius,angle,angle+.82,12,Color("#ffe597"),2.5,true)
			var badge:=Rect2(swallow_at+Vector2(-75,-radius-32),Vector2(150,26))
			badge.position=badge.position.clamp(Vector2(4,4),size-badge.size-Vector2(4,4))
			draw_rect(badge,Color("#302819ed"))
			draw_rect(badge,Color("#ffcf6d"),false,1.5)
			draw_string(font,badge.position+Vector2(0,18),"3   삼키기   ×2",HORIZONTAL_ALIGNMENT_CENTER,150,16,Color("#fff1c2"))
		for tag in hit_tags:
			if tag.word=="BLOCK" and tag.age<.27:
				var pulse:float=tag.age/.27
				draw_arc(tag.screen,8.+17.*pulse,-PI*1.13,.13*PI,24,Color(tag.color,1.-pulse),2.6,true)
			if tag.flash>0.:
				var flash_color:Color=tag.color
				flash_color.a=tag.flash
				for i in 4:
					var ray:=Vector2.RIGHT.rotated(PI*.25+i*PI*.5)
					var spread:float=4.+(1.-tag.flash)*9.
					draw_line(tag.screen+ray*spread,tag.screen+ray*(spread+6.),flash_color,2.,true)
			var bounds:Rect2=tag.bounds
			var tint:Color=tag.color
			draw_set_transform(bounds.get_center(),0,Vector2.ONE*tag.scale)
			var width:=bounds.size.x
			var baseline:=Vector2(-width*.5,-bounds.size.y*.5)
			if tag.word!="":
				var special:bool=tag.word in ["TECHNICAL","AWESOME","BLOCK"]
				if special: _draw_grade(tag,width,baseline.y)
				baseline.y+=26 if special else 23
				var font_size:=25 if special else (20 if tag.word=="MISS" else 24)
				draw_string_outline(impact_font,baseline,tag.word,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,4,Color("#1c2422")*Color(1,1,1,tag.alpha))
				draw_string(impact_font,baseline,tag.word,HORIZONTAL_ALIGNMENT_CENTER,width,font_size,tint)
			if not tag.detail.is_empty():
				baseline.y+=23
				draw_string_outline(font,baseline,tag.detail,HORIZONTAL_ALIGNMENT_CENTER,width,15,4,Color("#1c2422")*Color(1,1,1,tag.alpha))
				draw_string(font,baseline,tag.detail,HORIZONTAL_ALIGNMENT_CENTER,width,15,tint)
			if tag.damage!="":
				baseline.y+=22
				draw_string_outline(impact_font,baseline,tag.damage,HORIZONTAL_ALIGNMENT_CENTER,width,21,5,Color("#1c2422")*Color(1,1,1,tag.alpha))
				draw_string(impact_font,baseline,tag.damage,HORIZONTAL_ALIGNMENT_CENTER,width,21,tag.damage_color)
			draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
		for tag in stun_tags:
			var r:=Rect2(tag.at-Vector2(46,26),Vector2(92,26))
			draw_rect(r,Color("#20312ff0"))
			draw_rect(Rect2(r.position+Vector2(0,23),Vector2(92*tag.fraction,3)),Color("#ffc575"))
			draw_string(font,r.position+Vector2(0,17),"스턴  %.1f초" % tag.seconds,HORIZONTAL_ALIGNMENT_CENTER,92,14,Color("#ffe1a2"))
		if reticle.x >= 0:
			var left := reticle+Vector2(-8,-4)
			var right := reticle+Vector2(8,-4)
			var tip := reticle+Vector2(0,3)
			for pair in [[left,tip],[tip,right]]:
				draw_line(pair[0],pair[1],Color("#213833"),5.0,true)
				draw_line(pair[0],pair[1],Color("#ffe4a3"),2.5,true)
		for warning in warnings:
			var pos: Vector2 = warning.at
			var axis: Vector2 = warning.dir
			var side := axis.orthogonal()
			var pts := PackedVector2Array([pos+axis*9,pos-axis*6+side*5,pos-axis*3,pos-axis*6-side*5])
			draw_colored_polygon(pts,Color("#ffdf9e") if warning.chosen else Color("#95e2c4"))
			pts.append(pts[0])
			draw_polyline(pts,Color("#203732"),1.5,true)

var cues: OpponentCues
const NOTICE_DURATION:=1.05
const VERDICT_RANK:={"MISS":1,"GOOD":2,"COUNTER":3,"BLOCK":4,"제압 해제":5,"TECHNICAL":6,"AWESOME":7}
const VERDICT_COLOR:={"MISS":Color("#cfdbdc"),"GOOD":Color("#a4f6d1"),"COUNTER":Color("#ffce7e"),"BLOCK":Color("#9fe6fa"),"TECHNICAL":Color("#9ef5db"),"AWESOME":Color("#ffdf83"),"제압 해제":Color("#9fe6fa")}
var hit_notices:Array[Dictionary]=[]

func _notice(fighter)->Dictionary:
	var tick:=Engine.get_physics_frames()
	for i in range(hit_notices.size()-1,-1,-1):
		var item:=hit_notices[i]
		if item.tick!=tick: break
		if item.fighter==fighter: return item
	var notice:={"fighter":fighter,"tick":tick,"age":0.0,"loss":0.0,"word":"","detail":"","local":Vector3.UP*1.8*fighter.size_factor}
	hit_notices.append(notice)
	return notice

func add_hit_notice(fighter,point:Vector3,loss:float) -> void:
	if not is_instance_valid(fighter) or loss<=0.0: return
	var item:=_notice(fighter)
	item.loss+=loss
	item.local=fighter.to_local(point)

func add_verdict(fighter,word:String,detail:="") -> void:
	word=word.to_upper()
	if not is_instance_valid(fighter) or not VERDICT_RANK.has(word): return
	var item:=_notice(fighter)
	if VERDICT_RANK[word]>VERDICT_RANK.get(item.word,0) or (item.word==word and item.detail.is_empty()):
		item.word=word
		item.detail=detail
		if item.loss==0. and word=="BLOCK" and fighter.contact_age<.06: item.local=fighter.to_local(fighter.contact_world)

func clear_combat_notices() -> void:
	hit_notices.clear()
	if cues!=null:
		cues.hit_tags.clear()
		cues.queue_redraw()

func _layout_hit_notices(camera:Camera3D,player,opponent,dt:float) -> void:
	cues.hit_tags.clear()
	if hit_notices.is_empty(): return
	var occupied:Array[Rect2]=[]
	for tag in cues.stun_tags: occupied.append(Rect2(tag.at-Vector2(46,26),Vector2(92,26)).grow(5.0))
	for meter_data in meters:
		var plate:Rect2=meter_data.nameplate.get_global_rect()
		plate=plate.merge(meter_data.hp.get_global_rect()).merge(meter_data.risk.get_global_rect())
		occupied.append(plate.grow(12))
	for overlay in [lesson_box,ribbon,clash_box]:
		if overlay.is_visible_in_tree(): occupied.append(overlay.get_global_rect().grow(4))
	var player_x:float=camera.unproject_position(player.global_position).x
	var opponent_x:float=camera.unproject_position(opponent.global_position).x
	var space:=Rect2(Vector2(8,7),ui.size-Vector2(16,14))
	for i in range(hit_notices.size()-1,-1,-1):
		var notice:=hit_notices[i]
		notice.age+=dt
		var age:float=notice.age
		if age>=NOTICE_DURATION or not is_instance_valid(notice.fighter):
			hit_notices.remove_at(i)
			continue
		var pos:Vector3=notice.fighter.to_global(notice.local)
		if camera.is_position_behind(pos): continue
		var screen:=camera.unproject_position(pos)
		if not space.grow(48).has_point(screen): continue
		var own:bool=notice.fighter==player
		var side:float=signf(player_x-opponent_x) if own else signf(screen.x-player_x)
		if side==0.0: side=-1.0 if own else 1.0
		var amount:float=notice.loss
		var damage_text:=""
		if amount>0.0 and (notice.fighter.has_meta("hunt_index") or notice.fighter.display_mass_scale!=1.0):
			damage_text="−"+mass_units(amount*notice.fighter.display_mass_scale)
		elif amount>0.0:
			damage_text="−%.*f" % [1 if amount>=.1 else 2,amount] if amount>=.01 else "감소 <0.01"
		var graded:bool=notice.word in ["AWESOME","TECHNICAL","BLOCK"]
		var height:float=(35 if graded else (27 if notice.word!="" else 0))+(21 if not notice.detail.is_empty() else 0)+(25 if amount>0 else 0)
		var box_size:=Vector2(maxf(173 if graded else (126 if notice.word!="" else 78),damage_text.length()*14),height)
		var destination:=Rect2(Vector2.ZERO,box_size)
		var placed:=false
		for row_index in 9:
			for orientation:float in [side,-side]:
				var drift:float=minf(age/.64,1.0)
				var center:=screen+Vector2(orientation*(29+.5*box_size.x+8*drift),-17-22*drift)
				if row_index>0:
					var row:=ceili(row_index*.5)
					center.y+=row*(box_size.y+7)*(1.0 if row_index%2 else -1.0)
				destination.position=(center-box_size*.5).clamp(space.position,space.end-box_size)
				var blocked:=false
				for area in occupied:
					if area.intersects(destination):
						blocked=true
						break
				if not blocked:
					placed=true
					break
			if placed: break
		if not placed: continue
		occupied.append(destination.grow(3))
		var alpha:=1.0-smoothstep(.72,NOTICE_DURATION,age)
		var tint:Color=VERDICT_COLOR.get(notice.word,Color.WHITE)
		tint.a=alpha
		var damage_tint:=Color("#ffab93") if own else Color("#fff2d2")
		damage_tint.a=alpha
		cues.hit_tags.append({"bounds":destination, "screen":screen,"flash":1.-smoothstep(.04,.23,age) if amount>0 else 0.,"word":notice.word,"detail":notice.detail,"age":age,"damage":damage_text,"alpha":alpha,"scale":1.0+(.17 if graded else .08)*(1.0-smoothstep(.0,.17,age)),"color":tint,"damage_color":damage_tint})

func update_targets(camera:Camera3D, player, opponent, fighters:Array, trial:int,dt:float=-1.0) -> void:
	if not cues:
		cues=OpponentCues.new()
		cues.mouse_filter=Control.MOUSE_FILTER_IGNORE
		ui.add_child(cues)
		ui.move_child(cues,0)
		cues.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cues.visible = not shade.visible
	if not cues.visible: return
	var screen:=Rect2(Vector2.ZERO,ui.size)
	# The edge band stays below both nameplates and above the command ribbon.
	var safe:=Rect2(23,168, maxf(1,ui.size.x-46), maxf(1,ui.size.y-276))
	var origin:=safe.get_center()
	var slots:Array[Vector2]=[]
	cues.reticle=Vector2(-100,-100)
	cues.grip_at=Vector2(-100,-100)
	if player.link_owner!=null and player.link_owner.rider==player and player.link_owner.connection in ["hold","ride"]:
		var link=player.link_owner
		var joint:String=link.ride_joint if link.connection=="ride" else link.grip_joint
		var anchor:Dictionary=link.partner.joint_sample(joint)
		if not anchor.is_empty():
			cues.grip_at=camera.unproject_position(anchor.center)
			cues.grip_twist=clampf(link.swing_speed*.16 if link.connection=="hold" else link.buck_angle,-1.,1.)
	cues.warnings.clear()
	cues.stun_tags.clear()
	for f in fighters:
		if f.eliminated(): continue
		var lift:float=f.jump_height+f.mount_lift+f.launch_lift
		var mark_height:float=(1.1 if f.grounded_target() else 3.65)*f.size_factor+lift
		var foot:Vector3=f.global_position
		var projected:=camera.unproject_position(foot+Vector3.UP*mark_height)
		var on_screen:=screen.has_point(camera.unproject_position(foot+Vector3.UP*(lift+f.size_factor)))
		if f.stun_left>0.0 and on_screen and not camera.is_position_behind(foot):
			cues.stun_tags.append({"at":projected,"seconds":f.stun_left,"fraction":clampf(f.stun_left/maxf(.01,f.stun_span),0,1)})
		if trial not in [0,5] or f==player: continue
		if on_screen and not camera.is_position_behind(foot):
			if f==opponent and screen.has_point(projected): cues.reticle=projected
			continue
		var dir:Vector2=projected-origin
		if camera.is_position_behind(foot): dir=-dir
		dir=dir.normalized()
		if dir.is_zero_approx(): continue
		var clip:=safe.size*.5
		var scale_x:=clip.x/maxf(.0001,absf(dir.x))
		var scale_y:=clip.y/maxf(.0001,absf(dir.y))
		var point:=origin+dir*minf(scale_x,scale_y)
		# Keep multiple enemies on the same edge individually visible.
		for used in slots:
			if used.distance_to(point)<17:
				var tangent:=Vector2.DOWN if scale_x<scale_y else Vector2.RIGHT
				point=(used+tangent*19).clamp(safe.position,safe.end)
				if point.distance_to(used)<15: point=(used-tangent*19).clamp(safe.position,safe.end)
		slots.append(point)
		cues.warnings.append({"at":point,"dir":dir,"chosen":f==opponent})
	_layout_hit_notices(camera,player,opponent,get_process_delta_time() if dt<0.0 else dt)
	cues.queue_redraw()

const STATE_NAMES = {"jump":"상체부터 뛰어들기","slide":"다리 슬라이딩","brake":"제동","rise":"일어서는 중","down":"넘어짐","clash":"힘겨루기","pound":"내려치기","brace":"낮은 방어","run":"달리기","idle":"대기","stagger":"휘청임","recover":"자세 회복","out":"패배","shove":"두 손 밀기","grab":"손 뻗기","holding":"붙잡고 있음","held":"붙잡힘","throwing":"던지기","caught":"넘어가는 중","launched":"튕겨 나감","mount":"올라타기","mounted":"올라타 제압"}
const PART_NAMES = {"head":"머리","torso":"몸통","legs":"다리","arms":"팔","tail":"꼬리"}

static func joint_name(id:String,part:String) -> String:
	if id.begins_with("tail"): return "꼬리"
	var bare:=id.trim_prefix("left_").trim_prefix("right_")
	return {"muzzle":"주둥이","jaw":"턱","head":"머리","neck":"목","nape":"뒷목덜미","chest":"가슴","back":"등","hips":"골반","hand":"손","foot":"발","heel":"발뒤꿈치","achilles":"아킬레스건","shin":"정강이","knee":"무릎","ankle":"발목","thigh":"허벅지","shoulder":"어깨","elbow":"팔꿈치","forearm":"팔뚝","ribs":"옆구리","abdomen":"배"}.get(bare,PART_NAMES.get(part,"몸통"))

func clear_grip_hover() -> void:
	if is_instance_valid(hover_rig): hover_rig.show_grip_joint("",false)
	hover_rig=null

static func grip_part_name(id:String,part:String) -> String:
	var label:=joint_name(id,part)
	if id.begins_with("tail_"):
		return {"tail_0":"꼬리 밑동","tail_1":"꼬리 중간","tail_2":"꼬리 중간","tail_3":"꼬리 끝","tail_tip":"꼬리 끝"}.get(id,label)
	if id.begins_with("left_"): return "왼쪽 "+label
	if id.begins_with("right_"): return "오른쪽 "+label
	return label

static func rear_hold_name(id:String,part:String) -> String:
	if id=="abdomen": return "허리"
	if id=="hips": return "골반 뒤"
	if id.ends_with("_hip"): return "왼쪽 골반 뒤" if id.begins_with("left_") else "오른쪽 골반 뒤"
	return grip_part_name(id,part)

static func grip_weakpoint_hint(id:String) -> String:
	if id.ends_with("achilles"): return "약점 · 매달려 타격하거나 뒤에서 태클"
	if id=="nape": return "약점 · 등에서 목덜미로 옮겨잡고 타격"
	return ""

func grip_hover(player,hit:Dictionary) -> String:
	var host=hit.get("target")
	var link=player.link_owner
	var aboard:bool=link!=null and link.rider==player and link.connection=="ride" and link.partner==host
	if host==null or not Duel.precise_grip_target(player,host) or (host.link_owner!=null and not aboard):
		clear_grip_hover()
		return ""
	var rig:Node3D=host.get_meta("joint_rig")
	if hover_rig!=rig: clear_grip_hover()
	hover_rig=rig
	var id:String=hit.joint
	var airborne:bool=player.state=="jump"
	var nearby:bool=not (link.reachable_regrip(id) if aboard else Duel.selected_grip_reachable(player,host,id,airborne)).is_empty()
	rig.show_grip_joint(id,nearby)
	var part:=grip_part_name(id,hit.part)
	if aboard:
		if id==link.ride_joint: return part+" · 왼클릭 타격"
		if link.giant_cling and id in ["back","nape"] and not nearby: return part+" · 커서로 기어가기"
		return part+(" · R 옮겨잡기" if nearby else " · 현재 손이 닿지 않음")
	var action:="R 붙잡기" if nearby else "R 눌러 접근"
	if not nearby:
		var spot:Dictionary=host.joint_sample(id)
		if not airborne and not spot.is_empty() and spot.center.y-spot.radius>player.position.y+Duel.GROUND_GRIP_MAX_HEIGHT*player.size_factor:
			action="R을 누른 채 E로 점프" if id=="back" else "너무 높음 · E 점프 후 R"
		elif airborne: action="손이 닿는 순간 R"
	var detail:=grip_weakpoint_hint(id)
	if id.begins_with("tail_"): detail="Q 유지 · 옆으로 당겨 회전 막기"
	elif detail.is_empty() and hit.part=="legs": detail="발을 디딜 때 Q로 버텨 발걸기"
	elif detail.is_empty() and hit.part=="head":
		detail="턱을 피해 옆에서 잡기" if host.get_meta("dinosaur",false) else "옆이나 뒤에서 머리 잡기"
		if airborne: detail="머리를 잡고 함께 넘어지기" if player.mass>=Duel.HEAD_FALL_MASS_RATIO*host.mass else "머리에 매달리기"
		elif player.mass>=.65*host.mass: detail+=" · Q + 옆으로 당겨 넘기기"
	if Duel.guards_grab(player,host) and hit.part!="head":
		detail="정면 주의" if detail.is_empty() else detail+" · 정면 주의"
	return part+" · "+action+("\n"+detail if not detail.is_empty() else "")

func mark_swallow(camera:Camera3D,meal:Node3D) -> void:
	if cues==null: return
	if meal==null:
		cues.meal_id=0
		return
	var point:=meal.global_position
	if meal.has_method("planar_position"):
		point.y+=meal.launch_lift+meal.size_factor*1.5
	elif meal is StaticBody3D: point.y+=meal.height*.5
	if cues.meal_id!=meal.get_instance_id(): cues.swallow_phase=0.
	cues.meal_id=meal.get_instance_id()
	cues.swallow_at=camera.unproject_position(point)
	cues.swallow_phase+=get_process_delta_time()
	cues.queue_redraw()
const MATCHUPS = [
	["가슴 높이로 날아온다", "손바닥을 뻗어 밀기", "좌클릭 유지 → 떼기", "맞닿는 높이와 속도로 양쪽이 밀려."],
	["머리 위로 날아온다", "몸 낮추기", "Q 유지", "머리 위로 빗나가면 충격이 없어."],
	["숙인 내 위를 지난다", "몸 일으키기", "Q 떼기", "아래에서 받아치면 공중으로 튕겨 올라."],
	["발차기나 태클이 온다", "머리를 감싸고 웅크리기", "Q 유지", "막힌 발차기는 찬 쪽이 다치고 스턴에 걸려."],
	["발부터 미끄러져 온다", "공중으로 뛰어넘기", "E", "발이 뜨기 전이나 착지 때는 닿아."],
	["상대가 옆을 내준다", "달리며 오른팔 걸기", "좌클릭 유지", "목이나 머리에 걸리면 균형을 잃어."],
	["지지발이 드러난다", "달리다가 하단 태클", "우클릭", "발이 밀리면 큰 상대도 넘어질 수 있어."],
	["스턴에 걸려 서 있다", "머리 붙잡기", "R", "좌클릭으로 연속 타격해."],
	["넘어지거나 일어난다", "올라타서 파운딩", "R → 좌클릭", "무거운 상대가 올라앉을수록 일어나기 오래 걸려."]
]
const BINDINGS = [
	["마우스 이동", "자동 달리기 중 커서 쪽으로 서서히 선회"],
	["깔렸을 때", "커서를 꺾거나 좌·우클릭 연타 · F6 정면 / Shift+F6 뒤제압 연습"],
	["좌클릭", "짧게 눌러 스트레이트 · 이어 누르면 왼손 훅 · 다운된 상대는 파운딩"],
	["좌클릭 유지 → 떼기", "유지하면 밀기 준비 · 돌격 중에는 오른팔 걸기 · 떼면 두 손 밀기"],
	["우클릭", "발차기 · 펀치에 이어 하단 돌려차기 · 달리면 태클 · 다운된 상대는 밟기"],
	["스페이스 유지", "감속해 멈추기 · 떼면 다시 달리기"],
	["E", "점프 공격 · 등 뒤에서 등을 가리키고 R을 누른 채 점프하면 허리에서 등까지 오르기"],
	["W", "달리며 하단 태클 · 한쪽 잡기는 무릎찍기 · 정면 맞잡기는 발로 밀어내기"],
	["Q 누르기 / 떼기", "제자리에서 머리를 감싸 방어 · 떼면 일어서며 공중 반격"],
	["R", "커서를 댄 부위로 접근해 잡기 · 사물 집기 · 들고 있으면 커서 쪽으로 던지기"],
	["1 · 2 · 3", "1 무거운 물건 두 손으로 들기 · 2 내려놓기 · 3 들고 있는 작은 것 삼키기 ×2"],
	["사물을 든 채", "좌클릭 휘둘러 치기 · 우클릭 유지 후 떼서 던지기"],
	["상대를 잡은 채", "작으면 커서로 휘두르기 · 내 키 절반 이상은 우클릭을 유지해 회전하다 떼서 던지기"],
	["사물을 든 채 우클릭", "누르고 돌리며 커서 방향으로 이동 · 스페이스로 발 멈추기 · 우클릭을 떼서 던지기"],
	["F", "공룡 시대 · 성장 노드로 개방한 지면 내려찍기 충격파"],
	["F7 / F8", "티라노 발걸기 / 같은 체급의 공룡 꼬리 잡기 연습"],
	["T   /   Esc", "현재 연습·대련 재시작 / 일시정지와 연습 선택"],
	["마우스 휠", "카메라 확대 / 축소"]
]
var options := ["자유 대련 · 3인전", "정지 표적", "두 손 힘겨루기","중량 수호자","상체 중량 표적","협공 돌파","전투 튜토리얼","싱글플레이 · 공룡 시대"]
const DRILLS = [
	"나와 두 거인은 1 kg까지 작아져도 계속 싸워. 파운딩하는 거인을 때려 제압을 끊어 봐.",
	"멈춘 상대의 머리와 다리를 노려 봐. 빗나가면 자세를 잃어.",
	"좌클릭을 누르고 준비하다 상대 손이 다가올 때 떼서 맞밀어. 손이 맞물리면 좌클릭을 연타해.",
	"더 무거운 상대를 만나. 자세가 무너지는 순간을 노려.",
	"질량 100, 상단 비중 72%. 옆으로 돌아 다리를 공략해.",
	"소형 거인 둘과 중량 수호자를 상대해. 가까운 적의 균형을 읽어.",
	"궁금한 기술만 골라 연습해. 언제든 Esc로 대련에 들어갈 수 있어.",
	"서쪽에서 질량 보급   ·   동쪽 티라노와 반복 대련"
]
const Tutorial=preload("res://scripts/tutorial.gd")
var ui: Control
var shade: ColorRect
var modal_title: Label
var modal_desc: Label
var primary: Button
var quick_duel: Button
var intervention_btn: Button
var pin_escape_btn: Button
var grip_practice_btn: Button
var matchup_guide: VBoxContainer
var bindings_guide: VBoxContainer
var guide_title: Label
var guide_switch: Button
var select: OptionButton
var trial_description: Label
var restart_btn: Button
var meters: Array[Dictionary] = []
# The Jurassic tutorial hides the stat panels and the old key ribbon.
var clean_view := false
var form: Label
var feedback: Label
var feed_time := 0.0
var feed_message:=""
var first_menu := true
var result_menu := false
var clash_box: PanelContainer
var clash: Label
var clash_bar: ProgressBar
var ribbon: PanelContainer
var lesson_box: PanelContainer
var lesson_status: Label
var lesson_title: Label
var lesson_cue: Label
var lesson_task: Label
var lesson_keys: Label
var lesson_select: OptionButton
var lesson_choice: HBoxContainer
var hunt_guide: VBoxContainer
var menu_place: Label
var map_box: PanelContainer
var valley_map: HuntMap
var hunt_goal: Label
var map_caption: Label
var prop_hint: Label
const FRAME_SETTINGS_PATH := "user://display.cfg"
const FRAME_LIMITS := [30,60]
var fps_limit_select: OptionButton
var fps_readout: Label
var fps_sample_usec := 0
var fps_sample_frames := 0

func label_for(words:String, pt:int, tint:Color = CREAM) -> Label:
	var n := Label.new()
	n.text = words
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.add_theme_font_size_override("font_size",pt)
	n.add_theme_color_override("font_color",tint)
	return n

func panel_style(tint:Color, pad:int=12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color=tint
	s.set_corner_radius_all(4)
	s.content_margin_left=pad
	s.content_margin_right=pad
	s.content_margin_top=pad*0.67
	s.content_margin_bottom=pad*0.67
	return s

func attach_box(host: Control, anchor:Vector2, offset:Vector2, min_w:int, fill:=INK) -> PanelContainer:
	var box := PanelContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_stylebox_override("panel",panel_style(fill))
	host.add_child(box)
	box.set_anchor(SIDE_LEFT,anchor.x)
	box.set_anchor(SIDE_RIGHT,anchor.x)
	box.set_anchor(SIDE_TOP,anchor.y)
	box.set_anchor(SIDE_BOTTOM,anchor.y)
	box.offset_left=offset.x
	box.offset_top=offset.y
	box.custom_minimum_size.x=min_w
	return box

func column(parent:Control, gap:=3) -> VBoxContainer:
	var box:=VBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

func row(parent:Control, gap:=6) -> HBoxContainer:
	var box:=HBoxContainer.new()
	box.mouse_filter=Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation",gap)
	parent.add_child(box)
	return box

func meter(parent:Control, tint:Color, height:=5) -> ProgressBar:
	var b:=ProgressBar.new()
	b.custom_minimum_size.y=height
	b.show_percentage=false
	b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background",panel_style(Color("#51645c"),0))
	b.add_theme_stylebox_override("fill",panel_style(tint,0))
	parent.add_child(b)
	return b

func make_fighter_hud(right:bool) -> Dictionary:
	var tint := MINT if right else GOLD
	var box := attach_box(ui,Vector2(1,0) if right else Vector2.ZERO,Vector2(-282,16) if right else Vector2(18,16),264)
	var col := column(box,4)
	var heading := row(col)
	var who := label_for("청록 거인  ·  상대" if right else "붉은 거인  ·  나",14,tint)
	who.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(who)
	var mass_label := label_for("",16)
	heading.add_child(mass_label)
	var massbar := meter(col,tint,5)
	var stat := label_for("",14,CREAM)
	col.add_child(stat)
	var matchup := label_for("",14,SUB)
	col.add_child(matchup)
	var status_label := label_for("",18)
	col.add_child(status_label)
	var readout := row(col,2)
	var body := BodyBalance.new()
	readout.add_child(body)
	var readout_column := column(readout,0)
	readout_column.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var ratio := label_for("",12,SUB)
	readout_column.add_child(ratio)
	var balance_text := label_for("",14,CREAM)
	readout_column.add_child(balance_text)
	var risk := meter(col,RED,4)
	return {"box":box,"nameplate":who,"mass":mass_label,"hp":massbar,"stat":stat,"matchup":matchup,"state":status_label,"body":body,"ratio":ratio,"readout":balance_text,"risk":risk,"fighter_id":0}

func button_for(words:String, bright:=false) -> Button:
	var b:=Button.new()
	b.text=words
	b.add_theme_font_size_override("font_size",17)
	b.add_theme_color_override("font_color",INK if bright else CREAM)
	b.add_theme_color_override("font_hover_color",INK if bright else Color.WHITE)
	b.add_theme_stylebox_override("normal",panel_style(GOLD if bright else Color("#345148"),14))
	b.add_theme_stylebox_override("hover",panel_style(Color("#ffdaa1") if bright else Color("#466557"),14))
	return b

func _ready() -> void:
	ui=Control.new()
	add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter=Control.MOUSE_FILTER_IGNORE
	meters.append(make_fighter_hud(false))
	meters.append(make_fighter_hud(true))
	clash_box=attach_box(ui,Vector2(0.5,0),Vector2(-140,20),280)
	var contest:=column(clash_box,6)
	clash=label_for("",18,GOLD)
	clash.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	contest.add_child(clash)
	clash_bar=meter(contest,GOLD,6)
	clash_box.hide()
	ribbon=attach_box(ui,Vector2(0,1),Vector2(18,-93),646)
	var footer:=column(ribbon,2)
	form=label_for("",14,MINT)
	footer.add_child(form)
	feedback=label_for("",18,CREAM)
	footer.add_child(feedback)
	footer.add_child(label_for("좌클릭 손　 우클릭 발　 스페이스 제동　 E 점프　 Q 수그리기　 R 붙잡기·제압",14,SUB))
	map_box=attach_box(ui,Vector2(1,1),Vector2(-233,-183),215)
	var chart:=column(map_box,4)
	map_caption=label_for("서쪽 금빛 점 · 질량 보급",14,GOLD)
	chart.add_child(map_caption)
	valley_map=HuntMap.new()
	valley_map.mouse_filter=Control.MOUSE_FILTER_IGNORE
	valley_map.custom_minimum_size=Vector2(188,94)
	chart.add_child(valley_map)
	hunt_goal=label_for("",13,CREAM)
	chart.add_child(hunt_goal)
	growth_line=label_for("",12,SUB)
	chart.add_child(growth_line)
	# Long goals wrap inside the panel, which grows upward and leftward from the
	# bottom-right corner instead of running off the screen.
	for line:Label in [map_caption,hunt_goal,growth_line]:
		line.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x=188
	map_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	map_box.grow_horizontal=Control.GROW_DIRECTION_BEGIN
	map_box.grow_vertical=Control.GROW_DIRECTION_BEGIN
	map_box.offset_right=-18
	map_box.offset_bottom=-18
	map_box.custom_minimum_size.x=215
	map_box.hide()
	prop_hint=label_for("",16,CREAM)
	prop_hint.add_theme_stylebox_override("normal",panel_style(INK,8))
	ui.add_child(prop_hint)
	prop_hint.hide()
	build_lesson_card()
	build_modal()
	fps_readout=label_for("FPS …",14,CREAM)
	fps_readout.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	fps_readout.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	fps_readout.add_theme_color_override("font_outline_color",Color("#17251e"))
	fps_readout.add_theme_constant_override("outline_size",4)
	ui.add_child(fps_readout)
	fps_readout.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	fps_readout.offset_left=-326
	fps_readout.offset_right=-242
	fps_readout.offset_top=-26
	fps_readout.offset_bottom=-3
	fps_sample_usec=Time.get_ticks_usec()

func _process(_dt:float) -> void:
	fps_sample_frames+=1
	var now:=Time.get_ticks_usec()
	var span:=now-fps_sample_usec
	if span<500000: return
	fps_readout.text="FPS %d" % roundi(float(fps_sample_frames)*1000000./span)
	fps_sample_frames=0
	fps_sample_usec=now

func _build_frame_limit(header: HBoxContainer) -> void:
	header.add_child(label_for("최대 FPS",14,SUB))
	fps_limit_select=OptionButton.new()
	fps_limit_select.add_theme_font_size_override("font_size",14)
	for limit: int in FRAME_LIMITS: fps_limit_select.add_item(str(limit),limit)
	header.add_child(fps_limit_select)
	var settings:=ConfigFile.new()
	var limit:=60
	if settings.load(FRAME_SETTINGS_PATH)==OK:
		var saved=settings.get_value("display","max_fps",60)
		if typeof(saved)==TYPE_INT and saved in FRAME_LIMITS: limit=saved
	fps_limit_select.select(fps_limit_select.get_item_index(limit))
	Engine.max_fps=limit
	fps_limit_select.item_selected.connect(_change_frame_limit)

func _change_frame_limit(index:int) -> void:
	var limit:=fps_limit_select.get_item_id(index)
	Engine.max_fps=limit
	var settings:=ConfigFile.new()
	settings.set_value("display","max_fps",limit)
	var temp:=FRAME_SETTINGS_PATH+".tmp"
	if settings.save(temp)!=OK or DirAccess.rename_absolute(temp,FRAME_SETTINGS_PATH)!=OK:
		push_warning("화면 설정을 저장하지 못했습니다.")

func build_lesson_card() -> void:
	lesson_box=attach_box(ui,Vector2(0,1),Vector2(18,-125),670)
	var stack:=column(lesson_box,3)
	var heading:=row(stack,12)
	lesson_title=label_for("",19,CREAM)
	lesson_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	heading.add_child(lesson_title)
	lesson_status=label_for("",16,GOLD)
	heading.add_child(lesson_status)
	lesson_cue=label_for("",15,MINT)
	stack.add_child(lesson_cue)
	lesson_task=label_for("",16,CREAM)
	stack.add_child(lesson_task)
	lesson_keys=label_for("",13,SUB)
	stack.add_child(lesson_keys)
	lesson_box.hide()

func lesson_banner(index:int, title:String, status_text:String, cue:String, task:String) -> void:
	lesson_title.text="연습 %d   ·   %s" % [index+1,title]
	lesson_status.text=status_text
	lesson_status.add_theme_color_override("font_color",MINT if status_text.begins_with("성공") else (RED if status_text=="다시 시도" else GOLD))
	lesson_cue.text=cue
	lesson_task.text=task
	lesson_task.visible=not task.is_empty()

func build_modal() -> void:
	shade=ColorRect.new()
	shade.color=Color("#102420b2")
	ui.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	shade.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",panel_style(INK,25))
	center.add_child(card)
	var rows:=column(card,6)
	rows.custom_minimum_size.x=475
	var header:=row(rows,8)
	menu_place=label_for("백악기 계곡",14,GOLD)
	menu_place.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	header.add_child(menu_place)
	_build_frame_limit(header)
	modal_title=label_for("거인의 무게",31)
	rows.add_child(modal_title)
	modal_desc=label_for("",15,SUB)
	rows.add_child(modal_desc)
	rows.add_child(HSeparator.new())
	var guide_heading:=row(rows)
	guide_title=label_for("가까이서 맞붙을 때",18,GOLD)
	guide_title.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	guide_heading.add_child(guide_title)
	guide_switch=Button.new()
	guide_switch.text="전체 조작 보기"
	guide_switch.flat=true
	guide_switch.add_theme_font_size_override("font_size",14)
	guide_heading.add_child(guide_switch)
	matchup_guide=column(rows,4)
	var table:=GridContainer.new()
	table.columns=4
	table.add_theme_constant_override("h_separation",18)
	table.add_theme_constant_override("v_separation",4)
	matchup_guide.add_child(table)
	for heading in ["상대의 동작","내 대응","입력","접촉 결과"]:
		table.add_child(label_for(heading,13,SUB))
	for matchup in MATCHUPS:
		table.add_child(label_for(matchup[0],15,CREAM))
		table.add_child(label_for(matchup[1],15,MINT))
		table.add_child(label_for(matchup[2],15,GOLD))
		table.add_child(label_for(matchup[3],15,CREAM))
	matchup_guide.add_child(HSeparator.new())
	matchup_guide.add_child(label_for("스턴 시간은 머리 위에 표시돼. 잡힌 동안에는 회복이 느려져.",14,SUB))
	matchup_guide.add_child(label_for("상대 테두리   ·   녹색 공격 우세   /   노랑 대등한 공방   /   빨강 공격 막힘",14,MINT))
	hunt_guide=column(rows,7)
	hunt_guide.add_child(label_for("서쪽 숲   ·   6.4 kg으로 시작",18,CREAM))
	hunt_guide.add_child(label_for("미니맵 왼쪽 금빛 점에서 질량 조각이 계속 생겨. 밟으면 흡수해.",15,SUB))
	hunt_guide.add_child(label_for("강가   ·   랩터와 볏공룡 사냥",18,MINT))
	hunt_guide.add_child(label_for("달려서 다리를 노리고, 스턴에 걸린 공룡은 R로 잡아. 넘어진 상대는 좌클릭으로 내려쳐.",15,SUB))
	hunt_guide.add_child(label_for("동쪽 분지   ·   1.05 t 티라노사우루스",18,GOLD))
	hunt_guide.add_child(label_for("65 kg부터 티라노가 너를 인식해. 테스트 중에는 231 kg까지 줄어든 뒤에도 계속 싸워.",15,SUB))
	bindings_guide=column(rows,3)
	for pair in BINDINGS:
		var line:=row(bindings_guide)
		var key:=label_for(pair[0],15,MINT)
		key.custom_minimum_size.x=113
		line.add_child(key)
		line.add_child(label_for(pair[1],15))
	guide_switch.pressed.connect(func(): _show_bindings(not bindings_guide.visible))
	_show_bindings(false)
	rows.add_child(HSeparator.new())
	var choices:=row(rows,10)
	select=OptionButton.new()
	select.custom_minimum_size.x=175
	select.add_theme_font_size_override("font_size",16)
	for v in options: select.add_item(v)
	select.select(0)
	choices.add_child(select)
	select.item_selected.connect(_scenario_choice)
	restart_btn=button_for("선택한 훈련으로 재시작")
	choices.add_child(restart_btn)
	restart_btn.pressed.connect(func(): scenario_requested.emit(select.selected))
	intervention_btn=button_for("파운딩 개입 연습   F3")
	choices.add_child(intervention_btn)
	intervention_btn.pressed.connect(func(): intervention_requested.emit())
	pin_escape_btn=button_for("깔려서 탈출   F6")
	pin_escape_btn.tooltip_text="F6 정면 제압 · Shift+F6 뒤제압 · 1 / 2 / 3 탑승자 체급"
	choices.add_child(pin_escape_btn)
	pin_escape_btn.pressed.connect(func(): pin_escape_requested.emit())
	grip_practice_btn=button_for("잡기·삼키기   F4")
	choices.add_child(grip_practice_btn)
	grip_practice_btn.pressed.connect(func(): grip_practice_requested.emit())
	lesson_choice=row(rows,10)
	lesson_choice.add_child(label_for("연습할 기술",14,MINT))
	lesson_select=OptionButton.new()
	lesson_select.add_theme_font_size_override("font_size",15)
	for i in Tutorial.LESSONS.size():
		lesson_select.add_item("%d. %s" % [i+1,Tutorial.LESSONS[i].title])
	lesson_choice.add_child(lesson_select)
	trial_description=label_for(DRILLS[0],14,SUB)
	rows.add_child(trial_description)
	var actions:=row(rows,9)
	growth_btn=button_for("성장 노드")
	actions.add_child(growth_btn)
	growth_btn.pressed.connect(func(): show_growth(true))
	var prologue_btn:=button_for("쥬라기 튜토리얼")
	prologue_btn.tooltip_text="핵을 맞고 흩어진 거인이 쥬라기 숲에서 깨어난다 · 쥐에게 날려 작아진 뒤 자원을 흡수해 복수하기"
	actions.add_child(prologue_btn)
	prologue_btn.pressed.connect(func(): prologue_requested.emit())
	var city_btn:=button_for("도시 파괴 데모   F9")
	city_btn.tooltip_text="현대 시가지 · 탱크·헬기·전투기를 상대로 도시를 부수며 커지기"
	actions.add_child(city_btn)
	city_btn.pressed.connect(func(): city_requested.emit())
	var village_btn:=button_for("중세 마을   F10")
	village_btn.tooltip_text="중세 판타지 마을 · 사람 크기로 섞여 있다가 훔쳐 먹고 흡수하며 천천히 커지기"
	actions.add_child(village_btn)
	village_btn.pressed.connect(func(): village_requested.emit())
	var jurassic_btn:=button_for("쥬라기 시대   F5",true)
	jurassic_btn.tooltip_text="새 조작과 카메라 · 10 cm로 추락해 쥐에게 복수하고 거대 공룡까지 쓰러뜨리는 한 판"
	choices.add_child(jurassic_btn)
	jurassic_btn.pressed.connect(func(): jurassic_requested.emit())
	var dojo_btn:=button_for("새 대전 연습장   F11")
	dojo_btn.tooltip_text="새 조작과 카메라 · 비슷한 거인, 5배 큰 거인과 대전"
	choices.add_child(dojo_btn)
	dojo_btn.pressed.connect(func(): dojo_requested.emit())
	quick_duel=button_for("공룡 시대 바로 시작")
	quick_duel.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(quick_duel)
	quick_duel.pressed.connect(func(): scenario_requested.emit(Hunt.MODE if select.selected==0 else 0))
	primary=button_for("3인 대련 시작   ↵",true)
	primary.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	actions.add_child(primary)
	primary.pressed.connect(_primary)

func _show_bindings(show_keys:bool) -> void:
	bindings_guide.visible=show_keys
	var hunting:bool=select==null or select.selected==Hunt.MODE
	matchup_guide.visible=not show_keys and not hunting
	hunt_guide.visible=not show_keys and hunting
	guide_title.text="조작" if show_keys else ("사냥 경로" if hunting else "전투 상성표")
	guide_switch.text="돌아가기" if show_keys else "전체 조작 보기"

func _scenario_choice(i:int) -> void:
	_show_bindings(false)
	menu_place.text="백악기 계곡" if i==Hunt.MODE else "사암 경기장"
	trial_description.text=DRILLS[i]
	lesson_choice.visible=i==6
	intervention_btn.visible=i==0
	pin_escape_btn.visible=i==0
	grip_practice_btn.visible=i==0
	quick_duel.text="공룡 시대 바로 시작" if i==0 else "자유 대련 바로 시작"
	if first_menu or result_menu:
		primary.text="3인 대련 시작   ↵" if i==0 else ("공룡 시대 시작   ↵" if i==Hunt.MODE else ("튜토리얼 시작   ↵" if i==6 else "대련 시작   ↵"))

func _primary() -> void:
	if first_menu or result_menu: scenario_requested.emit(select.selected)
	else: resume_requested.emit()

func open_menu(title:String, desc:String, ended:=false) -> void:
	clear_grip_hover()
	if cues: cues.hide()
	prop_hint.hide()
	result_menu=ended
	modal_title.text=title
	modal_desc.text=desc
	_show_bindings(false)
	_scenario_choice(select.selected)
	restart_btn.visible=not(first_menu or ended)
	if not ended and not first_menu: primary.text="계속하기   ↵"
	shade.show()
	primary.grab_focus()

func close_menu() -> void:
	if growth_view!=null: growth_view.hide()
	first_menu=false
	result_menu=false
	shade.hide()

func say(words:String, seconds:=1.8) -> void:
	feed_message=words
	feedback.text=words
	feed_time=seconds

func status(f) -> String:
	if f.grace>0.0: return "탈출 무적 · %.1f초" % f.grace
	if f.stun_left>0.0: return ("붙잡힌 스턴" if f.state=="held" else "스턴")+" · %.1f초" % f.stun_left
	if f.state in ["punch","kick","stomp","clothesline"]:
		if f.strike_followup and f.state in ["punch","kick"]: return "왼손 훅" if f.state=="punch" else "하단 돌려차기"
		return {"punch":"주먹질","kick":"발차기","stomp":"밟기","clothesline":"오른팔 걸기"}[f.state]
	if f.state=="brake" and f.brace_amount>.50: return "수그려 버티기"
	if f.state=="brake" and f.move_speed<=.08: return "정지"
	if f.state=="run" and f.shoulder_charged: return "한쪽 어깨 돌격"
	if f.state=="shove" or f.state=="grab":
		var action_name:String=STATE_NAMES[f.state]
		if f.hand_active(): return action_name+" · 손이 닿는 순간"
		var windup:=.18 if f.state=="shove" else .15
		return action_name+(" · 준비" if f.action_time<windup else " · 손 회수")
	return STATE_NAMES.get(f.state,"접촉 중")

# Convert the world lean vector into each fighter's own front/right/back/left.
func lean_name(f) -> String:
	if f.lean.length() < .12: return "안정"
	var axis: Vector2=f.lean.normalized()
	var facing_dir: Vector2=f.facing
	var side: Vector2=Vector2(-facing_dir.y,facing_dir.x)
	var front := axis.dot(facing_dir)
	var right := axis.dot(side)
	if absf(right)>absf(front): return "오른쪽 쏠림" if right>0 else "왼쪽 쏠림"
	return "앞으로 쏠림" if front>0 else "뒤로 쏠림"

func update_meter(m:Dictionary,f) -> void:
	var at_floor:bool=f.arena_survival and is_equal_approx(f.mass,f.ARENA_MIN_MASS)
	m.mass.text=("최소 질량  " if at_floor else "질량  ")+mass_units(f.mass*f.display_mass_scale)
	m.stat.text="순간 전투력 %.1f    ·    손실 %s" % [f.combat_power(),mass_units(f.mass_lost*f.display_mass_scale)]
	if f.carried_prop_mass>0.:
		m.stat.text="전투력 %.1f (물건 +%.1f) · 손실 %s" % [f.combat_power(),f.carried_power_bonus(),mass_units(f.mass_lost*f.display_mass_scale)]
	var mass_percent:float=f.mass/maxf(f.start_mass,1)*100
	if m.fighter_id!=f.get_instance_id():
		m.fighter_id=f.get_instance_id()
		m.hp.max_value=100
	m.hp.max_value=maxf(m.hp.max_value,mass_percent)
	m.hp.value=mass_percent
	m.state.text=status(f)
	var part = f.get("hit_part")
	var age = f.get("impact_age")
	if age!=null and float(age)<0.85 and PART_NAMES.has(part):
		m.state.text += "   ·   %s 피격" % PART_NAMES[part]
	elif age!=null and float(age)<0.85 and part=="recoil":
		m.state.text += "   ·   공격 반동"
	var height := float(f.balance_height()) if f.has_method("balance_height") else lerpf(0.62,0.36,float(f.brace_amount))
	m.body.set_readout(f.upper_ratio,height)
	m.ratio.text="상단 %d  /  하단 %d" % [roundi(f.upper_ratio*100),roundi((1.0-f.upper_ratio)*100)]
	var height_name := "낮음" if height<.45 else ("높음" if height>.69 else "중간")
	m.readout.text="중심 %s   ·   %s" % [height_name,lean_name(f)]
	m.risk.value=clampf(f.lean.length(),0.0,1.0)*100

func refresh(dt:float,a,b,trial:int,remaining_enemies:int=1,auto_move:bool=true,view_right:=Vector2.RIGHT) -> void:
	update_meter(meters[0],a)
	update_meter(meters[1],b)
	meters[0].matchup.text="달리기 속도  %.1f / %.1f" % [a.move_speed,a.TOP_SPEED*maxf(1.,a.speed_scale)]
	var band:int=a.attack_band_against(b)
	meters[1].matchup.text="내 공격   "+MATCH_NAMES[band]
	if trial==Hunt.MODE and b.overlooks(a):
		meters[1].matchup.text="티라노에 매달림" if a.link_owner!=null and a.link_owner.partner==b else "빨강 · 티라노가 나를 알아채지 못함"
	meters[1].matchup.add_theme_color_override("font_color",MATCH_COLORS[band])
	meters[1].nameplate.text=str(b.get_meta("opponent_name","청록 거인")) + ("  ·  %d인 대련" % (remaining_enemies+1) if trial in [0,5] else "  ·  상대")
	ribbon.visible=trial!=6 and not clean_view
	for m in meters: m.box.visible=not clean_view
	lesson_box.visible=trial==6
	map_box.visible=trial==Hunt.MODE and not shade.visible
	var movement:="자동 달리기" if auto_move else ("제동 중" if a.move_speed>.12 else "정지")
	if a.state=="brace": movement="제자리 방어"
	if a.get_meta("prop_braced",false): movement="회전하며 이동" if a.move_speed>.15 else "제자리 회전"
	if a.state in ["idle","run","brake","brace"] and a.move_speed>.12:
		movement+="  %.1f" % a.move_speed
		if a.move_speed>=a.slide_min_speed() and a.grace<=0.0 and a.carried_prop_mass<=0.: movement+="  ·  우클릭 태클"
	form.text="%s   ·   %s   ·   %s" % ["백악기 계곡" if trial==Hunt.MODE else options[clampi(trial,0,options.size()-1)],movement,status(a)]
	lesson_keys.text="%s     ·     T  다시 연습     ·     Esc  연습 선택" % movement
	var grappling:bool=a.state in ["holding","held"] and a.link_owner!=null
	var mutual:bool=grappling and a.link_owner.dual_clinch
	var captive=a.link_owner.partner if a.link_owner!=null else null
	var finishing:bool=captive!=null and captive.finisher_floor>0.0
	var riding:bool=a.link_owner!=null and a.link_owner.connection=="ride" and a.link_owner.rider==a
	var resisting:bool=a.link_owner!=null and a.link_owner.partner==a and a.link_owner.connection in ["mount","ride"]
	var pinning_dino:bool=a.link_owner!=null and a.link_owner.connection=="mount" and a.link_owner.rider==a and captive.get_meta("dinosaur",false)
	var bucking:bool=resisting or riding or (a.link_owner!=null and a.link_owner.connection=="mount" and a.link_owner.buck_strain>.02)
	var spinning:bool=a.link_owner!=null and a.link_owner.rider==a and a.link_owner.spin_active
	var spin_ready:bool=a.link_owner!=null and a.link_owner.rider==a and a.link_owner.can_spin_monster()
	clash_box.visible=a.state=="clash" or grappling or finishing or bucking
	if spinning:
		var turns_per_second:float=absf(a.link_owner.spin_rate)/TAU
		clash.text="회전 속도   %.2f바퀴/초" % turns_per_second
		clash_bar.value=100.*smoothstep(0.,1.,turns_per_second)
	elif bucking:
		var link=a.link_owner
		var part:=joint_name(link.ride_joint,link.ride_part) if link.connection=="ride" else ("뒤제압" if link.rear_grip else "정면 제압")
		var tilt:Vector2=link.rider_lean
		var balance:="밀착" if link.attachment_security()>=1.25 else "안정"
		if tilt.length()>.055:
			var screen:=Vector2(tilt.dot(view_right),tilt.dot(Vector2(-view_right.y,view_right.x)))
			var arrow:String=["→","↘","↓","↙","←","↖","↑","↗"][posmod(roundi(screen.angle()/(PI*.25)),8)]
			balance=arrow+" 기울어짐"
		if riding and (link.ride_part in ["tail","legs","head"] or (link.rear_grip and link.ride_part in ["torso","arms"])):
			var pressure:=clampf(link.footing_load,0.,1.)
			var region:String="뒤잡기" if link.ride_part in ["torso","arms"] else part
			var action:String="목 하중" if link.ride_part=="head" else "균형 붕괴"
			clash.text="%s · %s %d%% · 이탈 %d%%" % [region,action,roundi(100.*pressure),roundi(100.*link.buck_strain)]
			clash_bar.value=100.*pressure
		else:
			clash.text="%s %s · 이탈 %d%%" % [part,balance,roundi(100.*link.buck_strain)]
			clash_bar.value=100.*link.buck_strain
	elif finishing:
		clash.text=("머리 제압" if a.link_owner.head_grip else "파운딩")+"  ·  해제까지 질량 %.0f" % ceilf(captive.finisher_damage_left)
		clash_bar.value=100.0*captive.finisher_damage_left/captive.finisher_floor
	elif mutual:
		var opponent=a.link_owner.partner if a==a.link_owner.rider else a.link_owner.rider
		clash.text="정면 맞잡기   ·   나 %.0f kg / 상대 %.0f kg" % [a.mass,opponent.mass]
		clash_bar.value=100.*a.mass/(a.mass+opponent.mass)
	elif grappling:
		var strain:float=a.link_owner.grip_strain
		var grip_name:=joint_name(a.link_owner.grip_joint,a.link_owner.grip_part)+" 붙잡기"
		if a.link_owner.rear_grip: grip_name="뒤잡기 · "+joint_name(a.link_owner.grip_joint,a.link_owner.grip_part)
		var throw_progress:float=a.link_owner.takedown_progress
		if a.state=="holding" and strain>=.45:
			clash.text=grip_name+"  ·  손 풀림 %d%%" % roundi(strain*100)
			clash_bar.value=100.*strain
		else:
			clash.text=grip_name+"   ·   "+("넘어뜨리기 %d%%" % roundi(throw_progress*100) if a.state=="holding" else "탈출 %d%%" % roundi(strain*100))
			clash_bar.value=100.0*(throw_progress if a.state=="holding" else strain)
	elif a.state=="clash":
		var odds:float=a.clash_meter
		clash.text="좌클릭 연타　%s　%.1f초" % ["우세" if odds>.14 else ("열세" if odds<-.14 else "팽팽"),a.clash_time_left]
		clash_bar.value=clampf((odds+1.0)*50.0,0.0,100.0)
	feed_time-=dt
	if a.grace>0.0:
		feedback.text=("연속 제압 탈출" if a.control_escape_active else "탈출 무적")+"   ·   %.1f초   ·   빈 곳을 가리켜 거리를 벌려." % a.grace
		return
	if spinning:
		feedback.text="커서 방향으로 이동 · 스페이스로 발 멈추기 · 원하는 방향으로 휘두를 때 우클릭 떼기"
		return
	if mutual:
		feedback.text="좌클릭 주먹 · W 발로 밀기 · 우클릭 유지로 회전 던지기 · R 놓기" if spin_ready else "좌클릭 주먹 · 우클릭 / W 발로 밀기 · R 놓기"
		return
	if is_instance_valid(a.swallow_target):
		feedback.text="입으로 가져가는 중   ·   우클릭으로 놓기"
		return
	if pinning_dino:
		feedback.text="공룡 제압 중 · 좌클릭 파운딩 · R 내려오기"
		return
	if resisting:
		feedback.text="커서를 떨어뜨릴 쪽으로 확 꺾어. 마우스 버튼 연타로도 몸부림칠 수 있어."
		return
	if a.state=="holding":
		if spin_ready:
			feedback.text="우클릭을 눌러 회전 · 떼면 던지기 · 좌클릭 주먹 · W 무릎찍기"
		elif captive!=null and a.link_owner.one_hand():
			feedback.text="마우스로 휘두르고 우클릭으로 던지기 · 좌클릭 주먹 · W 무릎찍기"
		else:
			feedback.text=("마우스를 좌우로 당겨 넘어뜨리기 · " if a.link_owner.rear_grip else "")+"좌클릭 주먹 · W 무릎찍기 · 우클릭 놓기"
		if a.link_owner.can_swallow(): feedback.text+="   |   R 삼키기 ×2"
		return
	if riding:
		var release_action:="우클릭 유지 → 떼서 던지기" if spin_ready else "우클릭 놓기"
		if a.link_owner.ride_part=="tail" or (a.link_owner.rear_grip and a.link_owner.ride_part in ["torso","arms"]):
			feedback.text="Q + 옆으로 당겨 균형 무너뜨리기 · 좌클릭 타격 · "+release_action
		elif a.link_owner.ride_part=="legs" and a.link_owner.partner.get_meta("dinosaur",false):
			feedback.text="Q 다리에 매달려 발걸기 · 좌클릭 내려치기 · "+release_action
		elif a.link_owner.ride_part=="head" and a.link_owner.partner.get_meta("dinosaur",false):
			feedback.text="Q + 옆으로 당겨 목에 하중 싣기 · 좌클릭 타격 · "+release_action
		else: feedback.text="좌클릭 내려치기 · Q 버티기 · "+release_action
		return
	if a.state=="held":
		if a.link_owner.rider.swallow_target==a: feedback.text="입으로 끌려간다! 손이 풀리기 직전이라면 마지막으로 연타해."
		elif a.link_owner.one_hand(): feedback.text="한 손에 잡혔어. 손이 흔들릴 때 좌클릭이나 우클릭을 연타해."
		else: feedback.text="잡혔어. 좌클릭이나 우클릭을 연타해 손을 풀어."
		return
	if feed_time>0:
		feedback.text=feed_message
		return
	if a.stun_left>0.0:
		feedback.text="스턴 회복 중 · 남은 시간은 거인 머리 위에 표시돼."
	elif b.stun_left>0.0 and not b.grounded_target():
		feedback.text="상대가 스턴에 걸렸어. 손이 닿는 곳에서 R로 머리를 잡아."
	elif a.state=="down" or a.state=="rise":
		feedback.text="손과 무릎을 짚고 일어나는 중에는 타격에 약해."
	elif a.state=="mounted":
		feedback.text="상대를 제압했어. 좌클릭으로 내려쳐."
	elif b.state in ["down","rise"] and not a.grounded_target():
		feedback.text="상대가 땅을 짚고 있어. 좌클릭 파운딩 · 우클릭 밟기 · R 올라타기."
	elif clash_box.visible:
		feedback.text="두 손이 맞물렸어. 좌클릭을 연타해 밀어내."
	elif a.state=="stagger":
		feedback.text="지지발이 흔들려. 다음 충격에 넘어질 수 있어."
	elif not auto_move and a.move_speed>.15:
		feedback.text="두 발로 제동하는 중이야. 스페이스를 누르고 있으면 멈춰."
	elif a.push_windup>=1.0:
		feedback.text="두 손 밀기 준비 · 상대 상체에 닿을 때 좌클릭을 떼."
	elif a.brace_amount>.55:
		feedback.text="웅크려 방어 중 · 발차기·태클·점프를 막아. 두 손 밀기에 주의해."
	elif b.state=="grab":
		feedback.text="상대가 가슴 쪽으로 손을 뻗어. 밀어내거나 달리던 중이라면 W로 다리를 노려."
	elif b.state=="jump":
		feedback.text="상대가 뛰었어. Q로 숙이거나 준비한 좌클릭을 떼서 두 손으로 밀어."
	elif b.shoulder_charged:
		feedback.text="상대가 어깨를 낮춰 돌격해 와. Q를 눌러 수그려 버텨."
	elif a.shoulder_charged:
		feedback.text="어깨 돌격! 앞어깨로 정면을 맞히면 더 세게 밀려나."
	else:
		feedback.text="상대 테두리   ·   녹색 공격 우세   /   노랑 대등한 공방   /   빨강 공격 막힘"

# --- Growth tree overlay ---------------------------------------------------------

func build_growth_overlay() -> void:
	var dim:=ColorRect.new()
	dim.color=Color("#0b1714d0")
	dim.mouse_filter=Control.MOUSE_FILTER_STOP
	ui.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new()
	dim.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card:=PanelContainer.new()
	card.add_theme_stylebox_override("panel",panel_style(INK,22))
	center.add_child(card)
	var rows:=column(card,10)
	var header:=row(rows,12)
	var title:=label_for("성장 노드",26,GOLD)
	header.add_child(title)
	var note:=label_for("흡수한 재료는 판이 끝나도 쌓이고, 개방한 노드는 영구로 남아.",14,SUB)
	note.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	note.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	header.add_child(note)
	var close:=button_for("닫기   Esc")
	close.pressed.connect(func(): show_growth(false))
	header.add_child(close)
	growth_chips=row(rows,18)
	growth_totals=label_for("",1,SUB)
	growth_totals.hide()
	rows.add_child(growth_totals)
	rows.add_child(HSeparator.new())
	growth_tree=GrowthTree.new()
	growth_tree.node_chosen.connect(_focus_growth_node)
	rows.add_child(growth_tree)
	rows.add_child(HSeparator.new())
	var detail:=row(rows,14)
	var words:=column(detail,3)
	words.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	words.custom_minimum_size.x=560
	growth_detail_title=label_for("",19,CREAM)
	words.add_child(growth_detail_title)
	growth_detail_desc=label_for("",15,SUB)
	growth_detail_desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	words.add_child(growth_detail_desc)
	growth_detail_cost=label_for("",15,GOLD)
	words.add_child(growth_detail_cost)
	growth_unlock=button_for("개방",true)
	growth_unlock.custom_minimum_size=Vector2(170,48)
	growth_unlock.size_flags_vertical=Control.SIZE_SHRINK_CENTER
	growth_unlock.pressed.connect(func(): if not growth_focus.is_empty(): growth_unlock_requested.emit(growth_focus))
	detail.add_child(growth_unlock)
	rows.add_child(label_for("스킬   F 내려찍기 · V 누르고 들이마시기 · 잡고 F 박치기 · C 눈 레이저      게임 중 Tab으로 이 화면 열기",13,SUB))
	growth_view=dim
	dim.hide()

# The overlay and skill bar are built on first use: extra canvas items made at startup
# shift resource ids and with them the order of physics contacts in other modes.
func show_growth(show:bool) -> void:
	if growth_view==null:
		if not show: return
		build_growth_overlay()
	growth_view.visible=show
	if not show: return
	ui.move_child(growth_view,-1)
	if growth_focus.is_empty(): growth_focus=_first_open_node()
	if growth_tree!=null: growth_tree.selected=growth_focus
	refresh_growth()

func _first_open_node() -> String:
	if growth==null: return Growth.NODES[0].id
	for n in Growth.NODES:
		if growth.node_state(n.id)=="open": return n.id
	for n in Growth.NODES:
		if growth.node_state(n.id)=="short": return n.id
	return Growth.NODES[0].id

func _focus_growth_node(id:String) -> void:
	growth_focus=id
	_refresh_growth_detail()

func growth_totals_text() -> String:
	if growth==null: return ""
	var parts:=[]
	for m in Growth.MATERIALS:
		parts.append("%s %s" % [Growth.MATERIAL_NAMES[m],Growth.amount_text(growth.totals[m])])
	return "   ·   ".join(parts)

func refresh_growth() -> void:
	if growth==null or growth_tree==null: return
	growth_totals.text=growth_totals_text()
	for child in growth_chips.get_children(): child.queue_free()
	for m in Growth.MATERIALS:
		var chip:=label_for("●  %s  %s" % [Growth.MATERIAL_NAMES[m],Growth.amount_text(growth.totals[m])],17,Growth.MATERIAL_COLORS[m])
		growth_chips.add_child(chip)
	growth_tree.growth=growth
	growth_tree.refresh()
	_refresh_growth_detail()
	if growth_line!=null: growth_line.text=growth_totals_text()

func _refresh_growth_detail() -> void:
	if growth==null or growth_detail_title==null: return
	var n:=Growth.node_by_id(growth_focus)
	if n.is_empty():
		growth_detail_title.text=""
		growth_detail_desc.text=""
		growth_detail_cost.text=""
		growth_unlock.hide()
		return
	var state:String=growth.node_state(n.id)
	growth_detail_title.text=n.name
	growth_detail_title.add_theme_color_override("font_color",GrowthTree.column_tint(int(n.col)))
	growth_detail_desc.text=n.desc
	var need:=[]
	for m in n.cost:
		need.append("%s %s / %d" % [Growth.MATERIAL_NAMES[m],Growth.amount_text(growth.totals[m]),int(n.cost[m])])
	var cost:=("비용   "+"   ·   ".join(need)) if not need.is_empty() else "기본 장착"
	if state=="locked":
		cost+="      선행: "+", ".join(n.requires.map(func(r): return Growth.node_by_id(r).name))
	growth_detail_cost.text=cost
	growth_detail_cost.add_theme_color_override("font_color",RED if state in ["locked","short"] else GOLD)
	growth_unlock.show()
	growth_unlock.text={"owned":"개방됨","open":"개방하기","short":"재료 부족","locked":"잠김"}[state]
	growth_unlock.disabled=state!="open"


# --- Skill bar --------------------------------------------------------------------

func build_skill_bar() -> void:
	skill_box=attach_box(ui,Vector2.ZERO,Vector2.ZERO,0)
	var col:=column(skill_box,4)
	skill_row=row(col,8)
	skill_materials=label_for("",12,SUB)
	skill_materials.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(skill_materials)
	skill_box.hide()

func _make_slot() -> Dictionary:
	var panel:=PanelContainer.new()
	panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel",panel_style(Color("#24413a"),8))
	skill_row.add_child(panel)
	var col:=column(panel,1)
	col.custom_minimum_size.x=84
	var key:=label_for("",13,GOLD)
	key.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(key)
	var name_label:=label_for("",14,CREAM)
	name_label.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(name_label)
	var bar:=meter(col,MINT,4)
	return {"panel":panel,"key":key,"name":name_label,"bar":bar}

func update_skills(slots:Array) -> void:
	if skill_box==null:
		if slots.is_empty(): return
		build_skill_bar()
	skill_box.visible=not slots.is_empty() and not shade.visible
	if slots.is_empty(): return
	while skill_slots.size()<slots.size(): skill_slots.append(_make_slot())
	for i in skill_slots.size():
		var view:Dictionary=skill_slots[i]
		view.panel.visible=i<slots.size()
		if i>=slots.size(): continue
		var slot:Dictionary=slots[i]
		var left:float=slot.left
		var ready:bool=left<=0.
		view.key.text=slot.key
		view.name.text=slot.name if ready or slot.active else "%s  %.1f" % [slot.name,left]
		view.name.add_theme_color_override("font_color",GOLD if slot.active else (CREAM if ready else SUB))
		view.bar.value=100.*(1.-clampf(left/maxf(.01,float(slot.full)),0.,1.))
		view.panel.add_theme_stylebox_override("panel",panel_style(Color("#5a4325") if slot.active else (Color("#24413a") if ready else Color("#1b2b27")),8))
	skill_materials.text=("" if map_box.visible else growth_totals_text()+"      ")+"Tab 성장 노드"
	skill_box.reset_size()
	skill_box.position=Vector2(round((ui.size.x-skill_box.size.x)*.5),ui.size.y-skill_box.size.y-100.)

func hunt_readout(player,hunt,story_goal:="") -> void:
	if not valley_map.bodies.is_empty(): valley_map.queue_redraw()
	valley_map.story=hunt.story
	map_caption.text="하늘색 점 · 추락 지점" if hunt.story else "서쪽 금빛 점 · 질량 보급"
	if hunt.story:
		hunt_goal.text=story_goal
		growth_line.text=growth_totals_text()
		return
	var ready:bool=player.mass>=Hunt.CHALLENGE_MASS
	var goal:String=("티라노 교전 중" if hunt.boss_alert else "티라노 도전 가능") if ready else "성장   %s / 65 kg" % mass_units(player.mass)
	hunt_goal.text=goal+"   ·   사냥 %d" % hunt.hunts
	growth_line.text=growth_totals_text()

func show_object_info(info:String,cursor:Vector2) -> void:
	prop_hint.visible=not shade.visible and not info.is_empty()
	if prop_hint.visible:
		if prop_hint.text!=info:
			prop_hint.text=info
			prop_hint.reset_size()
		prop_hint.position=(cursor+Vector2(15,20)).clamp(Vector2(5,5),ui.size-prop_hint.size-Vector2(5,5))
