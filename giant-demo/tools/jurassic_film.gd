extends SceneTree
# Film strips of the giant against one animal from the side, to check poses without a graphics card.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 420x360 -s res://tools/jurassic_film.gd -- <out.png> <scene> [animal] [seconds] [every n ticks]
# Scenes are the functions at the end; animals are the kinds in scripts/jurassic/beast.gd.
const DT := 1./60.
const MASS := {"repenomamus":3.2,"compsognathus":10.,"raptor":75.,"dilophosaurus":540.,"rex":4700.,"brachiosaurus":6500.}
var stage
var me
var foe
var cam:Camera3D

func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var scene:String=args[1]
	var kind:String=args[2] if args.size()>2 else "raptor"
	var time:=float(args[3]) if args.size()>3 else 1.5
	var every:=int(args[4]) if args.size()>4 else 6
	stage=load("res://jurassic.tscn").instantiate()
	stage.save_path=""
	stage.growth.save_path=""
	root.add_child(stage)
	await process_frame
	stage.set_physics_process(false)
	stage.start({"fresh":true,"chapter":1,"mass":MASS[kind]*(8. if scene=="tread" else 1.)})
	stage.hud.hide()
	stage.reach_mark.hide()
	for b in stage.beasts.duplicate():
		if foe==null and b.kind==kind: foe=b
		else: stage._remove(b)
	for p in stage.game.props: p.queue_free()
	stage.game.props.clear()
	me=stage.hero
	me.intent.clear()
	var spot:=Vector2.ZERO
	for i in 400:
		spot=stage.world.ring_point(3.*me.h,60.+3.*me.h)
		if stage.world.free_spot(spot,3.*me.h): break
	place(spot,1.05*foe.body.long[1]*foe.h+.4*me.h,-1.)
	cam=Camera3D.new()
	stage.add_child(cam)
	cam.projection=Camera3D.PROJECTION_ORTHOGONAL
	cam.near=.01
	cam.size=maxf(me.h*2.1,foe.h*(1.8 if kind!="brachiosaurus" else 1.3))
	cam.current=true
	call(scene,-1)
	for i in 10: stage.game.step(DT)
	var pics:=[]
	var n:=0
	while n*DT<time:
		call(scene,n)
		stage.game.step(DT)
		if n%every==0:
			var mid:Vector3=(me.position+foe.position)*.5 if not scene in ["leaproll","trodden"] else me.position
			cam.position=Vector3(mid.x,cam.size*.36,mid.z+me.h*2.5)
			cam.rotation=Vector3(-.10,0,0)
			await process_frame
			await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			img.convert(Image.FORMAT_RGB8)
			pics.append(img)
			print("%d t=%.2f me=%s/%s grip=%.2f foe=%s/%s hp=%.0f trip=%.2f pull=%.2f" % [pics.size(),n*DT,me.state,me.move_name,me.grip,foe.state,foe.move_name,foe.hp,foe.trip_load,me.pull_sum])
		n+=1
	var cols:=6
	var w:int=pics[0].get_width()
	var hh:int=pics[0].get_height()
	var sheet:=Image.create_empty(w*mini(cols,pics.size()),hh*ceili(pics.size()/float(cols)),false,Image.FORMAT_RGB8)
	for i in pics.size(): sheet.blit_rect(pics[i],Rect2i(0,0,w,hh),Vector2i((i%cols)*w,(i/cols)*hh))
	sheet.save_png(args[0])
	quit()

# The giant stands to the left; heading -1 turns the animal toward it, 1 away.
func place(at:Vector2,gap:float,heading:float) -> void:
	me.position=Vector3(at.x,0,at.y)
	foe.position=Vector3(at.x+gap,0,at.y)
	me.facing=Vector2(1,0)
	me.look=me.facing
	foe.facing=Vector2(heading,0)
	me.intent.aim=foe.position
	foe.intent.aim=me.position

func behind() -> void:
	place(me.at(),foe.body.long[0]*foe.h*.8+.45*me.h,1.)

func tap(b:String) -> void:
	me.intent.press(b)
	me.intent.release(b)

# Looks at a point of the animal as if the cursor were on it.
func point_at(p:Vector3) -> void:
	me.intent.ray_from=p+Vector3(0,.5,3.)*me.h
	me.intent.ray=(p-me.intent.ray_from).normalized()
	me.intent.aim=p

func combo(n:int) -> void:
	if n in [0,14,30]: tap("punch")

func kick(n:int) -> void:
	if n in [0,18]: tap("kick")

func bite(n:int) -> void:
	if n==0: foe.begin("nip" if foe.kind in ["repenomamus","compsognathus"] else "bite")

func whip(n:int) -> void:
	if n<0: behind()
	if n==0: foe.begin("tail")

func front(n:int) -> void:
	if n==0:
		point_at(foe.rig.point("neck"))
		tap("grab")

func tug(n:int) -> void:
	if n<0: behind()
	if n==0:
		point_at(foe.rig.point("tail_grip"))
		tap("grab")
	if n>20:
		me.intent.down["brace"]=true
		foe.hunting=true
		foe.intent.move=Vector2(1,0)
		if n>50: me.intent.aim=me.position+me.dir3(me.facing.rotated(1.1 if (n/22)%2==0 else -1.1))*me.h*3.

