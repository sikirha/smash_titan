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
const REGROW_MASS := 1.0 # back to the size it fell at
# Tutorial walking pace in body heights per second (small bodies otherwise
# cover many body lengths a second; that speed-up starts in the main game).
const PACE := 2.0
const BOSS_RATIO := .7

# ---------------------------------------------------------------------------
# 튜토리얼 표. 단계 순서, 대사, 목표 문구, 키 안내를 모두 여기서 고친다.
#   say:   [말하는 쪽, 대사, 클릭해야 넘어가는지]
#   goal:  목표 패널 문구 (%d 는 진행 수, %s 는 질량 표시)
#   keys:  "키|설명" 칩
#   count: 몇 번 해야 끝나는지 (없으면 1)
# 무엇을 하면 끝나는지는 lesson_done()에서 id로 판정한다.
# ---------------------------------------------------------------------------
const STORY_LINES := {
	"crash":[["","1억 5천만 년 전 · 쥬라기 숲",false],["","핵폭발 속에서 흩어졌던 거인이 하늘에서 떨어졌다…",false]],
	"dizzy":[["거인","으으… 여긴 어디지?  머리가 핑 돈다…",false]],
	"charge":[["거인","저건… 쥐?!",false]],
	"ram":[["","쾅!  레페노마무스에게 들이받혀 날아가며 몸이 부서져 나간다…",false]],
	"land":[["거인","크윽… 몸이 이렇게나 작아지다니.",false],["안내","떨어진 충격으로 열매가 터졌어.  금빛으로 깜박이는 조각이 자원이야.",true]],
}
const LESSONS := [
	{"id":"move","title":"걸어 보기",
		"say":[["안내","먼저 걷는 법부터.  바닥을 좌클릭하면 그 지점까지 걸어가서 멈춰.",true],["안내","좌클릭을 누른 채로 있으면 커서를 따라 계속 걸어.  빛나는 표지까지 가 봐.",false]],
		"goal":"빛나는 표지까지 걸어가기","keys":["좌클릭|바닥을 찍으면 그곳까지 걷기","좌클릭 유지|커서 따라 걷기"]},
	{"id":"stop","title":"멈추기",
		"say":[["안내","잘했어.  걷다가 멈추고 싶으면 스페이스를 눌러.  바닥을 찍어 걷다가 도중에 멈춰 봐.",false]],
		"goal":"걷는 도중 스페이스로 멈추기","keys":["좌클릭|걷기","스페이스|그 자리에 멈추기"]},
	{"id":"absorb","title":"자원 흡수",
		"say":[["안내","이제 자원을 모으자.  금빛 조각 위로 걸어가면 저절로 몸에 흡수돼.",false]],
		"goal":"자원 흡수 %d / %d","count":3,"keys":["좌클릭|조각 쪽으로 걷기"]},
	{"id":"hit","title":"열매 깨기",
		"say":[["안내","흡수한 만큼 무거워지고 키도 커져.  열매·풀은 나무, 돌은 광물, 동물 살점은 단백질 자원이야.",true],
			["안내","직접 자원을 만들어 보자.  열매에 커서를 올리면 주먹 모양으로 바뀌어.",true],
			["안내","그때 좌클릭하면 다가가서 때려.  몇 번 때리면 열매가 깨지고 자원이 쏟아져.",false]],
		"goal":"열매 깨기 %d / %d","count":2,"keys":["커서|열매 위 = 주먹","좌클릭|다가가서 때리기"]},
	{"id":"slam","title":"내려찍기",
		"say":[["안내","기술 하나 더.  F를 누르면 땅을 내려찍어 주변을 한꺼번에 흔들어.  몇 초마다 다시 쓸 수 있어.",false]],
		"goal":"F로 땅 내려찍기","keys":["F|지면 내려찍기"]},
	{"id":"regrow","title":"원래 크기로",
		"say":[["안내","이제 혼자서 해 봐.  열매를 깨고 흡수해서 추락했을 때 크기(1 kg)까지 돌아가자.",false]],
		"goal":"원래 크기로  %s / %s","keys":["좌클릭|열매 때리기 · 걷기","F|내려찍기"]},
	{"id":"grab","title":"집어 들기",
		"say":[["거인","몸이 돌아왔어.",false],["안내","우클릭은 잡기야.  열매에 대고 우클릭하면 다가가서 집어 들어.",false]],
		"goal":"열매 집어 들기","keys":["우클릭|잡기 · 집기"]},
	{"id":"throw","title":"던지기",
		"say":[["안내","든 채로 좌클릭하면 휘둘러 치고, 우클릭을 누르고 있다가 떼면 던져.  던져 봐.",false]],
		"goal":"들고 있는 열매 던지기","keys":["우클릭 유지 → 떼기|던지기","좌클릭|들고 휘둘러 치기"]},
	{"id":"grow","title":"다시 커지기",
		"say":[["거인","좋아… 그 쥐 녀석, 가만두지 않겠어.",false],
			["안내","입에 들어갈 만큼 작은 걸 들고 R을 누르면 삼켜서 두 배를 얻어.  지금은 열매가 아직 입보다 커.",true],
			["안내","레페노마무스 덩치의 90%까지 커지면 복수할 수 있어.  동쪽으로 갈수록 더 큰 먹이가 있어.",false]],
		"goal":"다시 커지기  %s / %s","keys":["좌클릭|열매·솔방울 깨기","우클릭 → R|작은 것 집어 삼키기 ×2","F|내려찍기"]},
	{"id":"revenge","title":"복수",
		"say":[["안내","이제 덩치가 비슷해!  레페노마무스를 찾아가.",false],
			["안내","녀석에게 커서를 올리면 주먹이 돼.  좌클릭은 다가가서 때리기, 우클릭은 붙잡기, Q를 누르고 있으면 막기.",false]],
		"goal":"레페노마무스 쓰러뜨리기","keys":["좌클릭|때리기","우클릭|붙잡기","Q 유지|막기"]},
	{"id":"ladder","title":"더 큰 상대",
		"say":[["거인","복수 성공!",false],["안내","이제 스스로 더 큰 녀석들에게 하나씩 도전해 봐.  쓰러뜨린 동물의 살점도 흡수할 수 있어.",false]],
		"goal":"다음 상대  %s","keys":[]},
	{"id":"boss","title":"마지막 도전",
		"say":[["","볏공룡 우두머리가 너를 알아챘다.",false],["안내","마지막 도전이야.  쓰러뜨리면 튜토리얼 끝.",false]],
		"goal":"볏공룡 우두머리 쓰러뜨리기","keys":["좌클릭|때리기","우클릭|붙잡기","F|내려찍기"]},
]

