extends SceneTree
# 추락 프롤로그: 추락으로 부서짐, 작은 무리의 특색 있는 행동, 작으면 무시당함,
# 성장 단계 진행, 우두머리 복수로 종료, 일반 공룡 시대와의 분리.

const Hunt := preload("res://scripts/dino_hunt.gd")
const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func begin() -> void:
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()

func step(frames:int) -> void:
	for i in frames: g._physics_process(DT)

func index_of(species:String) -> int:
	for i in g.hunt.roster.size():
		if g.hunt.roster[i].species==species: return i
	return -1

func place(f, offset:Vector3, toward) -> void:
	f.position=toward.position+offset
	f.facing=Vector2(-offset.x,-offset.z).normalized()
	f.state="idle"
	f.stun_left=0.
	f.impact_age=9.

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g
	await begin()
	var player=g.fighters[0]
	check(g.hunt.story and g.fighters.size()==Hunt.PROLOGUE.size(),"prologue fields its own cast")
	var compy:int=index_of("compsognathus")
	check(compy>0 and g.models[compy].species=="compsognathus","compsognathus uses its own build")
	var before:float=player.mass
	step(1)
	var shards:=0
	for piece in g.field.rubble:
		if piece.material=="mineral" and Vector2(piece.landing.x,piece.landing.z).distance_to(Vector2(g.prologue.crater.x,g.prologue.crater.z))<6.: shards+=1
	check(before>=15. and is_equal_approx(player.mass,g.Prologue.CRASH_MASS) and shards>=5,"the crash breaks the giant from %.0f to %.0f kg and scatters %d shards" % [before,player.mass,shards])
	check(g.prologue.phase=="ambush" and player.state in ["down","rise"],"the giant lands knocked down and the pack ambushes")
	check(g.field.rubble.filter(func(p): return p.supply).is_empty(),"no regular supply pile in the prologue")

	# Pack animals: mob a 4 kg giant, ignore a 2 kg one.
	var pack=g.fighters[compy]
	player.state="idle"
	place(pack,Vector3(1.4,0,0),player)
	g.hunt.last_attack[compy]=999.
	var ai:Dictionary=g.hunt.intent(compy,g)
	check(ai.get("speed_limit",0.)>=4.5 and Vector2(ai.aim).dot(pack.planar_position().direction_to(player.planar_position()))>.9,"compsognathus charges a 4 kg giant at a sprint")
	player.mass=2.
	ai=g.hunt.intent(compy,g)
	check(g.hunt.ignores(compy,pack,player) and not ai.has("punch") and ai.get("speed_limit",9.)<2.,"a 2 kg giant is beneath the pack's notice")
	player.mass=4.
	pack.impact_age=0.
	player.mass=2.
	check(not g.hunt.ignores(compy,pack,player),"hitting an animal provokes it even when small")
	pack.impact_age=9.
	player.mass=4.
	g.hunt.retreat_until[compy]=g.elapsed+1.
	ai=g.hunt.intent(compy,g)
	check(Vector2(ai.aim).dot(pack.planar_position().direction_to(player.planar_position()))<0.,"after biting, compsognathus darts away before circling back")
	g.hunt.retreat_until[compy]=0.
	pack.mass=pack.start_mass*.4
	ai=g.hunt.intent(compy,g)
	check(Vector2(ai.aim).dot(pack.planar_position().direction_to(player.planar_position()))<-.9,"a badly hurt pack animal flees")
	pack.mass=pack.start_mass

	var raptor_i:int=index_of("raptor")
	var raptor=g.fighters[raptor_i]
	place(raptor,Vector3(2.,0,0),player)
	player.mass=4.
	check(g.hunt.ignores(raptor_i,raptor,player),"the raptor ignores a 4 kg giant")
	player.mass=6.5
	player.refresh_size()
	var reach:float=1.95*raptor.size_factor+.5*player.size_factor
	place(raptor,Vector3(reach*2.,0,0),player)
	ai=g.hunt.intent(raptor_i,g)
	check(not g.hunt.ignores(raptor_i,raptor,player) and ai.get("speed_limit",0.)>4.5,"once the giant regrows, the raptor pounces with a sprint")

	var boss_i:int=g.fighters.size()-1
	var boss=g.fighters[boss_i]
	check(boss.get_meta("story_boss",false) and not boss.get_meta("rex",false),"the leader is the dilophosaurus, not the rex")
	player.mass=13.
	player.position=Vector3(-12.,0,6.)
	boss.position=Vector3(-3.,0,-1.6)
	boss.impact_age=9.
	ai=g.hunt.intent(boss_i,g)
	check(not ai.has("punch") and ai.get("speed_limit",9.)<1.,"the leader stays on its ground while the giant is far and small")
	player.mass=15.
	ai=g.hunt.intent(boss_i,g)
	check(ai.get("speed_limit",0.)>=2.5,"a 15 kg giant draws the leader out")

	# Story beats.
	g.prologue.clock=3.
	player.mass=2.
	for i in g.prologue.pack(g): g.fighters[i].impact_age=9.
	g.prologue.step(g,DT)
	check(g.prologue.phase=="grow","once nothing will bother the tiny giant, the regrow beat starts")
	player.mass=6.2
	g.prologue.step(g,DT)
	check(g.prologue.phase=="hunt" and g.prologue.goal.contains("사냥 남은"),"regrowing to 6 kg starts the hunt")
	player.mass=14.5
	g.prologue.step(g,DT)
	check(g.prologue.phase=="boss","reaching 14 kg calls out the leader")

	pack.lose_mass(999.)
	g._on_defeat(pack)
	check(not g.ended and g.hunt.return_at[compy]<0.,"a hunted pack animal does not respawn in the prologue")
	boss.set_meta("test_survivor",false)
	boss.lose_mass(9999.)
	g._on_defeat(boss)
	check(g.ended and g.hud.modal_title.text=="복수 완료" and g.hud.select.selected==Hunt.MODE,"defeating the leader ends the prologue and offers the dinosaur age")

	# Hands-off run: the pack actually mobs the fallen giant.
	await begin()
	player=g.fighters[0]
	var lowest:=INF
	var bites:=0
	for i in 600:
		step(1)
		lowest=minf(lowest,player.mass)
		for j in g.prologue.pack(g):
			if g.fighters[j].state in ["punch","stomp"] and g.fighters[j].state!=g.fighters[j].previous_state: bites+=1
	print("AMBUSH lowest=%.2f bites=%d phase=%s alive=%s" % [lowest,bites,g.prologue.phase,not player.eliminated()])
	check(bites>0 and lowest<g.Prologue.CRASH_MASS and not player.eliminated(),"left alone, the pack bites the fallen giant down without killing it")

	g.start_game(Hunt.MODE)
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	check(not g.hunt.story and g.fighters.size()==Hunt.STARTS.size() and g.fighters.back().get_meta("rex",false),"the regular dinosaur age is unchanged")
	print("PROLOGUE28 %d checks / %d failures" % [checks,failures])
	quit(failures)
