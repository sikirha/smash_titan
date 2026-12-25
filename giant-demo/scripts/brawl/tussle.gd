extends RefCounted
# An animal under someone's knees fights back. Two things it does, with opposite answers:
#   buck  it heaves the rider to one side: lean the other way and keep the fists still
#   snap  it bends its neck back to bite: a fist on the way stops it
# Whoever answers right hits harder for a moment, whoever does not is bitten or thrown.
# Times are real seconds, because they are measured against a person's reactions.

const TELL := .42               # buck: the body gathers itself
const BUCK := 1.05              # and is over
const LEAN := .34               # how long the rider has to lean against it
const OPEN := .30               # snap: from here a fist counts
const BITE := .86               # and here the jaws close
const REWARD := 3               # blows that land harder afterwards
const HARDER := 1.6

var prey
var rider = null
var what := ""                  # "", "buck" or "snap"
var t := 0.
var wait := .8
var dir := Vector2.RIGHT        # where a buck throws the rider
var leaned := 0.
var last := ""
var rng := RandomNumberGenerator.new()
var after := 0.                 # settling once it is over
var won := 0
var lost := 0

func _init(beast) -> void:
	prey=beast
	rng.seed=beast.get_instance_id()

func can_bite() -> bool:
	return ["nip","bite","chomp"].any(func(m): return m in prey.body.moves)

func tick(dt:float) -> void:
	var by=prey.pinned_by
	if by!=rider:
		rider=by
		what=""
		wait=.75
		last=""
	if by==null or by.state!="mount" or not by.spent or by.ending or prey.limp>0. or not prey.alive():
		what=""
		after=0.
		if by!=null: by.rocked=by.rocked.move_toward(Vector2.ZERO,4.*dt)
		return
	after=maxf(0.,after-dt)
	if what=="":
		by.rocked=by.rocked.move_toward(Vector2.ZERO,4.*dt)
		wait-=dt
		if wait<=0.: _start()
		return
	t+=dt
	if what=="buck": _buck(by,dt)
	elif t>=BITE: _bite(by)

func _start() -> void:
	what="snap" if can_bite() and last!="" and (last=="buck" and rng.randf()<.65) else "buck"
	last=what
	t=0.
	leaned=0.
	if what=="buck":
		# Off to one side, along the screen so that one key answers it.
		var side:Vector2=prey.facing.orthogonal()*(1. if rng.randf()<.5 else -1.)
		dir=Vector2(signf(side.x),0) if absf(side.x)>absf(side.y) else Vector2(0,signf(side.y))
	prey.arena.note("growl",prey)

# How far the body has thrown itself over, 0..1.
func heave() -> float:
	if what!="buck": return 0.
	return -.22*sin(PI*clampf(t/TELL,0.,1.)) if t<TELL else sin(PI*clampf((t-TELL)/(BUCK-TELL),0.,1.))

# How far the jaws have come round, 0..1.
func reach() -> float:
	return smoothstep(0.,BITE,t) if what=="snap" else 0.

func open_to_fist() -> bool:
	return what=="snap" and t>=OPEN

func _buck(by,dt:float) -> void:
	var swinging:bool=by.t<by.data().get("end",0.)
	if by.intent.move.dot(-dir)>.5 and not swinging: leaned+=dt
	var firm:=clampf(leaned/LEAN,0.,1.)
	by.rocked=by.rocked.lerp(dir*heave()*lerpf(1.,.35,firm),1.-exp(-18.*dt))
	if t<BUCK: return
	if firm>=1.:
		_held(by,"버텼다! 지금 때려!")
		return
	_over()
	lost+=1
	prey.pin_escape+=.55
	if prey.pin_escape>=.9: throw_off(dir)
	else:
		by.say("흔들린다!","bad")
		prey.arena.note("teeter",by)

func _held(by,word:String) -> void:
	_over()
	won+=1
	prey.pin_escape=maxf(0.,prey.pin_escape-.25)
	prey.pummel+=.10
	by.harder=REWARD
	by.say(word,"good")
	prey.arena.note("saved",by)

# A fist came down while the jaws were on their way.
func foiled() -> void:
	prey.pummel+=.12
	_held(rider,"입을 막았다!")

func _bite(by) -> void:
	_over()
	lost+=1
	prey.pin_escape+=.30
	prey.arena.note("bite",prey)
	by.take_blow("chest",prey.facing,.8,by.chest_point())
	by.freeze=.08
	by.hurt_by(prey,6.*clampf(prey.arena.strength(prey,by,"upper"),.5,1.4),Vector2.ZERO)
	if not by.alive(): return
	by.say("물렸다!","bad")
	if prey.pin_escape>=.9: throw_off(prey.facing.orthogonal())

func _over() -> void:
	what=""
	after=.2
	wait=rng.randf_range(.85,1.5)

# Off it goes, and the animal is on its feet again.
func throw_off(way:Vector2) -> void:
	var by=prey.pinned_by
	what=""
	if by==null: return
	by._unpin()
	by.rocked=Vector2.ZERO
	by.harder=0
	by.become_thrown(prey,way*1.7*by.h*by.tempo,1.25*by.h*by.tempo,.05)
	by.hop_harm=.35
	by.say("튕겨 나갔다!","bad")
	prey.pin_escape=0.
	prey.down_left=0.
	prey.roused=prey.arena.clock+5.
	prey.arena.note("whoosh",prey,1.4)
