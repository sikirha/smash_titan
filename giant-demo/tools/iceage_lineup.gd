extends SceneTree
# Every Ice Age body next to a giant of the size it is meant for, to check shapes.
#   xvfb-run -a godot --path . --rendering-driver opengl3 --resolution 900x600 -s res://tools/iceage_lineup.gd -- <folder> [kind,kind…] [state]
const DT := 1./60.
const MASS := {"wolf":165.,"smilodon":400.,"bear":700.,"rhino":1150.,"elasmotherium":2600.,"mammoth":4300.,"hunter":1150.,"archer":1150.,"shaman":1150.}

func _initialize() -> void:
	_go.call_deferred()

func _go() -> void:
	var a:=OS.get_cmdline_user_args()
	var stage=load("res://iceage.tscn").instantiate()
	stage.save_path=""
	stage.growth.save_path=""
	root.add_child(stage)
	await process_frame
	stage.set_physics_process(false)
	stage.hud.hide()
	var kinds:Array=Array(a[1].split(",")) if a.size()>1 else MASS.keys()
	for kind in kinds:
		stage.start({"fresh":true,"chapter":1,"mass":MASS[kind]})
		var foe=stage.beasts.filter(func(b): return b.kind==kind)[0]
		for b in stage.beasts.duplicate():
			if b!=foe: stage._remove(b)
		var me=stage.hero
		me.position=Vector3(0,0,14)
		foe.position=me.position+Vector3((foe.body.long[1]+.3)*foe.h+.35*me.h,0,0)
		me.facing=Vector2(1,0)
		me.look=me.facing
		foe.facing=Vector2(-.94,.34)
		me.intent.aim=foe.position
		foe.intent.aim=me.position
		if a.size()>2: foe.begin(a[2])
		stage.world.storm=.05
		stage.world.storm_goal=.05
		for i in (24 if a.size()>3 else 6):
			stage.game.step(DT)
			stage.world.step(DT)
		var size:float=maxf(foe.h,me.h)
		var mid:Vector3=(me.position+foe.position)*.5+Vector3.UP*.48*size
		stage.camera.fov=36.
		stage.camera.look_at_from_position(mid+Vector3(.3*size,.75*size,3.6*size),mid)
		stage.world.watch(me)
		for i in 3: await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/line_%s.png" % [a[0],kind])
	quit()
