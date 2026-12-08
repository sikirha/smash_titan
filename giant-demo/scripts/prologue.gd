extends RefCounted
# 추락 프롤로그. 외계에서 떨어진 거인이 추락 충격으로 부서지고, 작은 무리에게 더 깎인다.
# 너무 작아지면 무리가 흥미를 잃는다. 흩어진 자기 파편과 재료를 흡수해 다시 커진 뒤
# 콤프소그나투스, 랩터 순으로 사냥하고 볏공룡 우두머리에게 복수하면 끝난다.
# 누가 언제 덤비는지는 dino_hunt.gd PROLOGUE의 ignore_ratio가 정한다. 여기서는 흐름과 안내만 맡는다.

const CRASH_MASS := 3.6
const GROW_MASS := 6.0
const BOSS_MASS := 14.0
const AMBUSH_LIMIT := 16.0
const SHARD_CLUSTERS := 5
const SHARD_SPECIAL_CHANCE := .12

var phase := "crash"
var clock := 0.0
var goal := ""
var crater := Vector3.ZERO

func start() -> void:
	phase="crash"
	clock=0.
	goal=""

func pack(game) -> Array:
	var animals:=[]
	for i in range(1,game.fighters.size()):
		var f=game.fighters[i]
		if not f.eliminated() and not f.get_meta("story_boss",false): animals.append(i)
	return animals

func pack_ignores(game) -> bool:
	for i in pack(game):
		if not game.hunt.ignores(i,game.fighters[i],game.fighters[0]): return false
	return true

func crash(game) -> void:
	var player=game.fighters[0]
	crater=player.global_position
	crater.y=0.
	game.hud.valley_map.crater=Vector2(crater.x,crater.z)
	var lost:float=maxf(0.,player.mass-CRASH_MASS)
	player.mass=CRASH_MASS
	player.refresh_size()
	# Most of the lost body lands nearby as alien shards; a little is gone for good.
	var turn:float=game.rng.randf_range(0.,TAU)
	for i in SHARD_CLUSTERS:
		var spoke:Vector2=Vector2.from_angle(turn+TAU*i/SHARD_CLUSTERS)*game.rng.randf_range(2.4,4.6)
		var at:=crater+Vector3(spoke.x,0.,spoke.y)
		game.field.spawn_rubble(at,lost*.85/SHARD_CLUSTERS,0,"mineral",SHARD_SPECIAL_CHANCE)
	for i in 8:
		var spoke:=Vector2.RIGHT.rotated(TAU*i/8.)
		game.field.burst(crater+Vector3(spoke.x,0,spoke.y)*1.2,spoke,1.1,true)
	game.impact_feedback(player.facing,1.5)
	player.fall(player.facing)
	game.hud.say("하늘에서 떨어진 거인. 추락 충격에 몸이 부서져 흩어졌다…",4.0)

func step(game, dt:float) -> void:
	clock+=dt
	var player=game.fighters[0]
	match phase:
		"crash":
			crash(game)
			phase="ambush"
		"ambush":
			if clock>2.5 and (pack_ignores(game) or clock>AMBUSH_LIMIT):
				phase="grow"
				game.hud.say("너무 작아져서 무리가 흥미를 잃었다. 흩어진 파편을 밟아 다시 커져.",4.0)
		"grow":
			if player.mass>=GROW_MASS:
				phase="hunt"
				game.hud.say("다시 덤벼든다. 이제 작은 녀석부터 하나씩 잡아.",3.5)
		"hunt":
			if player.mass>=BOSS_MASS:
				phase="boss"
				game.hud.say("볏공룡 우두머리가 너를 알아챘다. 복수할 시간이야.",3.5)
	match phase:
		"ambush": goal="작은 무리가 덮친다!   버텨 봐"
		"grow": goal="파편을 밟아 다시 커지기   %.1f / %d kg" % [player.mass,int(GROW_MASS)]
		"hunt": goal="사냥 남은 %d   ·   우두머리 도전 %.1f / %d kg" % [pack(game).size(),player.mass,int(BOSS_MASS)]
		"boss": goal="볏공룡 우두머리 쓰러뜨리기   ·   %.1f kg" % player.mass
