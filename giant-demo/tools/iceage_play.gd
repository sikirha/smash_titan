extends SceneTree
# Lets the pilot play the Ice Age run and saves pictures at chosen moments.
#   godot --path . -s res://tools/iceage_play.gd -- <folder> <chapter> <mass> <seed> <t1,t2,...>
# chapter 0 starts with the sleep. Works without a GPU (xvfb-run, --rendering-driver opengl3).

const DT := 1./60.

func _initialize() -> void:
	var a:=OS.get_cmdline_user_args()
	var stage=load("res://iceage.tscn").instantiate()
	stage.save_path=""
	stage.growth.save_path=""
	stage.auto_play=true
	root.add_child(stage)
	_play.call_deferred(stage,a)

func _play(stage,a:PackedStringArray) -> void:
	await process_frame
	stage.set_physics_process(false)
	var c:={"fresh":true,"seed":int(a[3])}
	if int(a[1])>0:
		c.chapter=int(a[1])
		c.mass=float(a[2])
	stage.start(c)
	var t:=0.
	for stop in a[4].split(","):
		RenderingServer.render_loop_enabled=false
		while t<float(stop):
			stage._physics_process(DT)
			t+=DT
			if int(t/DT)%300==0: await process_frame
		RenderingServer.render_loop_enabled=true
		# Drawn frames are few here: let the snow catch up.
		if stage.world.flakes!=null: stage.world.flakes.request_particles_process(2.6)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		var name:="%s/ch%s_%06.1f.png" % [a[0],a[1],float(stop)]
		root.get_texture().get_image().save_png(name)
		print("%s  chapter %d  %.2f kg  %s  scene '%s'" % [name,stage.chapter,stage.hero.mass,stage.hero.state,stage.scene])
	quit()
