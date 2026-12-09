extends RefCounted
# 쥬라기 튜토리얼(추락 프롤로그). 도시에서 핵을 맞고 흩어진 거인이 쥬라기 숲에 떨어져 깨어난다.
# 레페노마무스(공룡 시대의 쥐 같은 포유류)가 들이받아 날려 보내면 거인은 작아지고,
# 녀석은 거인을 먹잇감으로 보지 않고 그냥 지나간다.
# 열매와 솔방울을 깨서 천천히 다시 커진 뒤 레페노마무스에게 복수하고,
# 콤프소그나투스 무리, 랩터, 어린 볏공룡 순으로 점점 큰 동물에게 도전해 우두머리를 쓰러뜨리면 끝난다.
# 누가 언제 덤비는지는 dino_hunt.gd PROLOGUE의 ignore_ratio가 정한다. 여기서는 흐름과 안내만 맡는다.

# 쥬라기 튜토리얼 흐름 (도시에서 핵을 맞고 흩어진 거인이 깨어나는 곳):
#   crash 추락 → lying 쓰러져 있음 → dizzy 일어나 머리를 흔듦 → charge 레페노마무스 돌진
#   → flung 들이받혀 날아가며 작아짐 → forage 떨어진 충격으로 열매가 터지고, 흡수 안내
#   → revenge 복수 → ladder 점점 큰 공룡 → boss 볏공룡 우두머리.

const LIE_TIME := 2.4
const DIZZY_TIME := 2.8
const CHARGE_LIMIT := 7.0
const CHARGE_START := 6.5 # how far behind the giant the rat bursts out
const FLIGHT_TIME := 1.3
# Mass left after the ram: under the rat's notice (its ignore_ratio .12 x 3.5 kg).
const KNOCK_MASS := .38
const SPILL_RADIUS := 2.6
const SPILL_COUNT := 6
const METRES_PER_UNIT := .166 # one world unit in metres (a 1 kg giant stands 10 cm)
const REVENGE_RATIO := .9
const BOSS_RATIO := .7

var phase := "crash"
var clock := 0.0
var phase_clock := 0.0
var goal := ""
var crater := Vector3.ZERO
var target := -1
var flight_from := Vector3.ZERO
var flight_to := Vector3.ZERO
var landing_mass := 0.0
var lesson := 0

func start() -> void:
	phase="crash"
	clock=0.
	phase_clock=0.
	goal=""
	target=-1
	lesson=0

func enter(next:String) -> void:
	phase=next
	phase_clock=0.

func find(game, meta:String) -> int:
	for i in range(1,game.fighters.size()):
		if game.fighters[i].get_meta(meta,false): return i
	return -1

func alive(game, index:int) -> bool:
	return index>0 and index<game.fighters.size() and not game.fighters[index].eliminated()

# Next rung of the ladder: the lightest living animal that is neither the rat nor the leader.
func next_rival(game) -> int:
	var best:=-1
	for i in range(1,game.fighters.size()):
		var f=game.fighters[i]
		if f.eliminated() or f.get_meta("story_boss",false) or f.get_meta("story_rat",false): continue
		if best<0 or f.mass<game.fighters[best].mass: best=i
	return best

func remaining(game) -> int:
	var count:=0
	for i in range(1,game.fighters.size()):
		var f=game.fighters[i]
		if not f.eliminated() and not f.get_meta("story_boss",false) and not f.get_meta("story_rat",false): count+=1
	return count

# Shown height of a story body: its drawn height, which follows its mass.
static func height_text(f) -> String:
	var per_size:float=f.height_per_size if f.height_per_size>0. else 3.248
	var metres:float=f.size_factor*per_size*METRES_PER_UNIT
	return "%d cm" % roundi(metres*100.) if metres<1. else "%.1f m" % metres

func crash(game) -> void:
	var player=game.fighters[0]
	crater=player.global_position
	crater.y=0.
	game.hud.valley_map.crater=Vector2(crater.x,crater.z)
	if "crater" in game.arena and game.arena.crater!=null: game.arena.crater.scale=Vector3.ONE*clampf(player.size_factor/.55,.2,1.)
	for i in 8:
		var spoke:=Vector2.RIGHT.rotated(TAU*i/8.)
		game.field.burst(crater+Vector3(spoke.x,0,spoke.y)*1.2,spoke,1.1,true)
	game.impact_feedback(player.facing,1.5)
	player.fall(player.facing)
	# Out cold: the stun keeps the body on the floor until it comes round.
	player.stun_left=LIE_TIME
	game.hud.say("1억 5천만 년 전, 쥬라기 숲.  핵폭발 속에서 흩어졌던 거인이 하늘에서 떨어졌다…",LIE_TIME+1.)

