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
	print("BALANCE29 %d checks / %d failures" % [checks,failures])
	quit(failures)