func swing(n:int) -> void:
	if n<0: behind()
	if n==0:
		point_at(foe.rig.point("tail_grip"))
		tap("grab")
	if n==24: me.intent.press("kick")
	if n==100: me.intent.release("kick")

func ride(n:int) -> void:
	if n<0: place(me.at(),.1*foe.h,-1.)
	if n==0:
		me.position.z+=.55*foe.h
		point_at(foe.rig.point("chest")+Vector3.UP*.1*foe.h)
		tap("grab")
	if n in [50,70]: tap("punch")

func leg(n:int) -> void:
	if n<0: place(me.at(),.25*foe.h,1.)
	if n==0:
		me.position.z+=.35*foe.h
		point_at(foe.rig.point("knee_r"))
		tap("grab")
	if n>30:
		me.intent.down["brace"]=true
		foe.hunting=true
		foe.intent.move=Vector2(1,0)

func mount(n:int) -> void:
	if n<0: place(me.at(),.2*foe.h,1.)
	if n==0: foe.start_fall(Vector2(0,-1))
	if n==45:
		me.intent.aim=foe.position
		tap("grab")
	if n>70 and n%16==0: tap("punch")

# Astride a fresh fall; it bucks (answered or not) or bends round to bite.
func _astride(what:String,n:int,answer:bool) -> void:
	if n<0:
		place(me.at(),.2*foe.h,1.)
		foe.start_fall(Vector2(0,-1))
	if n==0:
		foe.enter("down")
		foe.down_left=9.
		me.start_mount(foe)
	if n==40:
		foe.tussle._start()
		foe.tussle.what=what
		foe.tussle.dir=Vector2(1,0) if what=="buck" else Vector2.ZERO
	me.intent.move=-foe.tussle.dir if answer and foe.tussle.what=="buck" else Vector2.ZERO

func buck(n:int) -> void: _astride("buck",n,false)

func buckheld(n:int) -> void: _astride("buck",n,true)

func snap(n:int) -> void: _astride("snap",n,false)

func tread(n:int) -> void:
	if n<0: place(me.at(),.8*me.h,1.)
	me.intent.move=Vector2(1,0)

# --- the leap and the hold

# Tap E next to its flank: crouch, clasp, down together, astride.
func leapat(n:int) -> void:
	if n<0:
		place(me.at(),1.25*me.h,-1.)
		foe.facing=Vector2(0,1)
	if n==0: tap("jump")
	if n in [70,84,98]: tap("punch")

# From behind onto the neck.
func leapneck(n:int) -> void:
	if n<0: place(me.at(),foe.body.long[0]*foe.h*.6+1.*me.h,1.)
	if n==0: tap("jump")

func leapfists(n:int) -> void:
	if n<0:
		place(me.at(),1.6*me.h,-1.)
		foe.facing=Vector2(0,1)
	if n==0: me.intent.press("jump")
	if n==30: me.intent.release("jump")
	if n>30 and me.state=="dive" and me.move_name=="dive" and me.lift>.45*me.h: tap("punch")

func leapfeet(n:int) -> void:
	if n<0:
		place(me.at(),1.5*me.h,-1.)
		foe.facing=Vector2(0,1)
	if n==0: tap("jump")
	if n>4 and me.state=="dive" and me.move_name=="dive": tap("kick")

func leaproll(n:int) -> void:
	if n<0: place(me.at(),7.*me.h,1.)
	if n==0: tap("jump")
	if n>8: me.intent.move=Vector2(1,0) if n<90 else Vector2.ZERO

# Off balance, taken by the head, beaten senseless, then E.
func headslam(n:int) -> void:
	if n<0: place(me.at(),foe.body.long[1]*.5*foe.h+.45*me.h,-1.)
	if n==0:
		foe.enter("hurt")
		foe.stun=1.
		point_at(foe.head_point())
		tap("grab")
	if n>24 and foe.limp<=0. and foe.holder==me and n%8==0: tap("punch")
	if foe.limp>0. and me.state=="hold" and foe.limp<4.2: tap("jump")

# Two fists on someone already out cold.
func lastblow(n:int) -> void:
	if n<0:
		place(me.at(),1.*me.h,-1.)
		foe.start_fall(Vector2(1,0))
	if n==0:
		foe.enter("down")
		foe.down_left=9.
		me.start_mount(foe)
	if n==26: foe.start_daze()
	if n==34: tap("jump")

# Taken by "head", "tail" or the middle ("back") and swung round.
func _swing_by(kind:String,n:int) -> void:
	if n<0:
		place(me.at(),1.*me.h,-1.)
	if n==0:
		me.take(foe)
		me.hold_kind=kind
	if n==(1 if kind=="tail" else 14):
		me.intent.press("kick")
		me._start_spin()

func swinghead(n:int) -> void: _swing_by("head",n)

func swingtail(n:int) -> void: _swing_by("tail",n)

func swingback(n:int) -> void: _swing_by("back",n)

# A giant half its height in the way of its feet.
func trodden(n:int) -> void:
	if n<0:
		stage._set_weight(MASS[foe.kind]*pow(.4,2.5))
		me.mass=me.prime
		me.h=me.height_for(me.mass)
		place(me.at(),-1.5*foe.h,1.)
		foe.position.z+=.15*foe.h
	foe.hunting=true
	foe.intent.move=Vector2(1,0)