# The fruit patch the rat will knock the giant into: the nearest berries a few
# body lengths from the crater.
func fruit_patch(game) -> Vector3:
	var best:=Vector3.INF
	for prop in game.arena.structures:
		if prop.broken or prop.material!="wood" or prop.reward>1.: continue
		var at:Vector3=prop.global_position
		var gap:=Vector2(at.x-crater.x,at.z-crater.z).length()
		if gap<4. or gap>14.: continue
		if best==Vector3.INF or gap<Vector2(best.x-crater.x,best.z-crater.z).length(): best=at
	if best==Vector3.INF: best=crater+Vector3(6.,0,-4.)
	best.y=0.
	return best

func begin_charge(game, rat:int) -> void:
	var player=game.fighters[0]
	flight_to=fruit_patch(game)
	var here:Vector3=player.global_position
	var line:=Vector2(flight_to.x-here.x,flight_to.z-here.z).normalized()
	var f=game.fighters[rat]
	var from:=Vector2(here.x,here.z)-line*CHARGE_START
	var edge:Vector2=game.arena.half_extent-Vector2(2.,2.)
	from=from.clamp(-edge,edge)
	f.position=Vector3(from.x,f.position.y,from.y)
	f.facing=line
	f.state="idle"
	f.stun_left=0.
	game.hunt.forced_until[rat]=game.elapsed+CHARGE_LIMIT
	game.hud.say("저건… 쥐?  레페노마무스가 덤불에서 튀어나와 돌진한다!",3.)

# The rat rams the dazed giant: it flies into the fruit patch, losing most of itself.
func ram(game, rat:int) -> void:
	var player=game.fighters[0]
	var f=game.fighters[rat]
	var here:Vector3=player.global_position
	flight_from=Vector3(here.x,0.,here.z)
	var path:=Vector2(flight_to.x-here.x,flight_to.z-here.z)
	var dir:Vector2=path.normalized() if path.length()>.1 else f.facing
	var lost:float=player.mass-KNOCK_MASS
	if lost>0.:
		game._on_mass_hit(player,here+Vector3.UP*.3*player.size_factor,lost,dir)
		player.mass=KNOCK_MASS
		player.mass_lost+=lost
		player.refresh_size()
	player.stun_left=0.
	player.dizzy_amount=0.
	player.enter_action("launched")
	player.launch_start_height=0.
	player.launch_lift=0.
	player.jump_height=0.
	player.launch_duration=FLIGHT_TIME
	player.launch_peak=clampf(path.length()*.22,.6,3.)
	player.launch_knockdown=true
	player.fall_dir=dir
	player.recoil=Vector2.ZERO
	player.drive=Vector2.ZERO
	player.move_speed=0.
	player.facing=-dir
	# The rat runs on through where the giant stood, no longer interested.
	game.hunt.forced_until[rat]=0.
	game.hunt.alerted_until[rat]=0.
	f.recoil=-dir*.5
	game.impact_feedback(dir,1.4)
	game.hud.say("쾅!  들이받혀 날아가며 몸이 부서져 나간다…",2.)

# Landing in the fruit patch bursts the berries around it open.
func spill(game) -> int:
	var player=game.fighters[0]
	var here:Vector3=player.global_position
	var near:Array=[]
	for prop in game.arena.structures:
		if prop.broken or prop.reward>1.: continue
		var gap:=Vector2(prop.global_position.x-here.x,prop.global_position.z-here.z).length()
		if gap<SPILL_RADIUS: near.append([gap,prop])
	near.sort_custom(func(a,b): return a[0]<b[0])
	var count:=0
	for pair in near:
		if count>=SPILL_COUNT: break
		var prop=pair[1]
		prop.shatter(prop.global_position+Vector3.UP*.05,player)
		count+=1
	for i in 6:
		var spoke:=Vector2.RIGHT.rotated(TAU*i/6.)
		game.field.burst(here+Vector3(spoke.x,0,spoke.y)*.4,spoke,.7,true)
	game.impact_feedback(player.fall_dir,.9)
	return count

