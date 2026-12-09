extends SceneTree
# 균형: 힘 비교 구간(파워 밴드)은 질량 손실만 막고, 균형은 접촉 물리로 결정된다.
# 훨씬 작은 거인의 다리 슬라이딩도 지지발을 흔들고, 맞은 몸은 한 번에 멈추지 않고 흔들리다 선다.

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

func step(frames:int) -> void:
	for i in frames: g._physics_process(DT)

func begin() -> void:
	g.start_game(Hunt.MODE)
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()

func dino_index() -> int:
	for i in g.hunt.roster.size():
		if g.hunt.roster[i].species=="dilophosaurus": return i
	return -1

# Drive the real contact resolver with the slider's boot on the dinosaur's shin.
func slide_into(player_mass:float, true_size:=false) -> Dictionary:
	await begin()
	var player=g.fighters[0]
	var di:=dino_index()
	var dino=g.fighters[di]
	player.scaled_world=true_size
	player.configure(player_mass,Vector2.RIGHT)
	for prop in g.arena.structures: prop.collision_layer=0
	dino.position=Vector3(2.,0,0)
	dino.facing=Vector2.DOWN
	dino.state="idle"
	dino.drive=Vector2.ZERO
	dino.recoil=Vector2.ZERO
	dino.impact_age=9.
	dino.lean=Vector2.ZERO
	dino.tilt_velocity=Vector2.ZERO
	g.models[di].sync(DT,dino)
	var shin:Dictionary=dino.joint_sample("left_shin")
	player.position=Vector3(shin.center.x-1.0,0,shin.center.z)
	player.facing=Vector2.RIGHT
	player.state="run"
	player.move_speed=6.2
	player.drive=player.facing*player.move_speed
	var band:int=player.attack_band_against(dino)
	player.try_special("slide")
	player.action_time=.12
	var boot:={"id":"right_foot","part":"legs","center":shin.center-Vector3(.1,0,0),"radius":.1}
	var hit:={"point":shin.center-Vector3(float(shin.radius),0,0),"speed":6.,"normal":Vector3.RIGHT}
	var swept:bool=g.duel._sweep_support(player,dino,boot,shin,hit,Vector3.RIGHT,Vector2.RIGHT)
	var peak:=0.
	var stagger:=false
	for i in 50:
		dino.balance_step(DT,{})
		peak=maxf(peak,dino.lean.length())
		if dino.state in ["stagger","down"]: stagger=true
	return {"band":band,"peak":peak,"stagger":stagger,"swept":swept,"down":dino.state=="down"}

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	# These checks drive bodies with the old auto-run steering at full speed.
	g.click_controls_allowed=false
	g.tutorial_pace_allowed=false
	root.add_child(g)
	current_scene=g
	var small:Dictionary=await slide_into(20.)
	print("SMALL band=%d peak=%.2f down=%s swept=%s" % [small.band,small.peak,small.down,small.swept])
	check(small.swept,"the boot reaches the dinosaur's shin through the contact resolver")
	check(small.down,"a 20 kg giant's slide takes out the 62 kg dinosaur's loaded leg")
	var tiny:Dictionary=await slide_into(1.,true)
	print("TINY band=%d peak=%.2f down=%s" % [tiny.band,tiny.peak,tiny.down])
	check(tiny.swept and not tiny.down and tiny.peak>.04,"a 10 cm slider only reaches the ankle: the dinosaur rocks (lean %.2f) but keeps its feet" % tiny.peak)

	# A struck body sways past upright before it settles.
	await begin()
	var player=g.fighters[0]
	player.state="idle"
	player.lean=Vector2.ZERO
	player.tilt_velocity=Vector2.ZERO
	player.tilt_velocity=Vector2.RIGHT*1.6
	var crossings:=0
	var last:=0.
	var peak_lean:=0.
	var overshoot:=0.
	for i in 240:
		player.balance_step(DT,{})
		var x:float=player.lean.x
		peak_lean=maxf(peak_lean,x)
		overshoot=maxf(overshoot,-x)
		if last!=0. and signf(x)!=signf(last) and absf(x)>.004: crossings+=1
		if absf(x)>.004: last=x
	check(crossings>=1 and overshoot>.25*peak_lean,"after a shove the body sways past upright (%.2f back after %.2f) before settling" % [overshoot,peak_lean])
	await prologue_bumps()
	await prologue_stomp()
	print("BALANCE29 %d checks / %d failures" % [checks,failures])
	quit(failures)

