extends SceneTree
# 추락 프롤로그: 넓은 숲, 레페노마무스에게 맞아 작아지면 무시당함, 자기 파편 재흡수 금지,
# 열매로 성장 후 복수, 점점 큰 공룡 도전, 우두머리로 종료, 일반 공룡 시대와의 분리.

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
	# A fresh setup: no escape grace left over from earlier scenes.
	toward.grace=0.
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
	check(g.arena.get_script()==g.PrologueWorld and g.arena.half_extent.x>=85. and g.arena.half_extent.y>=60.,"the prologue forest is far larger than the valley (%.0f x %.0f)" % [g.arena.half_extent.x*2.,g.arena.half_extent.y*2.])
	check(g.hud.valley_map.half==g.arena.half_extent,"the minimap scales to the prologue forest")
	var rat_i:int=index_of("repenomamus")
	var rat=g.fighters[rat_i]
	check(rat_i>0 and g.models[rat_i].species=="repenomamus" and rat.get_meta("story_rat",false),"the rat is a Repenomamus with its own mammal build")
	var compy:int=index_of("compsognathus")
	check(compy>0 and g.models[compy].species=="compsognathus","compsognathus uses its own build")
	var before:float=player.mass
	step(1)
	check(is_equal_approx(player.mass,before) and g.prologue.phase=="ambush" and player.state in ["down","rise"],"the giant lands knocked down without losing mass to the fall")
	check(g.hunt.forced_until[rat_i]>g.elapsed,"the rat is set on the fallen giant")
	check(g.field.rubble.filter(func(p): return p.supply).is_empty(),"no regular supply pile in the prologue")

	# Fruit is worth much less here than in the regular valley.
	var fruit=null
	var crash:=Vector2(player.position.x,player.position.z)
	for prop in g.arena.structures:
		if prop.display_name=="소철 열매" and (fruit==null or Vector2(prop.position.x,prop.position.z).distance_to(crash)<Vector2(fruit.position.x,fruit.position.z).distance_to(crash)):
			fruit=prop
	check(fruit!=null and fruit.reward<.3 and fruit.height<player.size_factor*2.8,"the berries by the crash are smaller than the giant and give little mass (%.2f kg)" % (fruit.reward if fruit else -1.))
	var big=null
	for prop in g.arena.structures:
		if prop.reward>50.:
			big=prop
			break
	check(fruit.band_against(player)!=2 and big!=null and big.band_against(player)==2 and big.too_heavy_for(player),"a 10 cm giant can crack a berry but not a log many times its weight")
	check(g.growth.has_skill("quake"),"the ground slam is equipped from the start")
	check(g.fighters[1].size_factor>=player.size_factor*1.4,"the rat stands well over the fresh giant (%.2f vs %.2f)" % [g.fighters[1].size_factor,player.size_factor])
	var hp0:float=fruit.hp
	fruit.touch(.01,fruit.global_position,Vector2.RIGHT,player,"punch")
	check(fruit.hp<hp0 and fruit.hp>0. and fruit.wear_bar!=null and fruit.wear_bar.visible,"even a weak punch wears a berry down and shows what is left")
	fruit.repeat_lock=0.
	for k in 8:
		fruit.repeat_lock=0.
		fruit.touch(.01,fruit.global_position,Vector2.RIGHT,player,"punch")
	check(fruit.broken,"enough hits break it")
	fruit.reset()
	var giant_fruit=null
	for prop in g.arena.structures:
		if prop.display_name=="소철 열매" and (giant_fruit==null or prop.reward>giant_fruit.reward): giant_fruit=prop
	var gf_hp:float=giant_fruit.hp
	giant_fruit.touch(.01,giant_fruit.global_position,Vector2.RIGHT,player,"punch")
	check(giant_fruit.hp<gf_hp,"even the largest fruit (%.1f kg) takes wear from a 10 cm giant" % giant_fruit.reward)
	giant_fruit.reset()
	var hp_big:float=big.hp
	big.touch(999.,big.global_position,Vector2.RIGHT,player,"punch")
	check(is_equal_approx(big.hp,hp_big),"a log many times heavier takes no wear")
	var leader=g.fighters.back()
	check(player.size_factor<=.22 and leader.size_factor/player.size_factor>=25.,"a 10 cm giant and a 3 m leader: %.2f vs %.2f size" % [player.size_factor,leader.size_factor])
	var ladder_ok:=true
	# Bodies of different build compare by drawn height, not size_factor.
	var tall:=func(f): return f.size_factor*f.height_per_size
	for i in range(2,g.fighters.size()-1):
		if tall.call(g.fighters[i+1])<tall.call(g.fighters[i])*.98: ladder_ok=false
	check(ladder_ok and tall.call(g.fighters[1])<tall.call(g.fighters[2])*.6,"each rival is bigger than the last")
	check(player.speed_scale<.8 and leader.speed_scale>.99,"small bodies move slower than big ones")
	check(g.growth_view(player.size_factor)<4.,"the camera frames the tiny giant up close")
	check(player.TOP_SPEED*player.speed_scale>player.slide_min_speed() and player.TOP_SPEED*player.speed_scale>player.charge_speed(),"a 10 cm giant at full run can slide and shoulder-charge")

	# Hands-off run: the rat beats the giant small, then loses interest.
	var lowest:=INF
	var bites:=0
	g.keys[&"brake"]=true
	for i in 60*40:
		step(1)
		lowest=minf(lowest,player.mass)
		if rat.state in ["punch","stomp"] and rat.state!=rat.previous_state: bites+=1
		if g.prologue.phase=="forage": break
	g.keys.erase(&"brake")
	print("AMBUSH lowest=%.2f bites=%d phase=%s t=%.1f" % [lowest,bites,g.prologue.phase,g.prologue.clock])
	check(bites>0 and g.prologue.phase=="forage" and player.mass<rat.mass*.12 and not player.eliminated(),"the rat beats the giant below its notice without killing it")
	var dropped:=0.
	for d in g.drops:
		if d.owner==player: dropped+=d.amount
	var held:float=player.mass
	for d in g.drops:
		if d.owner==player:
			d.age=5.
			d.node.position=player.position+Vector3(0,.12,0)
			d.velocity=Vector3.ZERO
	step(2)
	check(dropped>0. and is_equal_approx(player.mass,held),"the giant cannot re-eat what was knocked off it")
	step(130)
	# Later bites may knock off fresh pieces; none may outlive its fade.
	var own_left:=0
	for d in g.drops:
		if d.owner==player and d.age>2.05: own_left+=1
	check(own_left==0,"knocked-off pieces fade away instead of lying there uncollectable")
	var food:=MeshInstance3D.new()
	g.add_child(food)
	food.position=player.position+Vector3(player.radius()+.2,.12,0)
	var before_food:float=player.mass
	g.drops.append({"node":food,"amount":.05,"age":1.,"velocity":Vector3.ZERO,"spin":0.,"owner":rat})
	player.state="idle"
	step(1)
	check(player.mass>before_food,"a piece lying just beside the tiny giant is absorbed")
	# Pieces knocked off the rat can still be eaten; check notice at a mass
	# clearly under its threshold.
	player.mass=minf(before_food,rat.mass*.1)
	place(rat,Vector3(1.3,0,0),player)
	player.state="idle"
	g.hunt.alerted_until[rat_i]=0.
	var ai:Dictionary=g.hunt.intent(rat_i,g)
	check(not ai.has("punch") and ai.get("speed_limit",9.)<2.,"the shrunken giant is beneath the rat's notice")

	# Regrow on fruit, then revenge.
	player.mass=rat.mass*.92
	g.prologue.step(g,DT)
	check(g.prologue.phase=="revenge" and g.hunt.forced_until[rat_i]>g.elapsed,"regrowing near the rat's size starts the revenge")
	rat.lose_mass(999.)
	g._on_defeat(rat)
	g.prologue.step(g,DT)
	check(g.prologue.phase=="ladder" and g.prologue.target>0 and g.hunt.roster[g.prologue.target].species=="compsognathus","after revenge the ladder starts with the compsognathus")

	# Pack animals: mob a giant near their size, ignore a much smaller one.
	var pack=g.fighters[compy]
	player.mass=24.
	player.refresh_size()
	var home:Vector2=g.hunt.roster[compy].home
	player.position=Vector3(home.x,0,home.y)
	place(pack,Vector3(3.,0,0),player)
	g.hunt.last_attack[compy]=999.
	ai=g.hunt.intent(compy,g)
	check(ai.get("speed_limit",0.)>=4.5 and Vector2(ai.aim).dot(pack.planar_position().direction_to(player.planar_position()))>.9,"compsognathus charges a giant its own size at a sprint")
	player.mass=5.
	g.hunt.alerted_until[compy]=0.
	ai=g.hunt.intent(compy,g)
	check(g.hunt.ignores(compy,pack,player) and not ai.has("punch") and ai.get("speed_limit",9.)<2.,"a 5 kg giant is beneath the pack's notice")
	pack.impact_age=0.
	check(not g.hunt.ignores(compy,pack,player),"hitting an animal provokes it even when small")
	ai=g.hunt.intent(compy,g)
	var snap_until:float=g.hunt.alerted_until[compy]
	check(snap_until>g.elapsed and snap_until<g.elapsed+1.5,"a blow from prey below notice only draws a brief snap")
	pack.impact_age=9.
	g.hunt.alerted_until[compy]=0.
	pack.impact_age=9.
	player.mass=24.
	g.hunt.retreat_until[compy]=g.elapsed+1.
	ai=g.hunt.intent(compy,g)
	check(Vector2(ai.aim).dot(pack.planar_position().direction_to(player.planar_position()))<0.,"after biting, compsognathus darts away before circling back")
	g.hunt.retreat_until[compy]=0.

	var raptor_i:int=index_of("raptor")
	var raptor=g.fighters[raptor_i]
	home=g.hunt.roster[raptor_i].home
	player.position=Vector3(home.x,0,home.y)
	place(raptor,Vector3(2.,0,0),player)
	player.mass=60.
	check(g.hunt.ignores(raptor_i,raptor,player),"the raptor ignores a 60 kg giant")
	player.mass=150.
	player.refresh_size()
	var reach:float=1.95*raptor.size_factor+.5*player.size_factor
	place(raptor,Vector3(reach*2.,0,0),player)
	ai=g.hunt.intent(raptor_i,g)
	check(not g.hunt.ignores(raptor_i,raptor,player) and ai.get("speed_limit",0.)>4.5,"a 150 kg giant gets pounced by the raptor")

	var boss_i:int=g.fighters.size()-1
	var boss=g.fighters[boss_i]
	check(boss.get_meta("story_boss",false) and boss.mass>raptor.mass*2.,"the leader is the largest dinosaur of the ladder")
	player.mass=900.
	player.position=Vector3(-20.,0,6.)
	boss.position=Vector3(46.,0,-18.)
	boss.impact_age=9.
	ai=g.hunt.intent(boss_i,g)
	check(not ai.has("punch") and ai.get("speed_limit",9.)<=1.2,"the leader stays on its ground while the giant is far and small")
	player.mass=boss.mass*.72
	g.prologue.step(g,DT)
	check(g.prologue.phase=="boss","growing to 70%% of the leader calls it out")
	player.grace=0.
	ai=g.hunt.intent(boss_i,g)
	check(ai.get("speed_limit",0.)>=2.5,"a big enough giant draws the leader out")

	pack.lose_mass(999.)
	g._on_defeat(pack)
	check(not g.ended and g.hunt.return_at[compy]<0.,"a hunted animal does not respawn in the prologue")
	boss.set_meta("test_survivor",false)
	boss.lose_mass(9999.)
	g._on_defeat(boss)
	check(g.ended and g.hud.modal_title.text=="복수 완료" and g.hud.select.selected==Hunt.MODE,"defeating the leader ends the prologue and offers the dinosaur age")

	g.start_game(Hunt.MODE)
	await physics_frame
	g.set_process(false)
	g.set_physics_process(false)
	check(not g.hunt.story and g.arena.get_script()==g.Valley and g.fighters.size()==Hunt.STARTS.size() and g.fighters.back().get_meta("rex",false),"the regular dinosaur age is unchanged")
	print("PROLOGUE28 %d checks / %d failures" % [checks,failures])
	quit(failures)
