extends SceneTree
# Bot against bot, for tuning (not in the regression list):
#   godot --headless --path giant-demo -s res://tests/dojo_sim.gd -- equal 6 90 [seed]
var dojo
func _initialize() -> void:
	var args:=OS.get_cmdline_user_args()
	var mode:String=args[0] if args.size()>0 else "equal"
	var rounds:=int(args[1]) if args.size()>1 else 4
	var limit:=float(args[2]) if args.size()>2 else 90.
	var seed_:=int(args[3]) if args.size()>3 else 0
	dojo=load("res://dojo.tscn").instantiate()
	dojo.auto_play=true
	root.add_child(dojo)
	await process_frame
	if dojo.game==null or dojo.hero==null:
		print("dojo did not start")
		quit(1)
		return
	dojo.set_physics_process(false)
	var wall:=Time.get_ticks_msec()
	for n in rounds:
		dojo.start({"mode":mode,"level":.5,"hero_level":.5,"upper":.5,"skills":["inhale","laser"],"seed":(n+seed_)*7+3})
		for b in dojo.bots: b.rng.seed=(n+seed_)*31+b.kind.length()
		var states:={}
		while dojo.stats.time<limit and dojo.result=="" and Time.get_ticks_msec()-wall<48000:
			dojo._physics_process(1./60.)
			dojo.slow=0.
			for f in dojo.game.fighters:
				var k:String=f.title+":"+f.state
				states[k]=states.get(k,0)+1
		print("ROUND %d %s t=%.1f hp=%.0f/%s h=%.1f tally=%s" % [n,dojo.result,dojo.stats.time,dojo.hero.hp,str(dojo.rivals.map(func(r): return roundi(r.hp))),dojo.hero.h,str(dojo.game.tally)])
		var line:=""
		for k in states: line+="%s %.1f  " % [k,states[k]/60.]
		print("  ",line)
	quit()
