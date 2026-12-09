extends Node3D
# 클릭 조작 (공룡 시대·쥬라기 튜토리얼).
#   바닥 좌클릭: 그 지점까지 걸어가서 멈춘다. 누르고 있으면 커서를 따라 걷는다.
#   몹·사물 위: 커서가 주먹으로 바뀐다. 좌클릭 때리기(멀면 다가가서), 우클릭 잡기.
#   스페이스: 그 자리에 멈춘다.
# main.gd는 drive / steer_point / 클릭 분기만 이곳에 묻는다.

var enabled := false
var has_goal := false
var follow := false
var goal := Vector3.ZERO
var right_grab := false
# A prop clicked from afar: walk there, then punch it.
const STRIKE_REACH := 2.0
var strike_prop: Node3D
var strike_point := Vector3.ZERO
# The same for picking a prop up with a right click.
const GRAB_REACH := 5.0
var grab_prop: Node3D
var hover_kind := "ground"
var marker: MeshInstance3D
var fist: ImageTexture
var cursor_shown := ""

func _ready() -> void:
	marker=MeshInstance3D.new()
	var ring:=TorusMesh.new()
	ring.inner_radius=.30
	ring.outer_radius=.40
	ring.rings=24
	ring.ring_segments=6
	marker.mesh=ring
	var mat:=StandardMaterial3D.new()
	mat.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color=Color("9dffc4")
	mat.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	marker.material_override=mat
	marker.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	marker.hide()
	add_child(marker)
	fist=make_fist()

func reset(on:bool) -> void:
	enabled=on
	has_goal=false
	follow=false
	right_grab=false
	marker.hide()
	set_cursor("ground")

func set_goal(point:Vector3) -> void:
	goal=Vector3(point.x,0.,point.z)
	has_goal=true

func stop() -> void:
	strike_prop=null
	grab_prop=null
	has_goal=false
	follow=false
	marker.hide()

func steer_point(aim:Vector3) -> Vector3:
	return goal if enabled and has_goal else aim

# What the pointer is over: a living animal, a breakable/liftable prop, or the floor.
func kind_at(game, screen:Vector2) -> String:
	var contact:Dictionary=game.cursor_contact(screen)
	if contact.get("target")!=null: return "mob"
	if game.ground_target_at(game.fighters[0],screen)!=null: return "mob"
	if not game.arena.prop_contact(game.camera,screen,game.fighters[0]).is_empty(): return "prop"
	return "ground"

func tick(game, dt:float) -> void:
	if not enabled: return
	var player=game.fighters[0]
	if follow and game.has_pointer_aim: set_goal(game.aim_world)
	if is_instance_valid(strike_prop):
		if strike_prop.broken: stop()
		elif Vector2(strike_point.x-player.position.x,strike_point.z-player.position.z).length()<=STRIKE_REACH*player.size_factor*.9:
			var screen:Vector2=game.camera.unproject_position(strike_point)
			stop()
			game.taps[&"palm_press"]=screen
			game.taps[&"jab"]=screen
	if is_instance_valid(grab_prop):
		if not game.available_prop(player,grab_prop): stop()
		elif player.position.distance_to(game.prop_surface(player,grab_prop))<=GRAB_REACH*player.size_factor*.9:
			var item:=grab_prop
			stop()
			game.taps[KEY_R]=true
			game.taps[&"grip_pick"]={"item":item}
			game.taps[&"grip_screen"]=game.camera.unproject_position(item.global_position)
	if has_goal:
		var gap:=Vector2(goal.x-player.position.x,goal.z-player.position.z).length()
		if gap<maxf(.08,.35*player.size_factor) and not follow: stop()
	marker.visible=has_goal
	if has_goal:
		var s:=clampf(player.size_factor/.45,.12,4.)
		marker.position=goal+Vector3.UP*.02*s
		marker.scale=Vector3.ONE*s*(1.+.08*sin(Time.get_ticks_msec()*.008))
	hover_kind=kind_at(game,game.aim_screen) if game.has_pointer_aim else "ground"
	set_cursor(hover_kind)

func set_cursor(kind:String) -> void:
	var want:="fist" if kind in ["mob","prop"] and enabled else "arrow"
	if want==cursor_shown: return
	cursor_shown=want
	if DisplayServer.get_name()=="headless": return
	if want=="fist": Input.set_custom_mouse_cursor(fist,Input.CURSOR_ARROW,Vector2(16,14))
	else: Input.set_custom_mouse_cursor(null)

func _exit_tree() -> void:
	if DisplayServer.get_name()!="headless": Input.set_custom_mouse_cursor(null)

# A 32 px clenched fist drawn in code: four knuckles over a palm, thumb across.
static func make_fist() -> ImageTexture:
	var img:=Image.create(32,32,false,Image.FORMAT_RGBA8)
	img.fill(Color(0,0,0,0))
	var skin:=Color("f2c9a0")
	var line:=Color("3a2618")
	var shapes:=[]
	for k in 4: shapes.append([Vector2(9.+k*4.6,10.),3.4])
	var inside:=func(p:Vector2,grow:float) -> bool:
		if Rect2(6.-grow,10.-grow,20.+grow*2.,15.+grow*2.).has_point(p): return true
		if Rect2(4.-grow,16.-grow,9.+grow*2.,6.+grow*2.).has_point(p): return true
		for c in shapes:
			if p.distance_to(c[0])<=c[1]+grow: return true
		return false
	for y in 32:
		for x in 32:
			var p:=Vector2(x+.5,y+.5)
			if inside.call(p,0.): img.set_pixel(x,y,skin)
			elif inside.call(p,1.4): img.set_pixel(x,y,line)
	# Finger creases and the thumb's edge.
	for k in 3:
		var x:=int(11.3+k*4.6)
		for y in range(8,17): img.set_pixel(x,y,line)
	for x in range(5,14): img.set_pixel(x,16,line)
	return ImageTexture.create_from_image(img)