func story_begin() -> void:
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.prologue.phase="forage"
	for prop in g.arena.structures: prop.collision_layer=0

func index_of_mass(kg:float) -> int:
	for i in g.fighters.size():
		if absf(g.fighters[i].mass-kg)<.5: return i
	return -1

func park_others(keep:Array) -> void:
	for i in g.fighters.size():
		if not i in keep: g.fighters[i].position=Vector3(80.-i*14.,0,-55.)

# Story: a giant a sixth of the young dilophosaur's mass runs into its legs.
# One bump sends it reeling without tripping it outright; one or two more bumps while it
# is still reeling take it off its feet.
func prologue_bumps() -> void:
	await story_begin()
	var player=g.fighters[0]
	var ti:=index_of_mass(870.)
	var dino=g.fighters[ti]
	park_others([0,ti])
	player.mass=150.
	player.refresh_size()
	var first_peak:=0.
	var first_down:=false
	var ever_down:=false
	for bump in 3:
		if bump==0:
			dino.position=Vector3(-30,0,30)
			dino.facing=Vector2.DOWN
			dino.state="idle"
		player.position=dino.position-Vector3(1.2+.8*dino.size_factor,0,0)
		player.position.z=dino.position.z
		player.facing=Vector2.RIGHT
		player.state="run"
		player.lean=Vector2.ZERO
		player.tilt_velocity=Vector2.ZERO
		player.move_speed=player.TOP_SPEED*player.speed_scale
		player.drive=player.facing*player.move_speed
		for i in (24 if bump==0 else 50):
			g._physics_process(DT)
			if bump==0:
				first_peak=maxf(first_peak,dino.lean.length())
				first_down=first_down or dino.state=="down"
			ever_down=ever_down or dino.state=="down"
	print("BUMPS first peak=%.2f first_down=%s ever_down=%s" % [first_peak,first_down,ever_down])
	check(first_peak>.45 and not first_down,"one bump from a giant a sixth its mass sends the dinosaur reeling (lean %.2f) without felling it" % first_peak)
	check(ever_down,"one or two more bumps while it still reels knock the dinosaur down")

# Story: being stepped on costs mass but is survivable, and the stomper's foot
# rolls off the lump so it stumbles too.
func prologue_stomp() -> void:
	await story_begin()
	var small=g.fighters[0]
	var bi:=index_of_mass(128.)
	var big=g.fighters[bi]
	park_others([0,bi])
	small.mass=4.
	small.refresh_size()
	big.position=Vector3(-30,0,30)
	small.position=big.position+Vector3(.3,0,0)
	big.state="run"
	big.lean=Vector2.ZERO
	big.tilt_velocity=Vector2.ZERO
	g.duel._crush(big,small,Vector2.RIGHT,small.position)
	var peak:=0.
	for i in 40:
		big.balance_step(DT,{})
		peak=maxf(peak,big.lean.length())
	print("STOMP small=%.2f state=%s stomper peak=%.2f" % [small.mass,small.state,peak])
	check(not small.eliminated() and small.mass>2.4 and small.mass<3.2,"being stepped on costs about 30%% of the giant's mass (%.2f of 4 kg left), not everything" % small.mass)
	check(peak>.3 and big.state!="down","the stomper's foot rolls off the lump and it stumbles (lean %.2f) but keeps its feet" % peak)
