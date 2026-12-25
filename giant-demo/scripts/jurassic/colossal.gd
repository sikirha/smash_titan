extends "res://scripts/jurassic/beast.gd"
# The Brachiosaurus comes down in three steps, each asking for something else:
#   FORE  the front legs carry it: hang on to one and beat it until it gives way
#   HIND  it keeps the front off the ground and guards its back with the tail
#   NECK  the legs hold no more, it sweeps its neck over the ground; after a sweep
#         the head stays low for a moment and can be taken
# Fists alone never carry it past a step: the falls do the damage.

enum {FORE,HIND,NECK,DONE}
const FLOORS := [.64,.32,.10,0.]    # health share it keeps until that step has given way
const FALLS := [.30,.30,.20]        # what coming down costs at least
const REST := 2.8                   # how long the head stays on the ground
const NAMES := ["앞다리","뒷다리","목",""]

var part := FORE
var neck_wear := 0.
var told := -99.
var giving := false             # the part that carries it has just let go
var swept := 0.                 # -1..1, where along its arc the neck is
var laid := 0.                  # 0 head up, 1 head on the ground

func tick(dt:float) -> void:
	super.tick(dt)
	if freeze>0.: return
	var low:=0.
	match state:
		"punch": if move_name=="sweep": low=smoothstep(.10,.62,t)
		"bow": low=1.-smoothstep(REST-.55,REST,t)
	laid=lerpf(laid,low,1.-exp(-9.*dt))
	if state=="punch" and move_name=="sweep": swept=tail_side*lerpf(-1.,1.,smoothstep(.70,1.35,t))
	elif state!="bow": swept=lerpf(swept,0.,1.-exp(-2.*dt))
	neck_wear=maxf(0.,neck_wear-.02*dt)

# Which part a climber is at.
func place_of(who) -> int:
	if who.climb_leg!=3. and who.climb_s<.45: return FORE if absf(who.climb_leg)>1.5 else HIND
	return NECK if who.climb_s>=.68 else DONE

func weak_here(who) -> bool:
	return part<DONE and place_of(who)==part

# How much a blow at a leg wears it down.
func leg_share(who) -> float:
	if weak_here(who): return .50
	if place_of(who) in [FORE,HIND]: _hint(who)
	return .12

func _hint(who) -> void:
	if arena.clock-told<5. or part==DONE: return
	told=arena.clock
	who.say("여기는 끄떡없다! %s를 노리자" % NAMES[part] if part!=NECK else "다리는 끝났다! 목을 노리자","bad")

# A blow at the neck or the head.
func neck_struck(who,heft:float) -> void:
	if part!=NECK: return
	neck_wear+=.055*clampf(heft,.8,1.6)
	if neck_wear<1.: return
	neck_wear=0.
	give_way(who)

func give_way(who) -> void:
	say("%s가 꺾였다!" % NAMES[part] if part!=NECK else "목이 꺾였다!","hit")
	arena.note("heavy",self,1.5,who.position)
	giving=true
	start_fall((facing*(1. if part!=HIND else -.5)+facing.orthogonal()*(.8 if tail_side>0. else -.8)).normalized())

# It sways under a shove but stays up: only the part that carries it brings it down.
func unbalance(kick:Vector2) -> void:
	if part==DONE:
		super.unbalance(kick)
		return
	super.unbalance(kick*.4)
	tilt_vel=tilt_vel.limit_length(1.6)

func start_fall(dir:Vector2,kind:="lost") -> void:
	if part<DONE and not giving and not climbers.any(func(who): return weak_here(who)): return
	giving=false
	super.start_fall(dir,kind)

# Its own stride trips it only over the part that is already giving.
func tangle(amount:float) -> void:
	var who=climbers[0] if not climbers.is_empty() else null
	if who!=null and place_of(who) in [FORE,HIND]: amount*=.6 if weak_here(who) else .12
	super.tangle(amount)

func enter(next:String,name:="") -> void:
	var fell:bool=state=="fall" and next=="down"
	super.enter(next,name)
	if fell and part<DONE and hp>0.: _broken()

func _broken() -> void:
	var goal:float=minf(hp-FALLS[part]*max_hp,(FLOORS[part]+.02)*max_hp)
	goal=maxf(goal,FLOORS[part]*max_hp)
	var harm:=hp-goal
	part+=1
	leg_wear=0.
	leg_falls=0
	trip_load=0.
	trips=0
	neck_wear=0.
	if harm>0.: hurt_by(null,harm,Vector2.ZERO)
	down_left=4.6 if part==DONE else 3.2
	arena.note("stage",self,1.5)

# No way past a step but bringing it down.
func hurt_by(who,amount:float,dir:Vector2) -> void:
	if amount<900.: amount=minf(amount,maxf(0.,hp-FLOORS[part]*max_hp))
	super.hurt_by(who,amount,dir)

func begin(move:String) -> void:
	if move!="sweep":
		super.begin(move)
		return
	if state!="move": return
	enter("punch","sweep")
	tail_side=1. if facing.cross(aim_dir())<0. else -1.
	arena.note("growl",self)

func _punch(dt:float,own:float) -> void:
	if move_name!="sweep":
		super._punch(dt,own)
		return
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	look=facing
	if t>=data().end: enter("bow")

func _own_state(dt:float,own:float) -> void:
	if state=="bow":
		vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
		look=facing
		if t>=REST: enter("move")
		return
	super._own_state(dt,own)
