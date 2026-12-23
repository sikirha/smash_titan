extends SceneTree
# Contact sheets of a bot match, one frame per new state (not in the regression list).
#   godot --path giant-demo --resolution 1280x720 -s res://tests/dojo_shots.gd -- <mode> <out.png> <hero|rival|big> <states,comma> [delay]
var dojo
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var wanted:=args[3].split(",")
	var delay:=float(args[4]) if args.size()>4 else .3
	var cols:=3
	dojo=load("res://dojo.tscn").instantiate()
	dojo.auto_play=true
	root.add_child(dojo)
	await process_frame
	dojo.set_physics_process(false)
	var pics:=[]
	var t0:=Time.get_ticks_msec()
	var n:=0
	var got:={}
	while pics.size()<wanted.size() and Time.get_ticks_msec()-t0<45000:
		dojo.start({"mode":args[0],"level":.5,"hero_level":.6,"upper":.5,"skills":["inhale","laser"],"seed":n*7+3})
		for b in dojo.bots: b.rng.seed=n*31+b.kind.length()
		n+=1
		while dojo.stats.time<45. and dojo.result=="" and pics.size()<wanted.size() and Time.get_ticks_msec()-t0<45000:
			dojo._physics_process(1./60.)
			dojo.slow=0.
			var f=dojo.hero if args[2]=="hero" else dojo.rivals[0]
			for w in wanted:
				if got.has(w): continue
				var key:=w.split(":")
				var name:String=f.climb_zone() if f.state=="climb" and key[0] in ["ankle","leg","back","head"] else (f.move_name if key[0]==f.move_name else ("spin" if f.state=="hold" and f.spin>.3 else f.state))
				var at:=float(key[1]) if key.size()>1 else delay
				if name==key[0] and f.t>=at:
					got[w]=true
					await process_frame
					await RenderingServer.frame_post_draw
					var img:=root.get_texture().get_image()
					img.resize(800,450,Image.INTERPOLATE_BILINEAR)
					pics.append(img)
					print(w," t=%.2f" % f.t)
					break
	var rows:=ceili(pics.size()/float(cols))
	var sheet:=Image.create_empty(800*mini(cols,pics.size()),450*maxi(rows,1),false,Image.FORMAT_RGB8)
	for i in pics.size():
		pics[i].convert(Image.FORMAT_RGB8)
		sheet.blit_rect(pics[i],Rect2i(0,0,800,450),Vector2i((i%cols)*800,(i/cols)*450))
	sheet.save_png(args[1])
	quit()
