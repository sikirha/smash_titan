extends RefCounted
# 추락 프롤로그. 외계에서 떨어진 거인이 레페노마무스(공룡 시대의 쥐 같은 포유류)에게 얻어맞아
# 작아진다. 너무 작아지면 녀석은 거인을 먹잇감으로 보지 않고 그냥 지나간다.
# 열매와 솔방울을 깨서 천천히 다시 커진 뒤 레페노마무스에게 복수하고,
# 콤프소그나투스 무리, 랩터, 어린 볏공룡 순으로 점점 큰 동물에게 도전해 우두머리를 쓰러뜨리면 끝난다.
# 누가 언제 덤비는지는 dino_hunt.gd PROLOGUE의 ignore_ratio가 정한다. 여기서는 흐름과 안내만 맡는다.

const AMBUSH_LIMIT := 40.0
const METRES_PER_UNIT := .166 # one world unit in metres (a 1 kg giant stands 10 cm)
const REVENGE_RATIO := .9
const BOSS_RATIO := .7

var phase := "crash"
var clock := 0.0
var goal := ""
var crater := Vector3.ZERO
var target := -1

func start() -> void:
	phase="crash"
	clock=0.
	goal=""
	target=-1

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
	var rat:=find(game,"story_rat")
	if rat>0: game.hunt.forced_until[rat]=game.elapsed+AMBUSH_LIMIT
	game.hud.say("하늘에서 떨어진 거인. 정신을 차리기도 전에 뭔가 다가온다…",4.0)

func step(game, dt:float) -> void:
	clock+=dt
	var player=game.fighters[0]
	var rat:=find(game,"story_rat")
	match phase:
		"crash":
			crash(game)
			phase="ambush"
		"ambush":
			var unseen:bool=rat>0 and game.hunt.ignores(rat,game.fighters[rat],player)
			if clock>2.5 and (unseen or clock>AMBUSH_LIMIT or not alive(game,rat)):
				phase="forage"
				if rat>0:
					# It loses interest at once: no parting bites on a giant it no longer sees.
					game.hunt.forced_until[rat]=0.
					game.hunt.alerted_until[rat]=0.
				game.hud.say("너무 작아져서 레페노마무스가 너를 못 본 척 지나간다. 열매를 깨서 다시 커져. F로 땅을 내려찍을 수 있어.",5.)
		"forage":
			if not alive(game,rat):
				phase="ladder"
			elif player.mass>=game.fighters[rat].mass*REVENGE_RATIO:
				phase="revenge"
				game.hunt.forced_until[rat]=game.elapsed+AMBUSH_LIMIT
				game.hud.say("이제 녀석과 덩치가 비슷해. 레페노마무스를 찾아가 갚아 줘.",4.0)
		"revenge":
			if not alive(game,rat):
				phase="ladder"
				game.hud.say("복수 성공. 이제 더 큰 녀석들에게 하나씩 도전해.",4.0)
	if phase=="ladder":
		var boss:=find(game,"story_boss")
		if boss>0 and (remaining(game)==0 or player.mass>=game.fighters[boss].mass*BOSS_RATIO):
			phase="boss"
			game.hud.say("볏공룡 우두머리가 너를 알아챘다. 마지막 도전이야.",4.0)
		else:
			var rival:=next_rival(game)
			if rival!=target and rival>0:
				target=rival
				var f=game.fighters[rival]
				game.hud.say("다음 상대: %s   ·   키 %s" % [f.get_meta("opponent_name"),height_text(f)],3.5)
	var me:="키 %s · %s" % [height_text(player),game.HUD.mass_units(player.mass)]
	match phase:
		"ambush": goal="뭔가 덮친다!   버텨 봐   ·   "+me
		"forage":
			var need:float=game.fighters[rat].mass*REVENGE_RATIO if rat>0 else 0.
			goal="열매를 깨서 다시 커지기   %s / %s   ·   %s" % [game.HUD.mass_units(player.mass),game.HUD.mass_units(need),height_text(player)]
		"revenge": goal="레페노마무스에게 복수하기   ·   "+me
		"ladder":
			var boss:=find(game,"story_boss")
			var rival_name:String=game.fighters[target].get_meta("opponent_name") if alive(game,target) else "-"
			var boss_need:float=game.fighters[boss].mass*BOSS_RATIO if boss>0 else 0.
			goal="다음 상대 %s   ·   남은 %d   ·   %s   ·   우두머리 도전 %s" % [rival_name,remaining(game),me,game.HUD.mass_units(boss_need)]
		"boss": goal="볏공룡 우두머리 쓰러뜨리기   ·   "+me
