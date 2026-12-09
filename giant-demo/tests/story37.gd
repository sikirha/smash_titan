extends SceneTree
# 스토리 흐름: 도시에서 키 1 km를 넘기면 핵 공격으로 끝나고 쥬라기 튜토리얼로 이어진다.
# 튜토리얼은 추락 → 쓰러져 있음 → 일어나 머리 흔들기 → 레페노마무스 돌진 → 날아가며 작아짐
# → 떨어진 충격으로 열매가 터져 자원이 나옴 → 다가가면 흡수되고 안내 문구.

const DT := 1./60.
var g
var checks := 0
var failures := 0

func _initialize(): run.call_deferred()

func check(ok:bool, label:String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)

func tick() -> void:
	g._physics_process(DT)
	await physics_frame

func run() -> void:
	g=load("res://arena.tscn").instantiate()
	root.add_child(g)
	current_scene=g

	# --- Jurassic tutorial --------------------------------------------------------
	g.start_prologue()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.keys[&"brake"]=true
	var p=g.fighters[0]
	var rat_i:=-1
	for i in range(1,g.fighters.size()):
		if g.fighters[i].get_meta("story_rat",false): rat_i=i
	var rat=g.fighters[rat_i]
	var start_mass:float=p.mass
	var seen:={}
	var lying_down:=true
	var dizzy_peak:=0.
	var dizzy_standing:=true
	var rat_far:=INF
	var flight_peak:=0.
	var landed_at:=Vector3.ZERO
	for i in 60*25:
		await tick()
		var ph:String=g.prologue.phase
		if not seen.has(ph): seen[ph]=g.prologue.clock
		if ph=="lying" and g.prologue.phase_clock<2.2 and p.state not in ["down","rise"]: lying_down=false
		if ph=="dizzy":
			dizzy_peak=maxf(dizzy_peak,p.dizzy_amount)
			if p.dizzy_amount>.5 and p.state in ["down","rise","run"]: dizzy_standing=false
		if ph=="charge" and g.prologue.phase_clock<.05: rat_far=rat.planar_position().distance_to(p.planar_position())
		if ph=="flung": flight_peak=maxf(flight_peak,p.launch_lift)
		if ph=="forage":
			landed_at=p.global_position
			break
	print("TUTORIAL phases=%s mass=%.2f" % [seen,p.mass])
	check(seen.has("lying") and seen.has("dizzy") and seen.has("charge") and seen.has("flung") and seen.has("forage"),"crash, lie, get up dazed, rat charge, fly, land")
	check(lying_down,"the giant lies knocked out for a while after the crash")
	check(dizzy_peak>.9 and dizzy_standing,"it gets up and shakes its dazed head standing still")
	check(rat_far>4.,"the rat bursts in from a distance (%.1f)" % rat_far)
	check(flight_peak>.5,"the ram throws the giant through the air (peak %.2f)" % flight_peak)
	check(is_equal_approx(p.mass,g.prologue.KNOCK_MASS) and p.mass<start_mass*.5,"the ram leaves it much smaller (%.2f kg)" % p.mass)
	check(Vector2(landed_at.x-g.prologue.flight_to.x,landed_at.z-g.prologue.flight_to.z).length()<.5,"it lands in the fruit patch")
	var spilled:=0
	for r in g.field.rubble: spilled+=1
	check(spilled>=3,"the landing bursts berries into resources (%d pieces)" % spilled)
	check(g.hunt.ignores(rat_i,rat,p),"after the ram the rat no longer sees the tiny giant")
	# Walk over the spilled pieces: they are absorbed and the tutorial explains it.
	var before:float=p.mass
	for t in 60*4: await tick()
	for r in g.field.rubble:
		r.age=9.
		r.node.position=r.landing
	var piece=g.field.rubble[0]
	p.position=Vector3(piece.landing.x,p.position.y,piece.landing.z)
	p.state="idle"
	p.stun_left=0.
	for t in 30: await tick()
	check(p.mass>before,"walking onto a resource absorbs it (%.3f -> %.3f kg)" % [before,p.mass])
	check(g.prologue.lesson_id()=="move" and g.guide.box.visible and g.guide.goal_panel.visible,"the tutorial opens with its first lesson on screen")

	# --- Nuclear ending in the city ------------------------------------------------
	g.start_city()
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	g.clear_input()
	g.city.next_wave=1e9
	g.keys[&"brake"]=true
	p=g.fighters[0]
	await tick()
	check(not g.city.nuking(),"no strike while the giant is small")
	p.mass=1300.
	p.refresh_size()
	await tick()
	check(g.city.nuking() and g.city.height_meters()>=g.city.NUKE_HEIGHT,"passing %d m calls a nuclear strike (%d m)" % [g.city.NUKE_HEIGHT,g.city.height_meters()])
	var broken0:int=g.arena.broken_count
	var detonated:=false
	var swept:=false
	var t0:=Time.get_ticks_msec()
	var worst:=0
	while g.city.nuking() and g.trial==g.CITY:
		var a:=Time.get_ticks_msec()
		await tick()
		var took:=Time.get_ticks_msec()-a
		# The hand-over to the tutorial loads a new world under the black card.
		if g.trial==g.CITY: worst=maxi(worst,took)
		if not detonated and g.city.nuke_clock>=g.city.NUKE_WARN+g.city.NUKE_FLIGHT:
			detonated=true
			check(g.city.flash.color.a>.9,"the blast whites out the screen")
			check(p.state=="down","the giant is knocked flat")
		if detonated and not swept and g.city.nuke_clock>=g.city.NUKE_WARN+g.city.NUKE_FLIGHT+g.city.NUKE_FRONT_TIME+.1:
			swept=true
			check(g.arena.broken_count>broken0+2000,"the blast front levels the city around the giant (%d)" % (g.arena.broken_count-broken0))
		if Time.get_ticks_msec()-t0>120000: break
	await physics_frame
	await physics_frame
	print("NUKE worst city tick %d ms" % worst)
	check(swept,"the blast front runs its course")
	check(detonated,"the warhead reaches the giant")
	check(g.trial==g.Hunt.MODE and g.hunt.story and g.prologue.phase in ["crash","lying"],"the ending hands over to the Jurassic tutorial")
	check(is_zero_approx(g.camera_bias),"the tutorial starts at its own camera distance")
	print("STORY37 %d checks / %d failures" % [checks,failures])
	quit(failures)
