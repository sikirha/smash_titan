extends "res://scripts/brawl/brawler.gd"
# The guardian of the castle: a giant of the same kind as the player, under steel.
# The full moves of a duel work on him; blows on a plate do a third of their harm
# until that plate has had enough and flies off.

const PLATE := {"head":9.,"chest":15.,"belly":10.,"arms":10.,"legs":11.}
const NAMES := {"head":"투구","chest":"흉갑","belly":"허리 갑옷","arms":"팔 갑옷","legs":"다리 갑옷"}
const STEEL_SHARE := .42

var kind := "giant"
var hunting := false
var prey_speed := 0.
var plate := PLATE.duplicate()
var asleep := true
var names := NAMES              # what each plate is called

func set_kind(_name:String) -> void:
	max_hp=165.
	hp=max_hp
	skills=["roar"]
	own_scale=true
	upper_share=.56

func gain(_weight:float) -> void:
	pass

func _escape_burst(_amount:float) -> void:
	pass

func hp_cap() -> float:
	return max_hp

func top_pace() -> float:
	# Steel is heavy: whoever runs gets away.
	return super.top_pace()*.62

func start_pace() -> float:
	return super.start_pace()*.72

func tick(dt:float) -> void:
	if asleep: grace=maxf(grace,.3)
	super.tick(dt)

func part_of(name:String) -> String:
	if name.begins_with("leg"): return "legs"
	if name.begins_with("arm") or name.begins_with("hand"): return "arms"
	return name if plate.has(name) else "chest"

func covered() -> int:
	var n:=0
	for p in plate: if plate[p]>0.: n+=1
	return n

func hurt_by(by,amount:float,dir:Vector2) -> void:
	if grace>0. or not alive(): return
	var part:=part_of(String(blow.get("part","chest")))
	# The arms are in every guard: they take what the bare chest no longer does.
	if part=="chest" and plate.chest<=0. and plate.arms>0.: part="arms"
	if plate[part]>0. and amount<900.:
		plate[part]-=amount
		amount*=STEEL_SHARE
		if plate[part]<=0.: _lose(part,dir)
	super.hurt_by(by,amount,dir)

func _lose(part:String,dir:Vector2) -> void:
	say(names[part]+"이 떨어졌다!","hit")
	arena.note("block",self,1.6,chest_point())
	unbalance(dir*2.2)
	var stage=arena.world.stage
	for at in rig.shed(part):
		arena.world.chips(at,.03*h,Color("#9aa0a6"),7,dir)
		var p=arena.world.spawn_morsel("bit",at,.06*stage.hero.h,.02*stage.hero.prime,"mineral")
		p.wait=.8
		p.kick(dir.rotated(randf_range(-1.,1.))*.6*h,.5*h)
	stage.plate_off(part)

# A house thrown at it bursts on the steel: the soundest plate near the hit pays.
func battered(amount:float,dir:Vector2) -> void:
	if grace>0. or not alive(): return
	var part:="chest"
	for p in plate: if plate[p]>plate[part]: part=p
	blow={"part":part,"dir":dir,"force":1.2,"point":chest_point()}
	hurt_by(arena.world.stage.hero,amount,dir)
	unbalance(dir*1.4)
