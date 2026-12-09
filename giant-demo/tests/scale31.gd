extends SceneTree
# 크기 비율: 프롤로그의 거인과 모든 동물은 그려진 키가 질량을 따른다(1 kg 10 cm ~ 5 t 3 m).
# 몸 모양이 달라도 더 무거운 쪽이 항상 더 크고, 화면에 표시되는 키도 그려진 키와 같다.
# 배경 나무는 출발 지점 근처에서도 실제 크기다.

const Fighter := preload("res://scripts/fighter.gd")
const PrologueScript := preload("res://scripts/prologue.gd")
const World := preload("res://scripts/prologue_world.gd")
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func drawn_height(model:Node, ground:float) -> float:
	var hi:=-INF
	for m in model.find_children("*","MeshInstance3D",true,false):
		if not m.is_visible_in_tree() or m.mesh==null: continue
		var b:AABB=m.global_transform*m.get_aabb()
		if b.size.length()>200: continue
		hi=maxf(hi,b.end.y)
	return hi-ground

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	var worst:=0.
	var rows:=[]
	for i in g.fighters.size():
		var f=g.fighters[i]
		f.state="idle"
		f.move_speed=0.
		f.lean=Vector2.ZERO
		f.tilt_velocity=Vector2.ZERO
		for k in 30: g.models[i].sync(.016,f)
		var drawn:=drawn_height(g.models[i],f.global_position.y)
		var law:float=Fighter.story_height(f.mass)
		worst=maxf(worst,absf(drawn/law-1.))
		rows.append([f.mass,drawn])
		print("  %-14s %7.1f kg  drawn %.2f m  law %.2f m  label %s" % [g.hunt.roster[i].species,f.mass,drawn*.166,law*.166,PrologueScript.height_text(f)])
	check(worst<.08,"every body's drawn height follows its mass within 8%% (worst %.0f%%)" % (worst*100.))
	rows.sort_custom(func(a,b): return a[0]<b[0])
	var ordered:=true
	for k in range(1,rows.size()):
		if rows[k][0]>rows[k-1][0]*1.05 and rows[k][1]<=rows[k-1][1]: ordered=false
	check(ordered,"a heavier body always stands taller, whatever its build")
	var player=g.fighters[0]
	var rat=g.fighters[1]
	check(rat.mass>player.mass and drawn_height(g.models[1],0.)>drawn_height(g.models[0],0.)*1.3,"the 3.5 kg rat stands clearly taller than the 1 kg giant")
	check(PrologueScript.height_text(player)=="10 cm" and PrologueScript.height_text(g.fighters.back())=="3.0 m","the shown heights read 10 cm for the giant and 3.0 m for the leader")
	player.mass=40.
	player.refresh_size()
	g.models[0].sync(.016,player)
	var raptor=g.fighters[5]
	check(drawn_height(g.models[0],0.)<drawn_height(g.models[5],0.)*.8,"a 40 kg giant stands well below the 128 kg raptor")
	check(World.TREE_FERN_SCALE*2.6*World.METRES_PER_UNIT>3. and World.CONIFER_SCALE*3.87*World.METRES_PER_UNIT>8.,"tree ferns and conifers are full size (%.1f m, %.1f m)" % [World.TREE_FERN_SCALE*2.6*World.METRES_PER_UNIT,World.CONIFER_SCALE*3.87*World.METRES_PER_UNIT])
	print("SCALE31 %d checks / %d failures" % [checks,failures])
	quit(failures)