func step(game, dt:float) -> void:
	clock+=dt
	phase_clock+=dt
	var player=game.fighters[0]
	var rat:=find(game,"story_rat")
	match phase:
		"crash":
			crash(game)
			enter("lying")
		"lying":
			if phase_clock>=LIE_TIME and player.state not in ["down","rise"]:
				enter("dizzy")
				player.stun_left=DIZZY_TIME
				game.hud.say("으으… 여긴 어디지?  머리가 핑 돈다.",DIZZY_TIME)
		"dizzy":
			player.dizzy_amount=move_toward(player.dizzy_amount,1. if phase_clock<DIZZY_TIME-.4 else 0.,dt*3.)
			if phase_clock>=DIZZY_TIME:
				player.dizzy_amount=0.
				if alive(game,rat):
					begin_charge(game,rat)
					enter("charge")
				else:
					enter("forage")
		"charge":
			var f=game.fighters[rat] if alive(game,rat) else null
			if f==null:
				enter("forage")
			else:
				game.hunt.forced_until[rat]=maxf(game.hunt.forced_until[rat],game.elapsed+1.)
				var gap:float=f.planar_position().distance_to(player.planar_position())
				# Its head reaches the giant about where it would otherwise bite.
				var reach:float=1.95*f.size_factor+.5*player.size_factor
				if gap<reach+.1 or phase_clock>CHARGE_LIMIT:
					ram(game,rat)
					enter("flung")
		"flung":
			var k:=clampf(phase_clock/FLIGHT_TIME,0.,1.)
			if player.state=="launched":
				var at:=flight_from.lerp(flight_to,k)
				player.position.x=at.x
				player.position.z=at.z
			if k>=1. and player.state!="launched":
				var spilled:=spill(game)
				landing_mass=player.mass
				lesson=0
				enter("forage")
				player.stun_left=maxf(player.stun_left,.6)
				game.hud.say("떨어진 충격으로 열매 %d개가 터졌어.  금빛으로 빛나는 조각이 자원이야." % spilled,4.)
		"forage":
			forage_lessons(game,player)
			if alive(game,rat) and player.mass>=game.fighters[rat].mass*REVENGE_RATIO:
				enter("revenge")
				game.hunt.forced_until[rat]=game.elapsed+40.
				game.hud.say("이제 녀석과 덩치가 비슷해.  레페노마무스를 찾아가 갚아 줘.",4.0)
			elif not alive(game,rat):
				enter("ladder")
		"revenge":
			if not alive(game,rat):
				enter("ladder")
				game.hud.say("복수 성공.  이제 더 큰 녀석들에게 하나씩 도전해.  쓰러뜨린 동물의 살점도 흡수할 수 있어.",4.5)
	if phase=="ladder":
		var boss:=find(game,"story_boss")
		if boss>0 and (remaining(game)==0 or player.mass>=game.fighters[boss].mass*BOSS_RATIO):
			enter("boss")
			game.hud.say("볏공룡 우두머리가 너를 알아챘다. 마지막 도전이야.",4.0)
		else:
			var rival:=next_rival(game)
			if rival!=target and rival>0:
				target=rival
				var f=game.fighters[rival]
				game.hud.say("다음 상대: %s   ·   키 %s" % [f.get_meta("opponent_name"),height_text(f)],3.5)
	var me:="키 %s · %s" % [height_text(player),game.HUD.mass_units(player.mass)]
	match phase:
		"crash","lying": goal="정신을 잃었다…"
		"dizzy": goal="정신 차리는 중…"
		"charge","flung": goal="뭔가 덮친다!   ·   "+me
		"forage":
			var need:float=game.fighters[rat].mass*REVENGE_RATIO if rat>0 else 0.
			goal="자원을 흡수해 다시 커지기   %s / %s   ·   %s" % [game.HUD.mass_units(player.mass),game.HUD.mass_units(need),height_text(player)]
		"revenge": goal="레페노마무스에게 복수하기   ·   "+me
		"ladder":
			var boss:=find(game,"story_boss")
			var rival_name:String=game.fighters[target].get_meta("opponent_name") if alive(game,target) else "-"
			var boss_need:float=game.fighters[boss].mass*BOSS_RATIO if boss>0 else 0.
			goal="다음 상대 %s   ·   남은 %d   ·   %s   ·   우두머리 도전 %s" % [rival_name,remaining(game),me,game.HUD.mass_units(boss_need)]
		"boss": goal="볏공룡 우두머리 쓰러뜨리기   ·   "+me

# Tutorial lines after the landing, one at a time as the player does each thing.
func forage_lessons(game, player) -> void:
	if lesson<2 and player.mass>landing_mass+.0005:
		lesson=2
		game.hud.say("흡수 성공!  흡수한 만큼 무거워지고 키도 커져.  열매·풀은 나무, 돌은 광물, 살점은 단백질 자원이야.",5.5)
		return
	match lesson:
		0:
			if phase_clock>4.5:
				lesson=1
				game.hud.say("빛나는 조각 가까이 걸어가면 저절로 흡수돼.  거인은 마우스 커서 쪽으로 걷고, 스페이스를 누르면 멈춰.",5.)
		1:
			if phase_clock>14.:
				game.hud.say("금빛 테두리가 깜박이는 조각 위로 지나가 봐.",3.)
				phase_clock=4.6
		2:
			if game.hud.feed_time<=0.:
				lesson=3
				game.hud.say("열매에 다가가 좌클릭으로 때리면 금이 가고, 깨지면 자원이 쏟아져.  아직 너무 큰 건 못 부숴.",5.5)
		3:
			if game.hud.feed_time<=0.:
				lesson=4
				game.hud.say("F로 땅을 내려찍으면 주변이 한꺼번에 흔들려.  레페노마무스만큼 커지면 복수할 수 있어.",5.5)