var phase := "crash"
var clock := 0.0
var phase_clock := 0.0
var goal := ""
var crater := Vector3.ZERO
var target := -1
var flight_from := Vector3.ZERO
var flight_to := Vector3.ZERO
var landing_mass := 0.0
var lesson := -1
var lesson_count := 0
var lesson_base := 0
var lesson_flag := false
var move_mark := Vector3.INF
var last_mass := 0.0

func start() -> void:
	phase="crash"
	clock=0.
	phase_clock=0.
	goal=""
	target=-1
	lesson=-1

func enter(next:String) -> void:
	phase=next
	phase_clock=0.

func pace_limit(player) -> float:
	var per_size:float=player.height_per_size if player.height_per_size>0. else 3.248
	return PACE*player.size_factor*per_size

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
	game.guide.clear()
	lines(game,"crash")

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
	lines(game,"charge")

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
	game.hunt.story_calm=true
	game.hunt.forced_until[rat]=0.
	game.hunt.alerted_until[rat]=0.
	f.recoil=-dir*.5
	game.impact_feedback(dir,1.4)
	game.guide.queue.clear()
	lines(game,"ram")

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

func lines(game, key:String) -> void:
	for l in STORY_LINES[key]: game.guide.say(l[0],l[1],l[2])

func lesson_index(id:String) -> int:
	for i in LESSONS.size():
		if LESSONS[i].id==id: return i
	return -1

func lesson_id() -> String:
	return LESSONS[lesson].id if lesson>=0 and lesson<LESSONS.size() else ""

# Tests and replays can jump straight to a later lesson.
func skip_to(game, id:String) -> void:
	game.guide.clear()
	begin_lesson(game,id)

