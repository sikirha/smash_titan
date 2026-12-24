extends SceneTree
# Film strips of single moves from the side, to check poses without a graphics card.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 420x420 -s res://tools/dojo_film.gd -- <out.png> <scene> [seconds] [every n ticks] [gap]
const DT := 1./60.
var dojo
var me
var foe
var cam:Camera3D

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var scene:String=args[1]
	var time:=float(args[2]) if args.size()>2 else 1.
	var every:=int(args[3]) if args.size()>3 else 4
	var gap:=float(args[4]) if args.size()>4 else .55
	dojo=load("res://dojo.tscn").instantiate()
	root.add_child(dojo)
	await process_frame
	dojo.set_physics_process(false)
	dojo.start({"mode":"equal","level":.5,"upper":.5,"skills":["inhale","laser"]})
	dojo.bots.clear()
	for p in dojo.game.props: p.queue_free()
	dojo.game.props.clear()
	dojo.hud.hide()
	me=dojo.hero
	foe=dojo.rivals[0]
	for f in [me,foe]: f.intent.clear()
	me.position=Vector3(-26. if gap>2. else 0.,0,0)
	foe.position=me.position+Vector3(gap*foe.h,0,0)
	me.facing=Vector2(1,0)
	foe.facing=Vector2(-1,0)
	me.intent.aim=foe.position
	foe.intent.aim=me.position
	cam=Camera3D.new()
	dojo.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.size=me.h*1.75
	cam.current=true
	for i in 20: dojo.game.step(DT)
	var pics:=[]
	var n:=0
	while n*DT<time:
		call(scene,n)
		dojo.game.step(DT)
		if n%every==0:
			var mid:Vector3=(me.position+foe.position)*.5
			if scene in ["walk","run"] or gap>2.: mid=me.position
			cam.position=mid+Vector3(0,me.h*.62,me.h*5.)
			cam.rotation=Vector3(-.04,0,0)
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			# Without the empty strip below the ground.
			img.convert(Image.FORMAT_RGB8)
			img.crop(img.get_width(),int(img.get_height()*.86))
			pics.append(img)
			print("%d t=%.2f me=%s/%s foe=%s hp=%.0f" % [pics.size(),n*DT,me.state,me.move_name,foe.state,foe.hp])
		n+=1
	var cols:=6
	var w:int=pics[0].get_width()
	var hh:int=pics[0].get_height()
	var sheet:=Image.create_empty(w*mini(cols,pics.size()),hh*ceili(pics.size()/float(cols)),false,Image.FORMAT_RGB8)
	for i in pics.size(): sheet.blit_rect(pics[i],Rect2i(0,0,w,hh),Vector2i((i%cols)*w,(i/cols)*hh))
	sheet.save_png(args[0])
	quit()

func tap(b:String) -> void:
	me.intent.press(b)
	me.intent.release(b)

func combo(n:int) -> void:
	if n in [0,14,30]: tap("punch")

func kick(n:int) -> void:
	if n==0: tap("kick")

func sweep(n:int) -> void:
	if n in [0,18]: tap("kick")

func push(n:int) -> void:
	if n==0: me.intent.press("punch")

func knee(n:int) -> void:
	if n==0: tap("grab")
	if n==40: tap("kick")

func spin(n:int) -> void:
	if n==0: tap("grab")
	if n==28: me.intent.press("kick")
	if n==110: me.intent.release("kick")

func dive(n:int) -> void:
	if n==0: tap("jump")

func slide(n:int) -> void:
	me.intent.move=Vector2(1,0) if n<150 else Vector2.ZERO
	if n==maxi(30,int((foe.position.x+26.)/me.h*18.)): tap("kick")

func arm(n:int) -> void:
	me.intent.move=Vector2(1,0) if n<100 else Vector2.ZERO
	if n==40: me.intent.press("punch")
	if n==110: me.intent.release("punch")

func shoulder(n:int) -> void:
	me.intent.move=Vector2(1,0) if n<170 else Vector2.ZERO

func mount(n:int) -> void:
	if n==0: foe.lie_down(Vector2(1,0),9.)
	if n==12:
		me.intent.aim=foe.position
		tap("grab")
	if n>40 and n%9==0: tap("punch")

func hammer(n:int) -> void:
	if n==0: foe.lie_down(Vector2(1,0),9.)
	if n==12: tap("punch")

func face(n:int) -> void:
	if n==0:
		foe.enter("hurt")
		foe.stun=1.
		tap("grab")
	if n>24 and n%8==0: tap("punch")

func behind(n:int) -> void:
	if n==0:
		foe.facing=Vector2(1,0)
		foe.look=foe.facing
		foe.intent.aim=foe.position+Vector3(9,0,0)
		tap("grab")
	if n>24: me.intent.aim=me.position+Vector3(3,0,6. if (n/18)%2==0 else -6.)

func club(n:int) -> void:
	if n==0:
		dojo.world.spawn_food(me.position+Vector3(.3*me.h,0,0))
		me.take(dojo.game.props[0])
	if n==20: tap("punch")

func uplift(n:int) -> void:
	if n==0: me.intent.press("brace")
	if n==10:
		foe.intent.press("jump")
		foe.intent.release("jump")
	if foe.state=="dive" and foe.at().distance_to(me.at())<.55*me.h: me.intent.release("brace")

func lock(n:int) -> void:
	if n==0:
		tap("grab")
		foe.intent.press("grab")
		foe.intent.release("grab")
	if n==60: tap("kick")

func blows(n:int) -> void:
	if n in [0,20,40,62]: tap("punch" if n<60 else "kick")

func teeter(n:int) -> void:
	if n==0:
		foe.tilt=Vector2(.5,0)
		foe.tilt_vel=Vector2(.5,0)

func fall_back(n:int) -> void:
	if n==0:
		foe.start_fall(Vector2(1,0))
		me.start_fall(Vector2(1,0))
	if n>50:
		me.down_left=0.
		foe.down_left=0.

func walk(_n:int) -> void:
	me.intent.move=Vector2(.35,0)
	foe.position=Vector3(0,0,-60)

func run(_n:int) -> void:
	me.intent.move=Vector2(1,0)
	foe.position=Vector3(0,0,-60)
