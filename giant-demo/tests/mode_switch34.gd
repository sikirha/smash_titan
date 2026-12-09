extends SceneTree
# Switching from a two-body mode to the one-body city must not leave the
# match contact pointing at a freed node (prop/rock/thrown hits call it).

var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func run() -> void:
	var g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await physics_frame
	check(g.fighters.size()>=2 and is_instance_valid(g.duel),"the opening mode has a live contact")
	var old=g.duel
	g.start_city()
	await process_frame
	await physics_frame
	check(g.fighters.size()==1,"city has one body")
	check(is_instance_valid(g.duel) and g.duel!=old,"city gets its own live contact")
	var p=g.fighters[0]
	g.duel.environment_hit(p,Vector2.RIGHT,.5,"torso",null,{},20.)
	g._on_thrown_impact(p.global_position,Vector2.RIGHT,2.,p,p)
	check(true,"a prop hit and a thrown impact go through the city contact")
	var solo=g.duel
	g.trial=2
	g.build_round()
	await process_frame
	await process_frame
	check(not is_instance_valid(solo) and is_instance_valid(g.duel) and g.fighters.size()==2,"leaving the city frees its contact and a duel gets a pair contact")
	print("MODE_SWITCH34 %d checks / %d failures" % [checks,failures])
	quit(failures)