func begin_lesson(game, id:String) -> void:
	var player=game.fighters[0]
	lesson=lesson_index(id)
	lesson_count=0
	lesson_flag=false
	last_mass=player.mass
	var entry:Dictionary=LESSONS[lesson]
	for l in entry.say: game.guide.say(l[0],l[1],l[2])
	game.guide.set_keys(entry.keys)
	game.guide.set_beacon(Vector3.INF)
	match id:
		"move":
			var toward:=nearest_food(game,player)
			var here:Vector3=player.global_position
			var dir:=Vector2(toward.x-here.x,toward.z-here.z).normalized() if toward!=Vector3.INF else Vector2.RIGHT
			if dir.is_zero_approx(): dir=Vector2.RIGHT
			var reach:float=3.5*body_height(player)
			move_mark=Vector3(here.x+dir.x*reach,0.,here.z+dir.y*reach)
		"hit": lesson_base=broken_food(game)
	refresh_goal(game,player)

func body_height(f) -> float:
	return f.size_factor*(f.height_per_size if f.height_per_size>0. else 3.248)

# Small things the giant can crack open right now.
func nearest_food(game, player, edible:=false) -> Vector3:
	var best:=Vector3.INF
	var here:Vector3=player.global_position
	for prop in game.arena.structures:
		if prop.broken or not prop.visible or prop.collision_layer==0: continue
		if prop.reward>maxf(.2,player.mass*1.5): continue
		if edible and not game.available_prop(player,prop): continue
		var at:Vector3=prop.global_position
		if best==Vector3.INF or here.distance_squared_to(at)<here.distance_squared_to(best): best=at
	return best

func broken_food(game) -> int:
	var n:=0
	for prop in game.arena.structures:
		if prop.broken and prop.reward<1.: n+=1
	return n

func nearest_rubble(game, player) -> Vector3:
	var best:=Vector3.INF
	var here:Vector3=player.global_position
	for r in game.field.rubble:
		var at:Vector3=r.landing
		if best==Vector3.INF or here.distance_squared_to(at)<here.distance_squared_to(best): best=at
	return best

func refresh_goal(game, player) -> void:
	if lesson<0: return
	var entry:Dictionary=LESSONS[lesson]
	var text:String=entry.goal
	match entry.id:
		"absorb","hit": text=text % [mini(lesson_count,int(entry.count)),int(entry.count)]
		"regrow": text=text % [game.HUD.mass_units(player.mass),game.HUD.mass_units(REGROW_MASS)]
		"grow":
			var rat:=find(game,"story_rat")
			var need:float=game.fighters[rat].mass*REVENGE_RATIO if rat>0 else 0.
			text=text % [game.HUD.mass_units(player.mass),game.HUD.mass_units(need)]
		"ladder": text=text % (game.fighters[target].get_meta("opponent_name") if alive(game,target) else "-")
	game.guide.set_goal("%d / %d  %s" % [lesson+1,LESSONS.size(),entry.title],[[text,false]])

# Advance through the lesson table: true once the current one is done.
func lesson_tick(game, player) -> bool:
	if lesson<0 or game.guide.waiting(): return false
	var id:=lesson_id()
	var scale:float=clampf(body_height(player)*.6,.12,20.)
	match id:
		"move":
			game.guide.set_beacon(move_mark,scale)
			return Vector2(move_mark.x-player.position.x,move_mark.z-player.position.z).length()<maxf(.25,body_height(player)*.7)
		"stop":
			if player.move_speed>.12 and game.keys.get(&"brake",false): return true
		"absorb":
			game.guide.set_beacon(nearest_rubble(game,player),scale)
			if player.mass>last_mass+.0002:
				lesson_count+=1
				refresh_goal(game,player)
			last_mass=player.mass
			if game.field.rubble.is_empty() and lesson_count>0: return true
			return lesson_count>=3
		"hit","grab":
			game.guide.set_beacon(nearest_food(game,player,id=="grab"),scale)
			if id=="grab": return is_instance_valid(game.held_prop)
			var n:=broken_food(game)-lesson_base
			if n!=lesson_count:
				lesson_count=n
				refresh_goal(game,player)
			return lesson_count>=2
		"throw":
			# Winding up (right button held) and then letting go counts as a throw.
			if game.keys.get(&"prop_swing",false): lesson_flag=true
			if not is_instance_valid(game.held_prop):
				if lesson_flag: return true
				# Let go some other way: pick one up again.
				game.guide.say("안내","놓쳤네.  다시 우클릭으로 집어서 던져 봐.",false)
				begin_lesson(game,"grab")
		"slam":
			return game.quake_cooldown>0.
		"regrow":
			if int(game.elapsed*2.)!=int((game.elapsed-1./60.)*2.): refresh_goal(game,player)
			return player.mass>=REGROW_MASS
		"grow":
			if int(game.elapsed*2.)!=int((game.elapsed-1./60.)*2.): refresh_goal(game,player)
		"revenge":
			var rat:=find(game,"story_rat")
			if alive(game,rat): game.guide.set_beacon(game.fighters[rat].global_position,scale)
		"ladder":
			if alive(game,target): game.guide.set_beacon(game.fighters[target].global_position,scale)
		"boss":
			var boss:=find(game,"story_boss")
			if alive(game,boss): game.guide.set_beacon(game.fighters[boss].global_position,scale)
	return false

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
				lines(game,"dizzy")
		"dizzy":
			player.dizzy_amount=move_toward(player.dizzy_amount,1. if phase_clock<DIZZY_TIME-.4 else 0.,dt*3.)
			if phase_clock>=DIZZY_TIME:
				player.dizzy_amount=0.
				if alive(game,rat):
					begin_charge(game,rat)
					enter("charge")
				else:
					enter("forage")
					begin_lesson(game,"move")
		"charge":
			var f=game.fighters[rat] if alive(game,rat) else null
			if f==null:
				enter("forage")
				begin_lesson(game,"move")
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
				spill(game)
				landing_mass=player.mass
				enter("forage")
				player.stun_left=maxf(player.stun_left,.6)
				lines(game,"land")
				begin_lesson(game,"move")
		"forage":
			if lesson_tick(game,player):
				game.guide.complete_flash()
				game.play_sound(game.ping,-6,1.2)
				var next:String=LESSONS[lesson+1].id
				begin_lesson(game,next)
			if lesson_id()=="grow" and alive(game,rat) and player.mass>=game.fighters[rat].mass*REVENGE_RATIO:
				enter("revenge")
				game.hunt.story_calm=false
				game.guide.complete_flash()
				begin_lesson(game,"revenge")
				game.hunt.forced_until[rat]=game.elapsed+40.
			elif not alive(game,rat):
				enter("ladder")
				begin_lesson(game,"ladder")
		"revenge":
			lesson_tick(game,player)
			if not alive(game,rat):
				enter("ladder")
				game.guide.complete_flash()
				begin_lesson(game,"ladder")
	if phase=="ladder":
		var boss:=find(game,"story_boss")
		if boss>0 and (remaining(game)==0 or player.mass>=game.fighters[boss].mass*BOSS_RATIO):
			enter("boss")
			begin_lesson(game,"boss")
		else:
			var rival:=next_rival(game)
			if rival!=target and rival>0:
				target=rival
				var f=game.fighters[rival]
				game.guide.say("","다음 상대: %s   ·   키 %s   (지금 내 키 %s)" % [f.get_meta("opponent_name"),height_text(f),height_text(player)],false)
				if lesson_id()!="ladder": begin_lesson(game,"ladder")
				else: refresh_goal(game,player)
			lesson_tick(game,player)
	elif phase=="boss":
		lesson_tick(game,player)
	var me:="키 %s · %s" % [height_text(player),game.HUD.mass_units(player.mass)]
	match phase:
		"crash","lying": goal="정신을 잃었다…"
		"dizzy": goal="정신 차리는 중…"
		"charge","flung": goal="뭔가 덮친다!   ·   "+me
		"forage": goal="%s   ·   %s" % [LESSONS[lesson].title if lesson>=0 else "",me]
		"revenge": goal="레페노마무스에게 복수하기   ·   "+me
		"ladder":
			var boss:=find(game,"story_boss")
			var rival_name:String=game.fighters[target].get_meta("opponent_name") if alive(game,target) else "-"
			var boss_need:float=game.fighters[boss].mass*BOSS_RATIO if boss>0 else 0.
			goal="다음 상대 %s   ·   남은 %d   ·   %s   ·   우두머리 도전 %s" % [rival_name,remaining(game),me,game.HUD.mass_units(boss_need)]
		"boss": goal="볏공룡 우두머리 쓰러뜨리기   ·   "+me
