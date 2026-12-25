extends RefCounted
# Behaviour of one animal: graze near home, notice the giant when it is worth
# noticing, then hunt in the manner of its kind. Fills in the same intent as a
# player and starts its attacks through Beast.begin().

var me
var foe                         # the giant
var stage
var home := Vector2.ZERO
var roam := 2.                  # strolling circle, in body heights
var see := 7.                   # how far it notices, in body heights
var leash := 26.
var ignore := .0                # prey lighter than this share of its own weight is not food
var pack := []                  # bots that take turns attacking
var rng := RandomNumberGenerator.new()
var target := Vector2.ZERO
var pause := 0.
var rest := 1.
var anger := 0.                 # seconds it stays after the giant
var last_hp := 0.
var wiggle := 0.
var circle := 1.
var retreat := 0.
var breath := 4.5               # how long it can still run away
var calm := false               # scripted: leaves the giant alone
var forced := 0.
var last_move := ""
# Among themselves (stage.feuds): who eats whom.
const DIET := {
	"compsognathus":["repenomamus"],
	"raptor":["repenomamus","compsognathus"],
	"dilophosaurus":["compsognathus","raptor"],
	"rex":["raptor","dilophosaurus"],
}
var giant                       # `foe` is whoever it is after right now
var glance := 0.
var sated := 0.                 # not hungry for this long
var feeding := 0.
var meal := Vector2.ZERO
var feared = null               # something bigger is after it
var winded := 0.                # seconds of running for its life
var haven = null                # where it runs to, or just away
var chasing := 0.
var bait := false               # of a pair: this one shows itself, the other goes round
var feint := 0.

func setup(beast,giant_,stage_,seed_:int) -> void:
	me=beast
	foe=giant_
	giant=giant_
	stage=stage_
	home=me.at()
	target=home
	last_hp=me.hp
	rng.seed=seed_
	circle=1. if rng.randf()<.5 else -1.

func hunting() -> bool:
	return anger>0. and not calm

func step(dt:float) -> void:
	var i=me.intent
	i.move=Vector2.ZERO
	i.down["brace"]=false
	rest=maxf(0.,rest-dt*me.tempo)
	retreat=maxf(0.,retreat-dt*me.tempo)
	forced=maxf(0.,forced-dt)
	anger=maxf(0.,anger-dt)
	if not me.alive(): return
	if stage.feuds: _look_about(dt)
	_notice()
	me.hunting=hunting() or forced>0. or feared!=null
	match me.state:
		"teeter":
			if me.t>.35: i.move=-me.tilt.normalized()*.75
			return
		"held","down":
			wiggle-=dt*me.tempo
			if wiggle<=0.:
				wiggle=.34
				me.wiggle_dir=Vector2.ZERO
				i.move=Vector2.RIGHT.rotated(rng.randf()*TAU)
			return
	if me.busy(): return
	if me.tugged_by!=null:
		_tugged(dt)
		return
	if not me.climbers.is_empty():
		_climbed(dt)
		return
	if feared!=null: _escape(dt)
	elif feeding>0.: _feed(dt)
	elif hunting() and foe.alive(): _hunt(dt)
	else: _stroll(dt)

func _notice() -> void:
	var hurt:bool=me.hp<last_hp-.01
	last_hp=me.hp
	if hurt and me.hit_by==giant and foe!=giant:
		foe=giant
		feeding=0.
	if calm or not foe.alive():
		anger=0.
		return
	if hurt: anger=maxf(anger,6. if foe.mass>me.mass*ignore else 1.6)
	if foe!=giant:
		anger=maxf(anger,1.)
		return
	if foe.mass<me.mass*ignore: return
	var d:float=foe.at().distance_to(me.at())/me.h
	if d<see*(1.6 if anger>0. else 1.) and me.at().distance_to(home)<leash*me.h: anger=maxf(anger,2.5)

func _stroll(dt:float) -> void:
	pause-=dt*me.tempo
	if pause>0.: return
	var to:Vector2=target-me.at()
	if to.length()<.6*me.h or pause<-14.:
		target=home+Vector2.from_angle(rng.randf()*TAU)*rng.randf_range(.3,1.)*roam*me.h
		pause=rng.randf_range(.5,3.5)
		return
	me.intent.move=to.normalized()

func _climbed(dt:float) -> void:
	# Runs in circles to get rid of the weight, which is just what trips it. Late,
	# clumsy counter-lean, then a shake that can be held through.
	me.hunting=true
	pause-=dt*me.tempo
	if pause<=0.:
		pause=rng.randf_range(1.2,2.6)
		circle=-circle
	if me.tilt.length()>.25: me.intent.move=-me.tilt.normalized()*.45
	elif me.at().distance_to(home)>leash*me.h: me.intent.move=(home-me.at()).normalized()
	else: me.intent.move=me.facing.rotated(.55*circle)
	if rest<=0.:
		me.intent.tap("brace")
		rest=rng.randf_range(4.6,6.6)

# Someone has the tail: bolt, then whip round to get the teeth on them.
func _tugged(dt:float) -> void:
	var i=me.intent
	var by=me.tugged_by
	me.hunting=true
	anger=maxf(anger,4.)
	i.aim=by.position+Vector3.UP*by.h*.5
	var to:Vector2=(by.at()-me.at()).normalized()
	pause-=dt*me.tempo
	if pause<=0.:
		pause=rng.randf_range(.9,1.7)
		circle=-circle
		wiggle=0. if wiggle>0. else 1.
	if rest<=0.:
		if absf(me.facing.angle_to(to))<.8: return _go("bite" if "bite" in me.body.moves else "nip",1.4)
		if "tail" in me.body.moves and rng.randf()<dt*.8: return _go("tail",2.6)
	i.move=-to if wiggle<=0. else me.facing.rotated(signf(me.facing.angle_to(to))*1.2)

func _others_busy() -> int:
	var n:=0
	for b in pack:
		if b!=self and b.me.alive() and b.me.busy() and b.me.state in ["windup","punch","charge","dive","cast"]: n+=1
	return n

func _go(move:String,wait:float) -> void:
	last_move=move
	me.begin(move)
	rest=wait*rng.randf_range(.85,1.25)*stage.patience()

func _hunt(dt:float) -> void:
	var i=me.intent
	i.aim=foe.position+Vector3.UP*foe.h*.5
	var to:Vector2=foe.at()-me.at()
	var dir:=to.normalized()
	var gap:float=me.arena.nearest_skin(me,foe).gap/me.h
	var off:float=absf(me.facing.angle_to(to))
	# A chase that comes past is caught where the giant can see it.
	if foe!=giant and me.has_meta("passing") and chasing<9. and foe.at().distance_to(giant.at())>4.2*giant.h: rest=maxf(rest,.1)
	var ready:bool=rest<=0. and foe.state!="held" and _others_busy()==0 and foe.fresh<=0.
	# Whoever is on the ground gets a moment before the next bite.
	if foe.state in ["fall","down","thrown","rise"] and not me.body.get("huge",false): ready=ready and foe.state=="down" and foe.t>1.3
	breath-=dt*me.tempo
	if breath<-3.5: breath=4.5
	if _flees():
		# Badly hurt pack animals scatter instead of trading bites, until out of breath.
		if gap<9.: i.move=(-dir).rotated(.35*circle*sin(me.age*1.3))
		return
	if retreat>0.:
		i.move=(-dir).rotated(.9*circle)
		return
	_attack(dir,gap,off,ready)

# How each kind goes about it. gap: skin to skin in own heights, off: angle to the nose.
func _attack(dir:Vector2,gap:float,off:float,ready:bool) -> void:
	var i=me.intent
	match me.kind:
		"repenomamus":
			if ready and gap>.7 and gap<2.6 and off<.35 and last_move!="charge": return _go("charge",1.9)
			if ready and gap<.42 and off<.7: return _go("nip",1.15)
			_close(dir,gap,.25)
		"compsognathus":
			if ready and gap<.42 and off<.7:
				_go("nip",1.3)
				retreat=.75
				return
			if rest>0. or _others_busy()>0: _circle(dir,gap,2.2)
			else: _close(dir,gap,.2)
		"raptor":
			if _pair(dir,gap,off,ready): return
			if ready and gap>.55 and gap<1.7 and off<.35 and rng.randf()<.7: return _go("pounce",2.2)
			if ready and gap<.5 and off<.7: return _go("bite",1.5)
			if rest>.4 or _others_busy()>0: _circle(dir,gap,1.6)
			else: _close(dir,gap,.3)
		"dilophosaurus":
			if ready and off>1.7 and gap<.9: return _go("tail",1.6)
			if ready and gap>1.3 and gap<5. and off<.4 and rng.randf()<.5: return _go("spit",2.4)
			if ready and gap<.5 and off<.7: return _go("bite",1.5)
			# Spits from where fists do not reach, and makes room again after a bite.
			if rest>.7 and gap<1.5 and foe==giant: i.move=(-dir).rotated(.5*circle)
			else: _close(dir,gap,.3)
		"rex":
			if ready and off>1.8 and gap<.9: return _go("tail",1.6)
			if ready and gap>(1. if foe==giant else 2.) and gap<4. and off<.3 and rng.randf()<.6: return _go("charge",2.2)
			if ready and gap<.5 and off<.65: return _go("chomp" if rng.randf()<.4 else "bite",1.6)
			_close(dir,gap,.3)
		"brachiosaurus":
			var d:float=foe.at().distance_to(me.at())/me.h
			if "part" in me and _colossal(d,off,ready): return
			if ready and d<.46 and off<1.4:
				if me.cooldown.slam<=0. and rng.randf()<.35:
					me.cooldown.slam=9.
					return _go("slam",2.4)
				last_move="stomp"
				me.start_trample(foe)
				rest=rng.randf_range(1.7,2.6)*stage.patience()
				return
			if ready and off>1.75 and gap<.55: return _go("tail",2.)
			if d>.34: i.move=dir

# --- one another --------------------------------------------------------------------------

# Who is worth hunting, and who is to be run from.
func _look_about(dt:float) -> void:
	sated=maxf(0.,sated-dt)
	feeding=maxf(0.,feeding-dt)
	winded=maxf(0.,winded-.4*dt)
	if foe!=giant:
		chasing+=dt
		if not is_instance_valid(foe): foe=giant
		elif not foe.alive(): _won(foe)
		elif chasing>(22. if me.has_meta("passing") else 14.) or foe.hp<=(foe.kept+.03)*foe.max_hp:
			# Too fast, or nothing more to be had from it.
			foe=giant
			sated=20.
			anger=0.
	glance-=dt
	if glance>0.: return
	glance=.35
	feared=null
	if calm or me.at().distance_to(giant.at())>40.*giant.h+4.*me.h: return
	var near:float=INF
	for m in stage.minds:
		if m==self or m.foe!=me or not m.hunting() or not m.me.alive(): continue
		var d:float=m.me.at().distance_to(me.at())
		if d>7.*m.me.h or d>near: continue
		near=d
		if m.me.mass>1.5*me.mass: feared=m.me
		elif foe==giant and anger<=0.: _after(m.me)
	if feared!=null or sated>0. or feeding>0. or not DIET.has(me.kind) or foe!=giant: return
	var to_giant:float=giant.at().distance_to(me.at()) if anger>0. else INF
	var best=null
	near=minf(5.5*me.h,.75*to_giant)
	for b in stage.beasts:
		if b==me or not b.alive() or not b.kind in DIET[me.kind] or b.mass>.95*me.mass or b.mass<.03*me.mass: continue
		if b.hp<=(b.kept+.15)*b.max_hp or b.holder!=null or b.pinned_by!=null or stage.mind_of(b).calm: continue
		var d:float=b.at().distance_to(me.at())
		if d<near:
			near=d
			best=b
	if best!=null: _after(best)

func _after(who) -> void:
	foe=who
	chasing=0.
	anger=3.
	rest=minf(rest,.3)

func _won(who) -> void:
	meal=who.at()
	foe=giant
	sated=35.
	feeding=4.5
	anger=0.
	pause=.6

# Head down over what it has killed; anybody who comes for a share is chased off.
func _feed(dt:float) -> void:
	var to:Vector2=meal-me.at()
	if giant.alive() and giant.at().distance_to(meal)<1.1*me.h+giant.h and feeding<3.6 and giant.mass>.3*me.mass:
		feeding=0.
		foe=giant
		anger=5.
		return
	me.intent.aim=Vector3(meal.x,0,meal.y)
	if to.length()>me.body.long[1]*me.h+.15*me.h: me.intent.move=to.normalized()*.8
	pause-=dt*me.tempo
	if pause<=0.:
		pause=.9
		stage.bite_off(me,meal)

func _escape(dt:float) -> void:
	winded=minf(9.,winded+dt)
	var away:Vector2=(me.at()-feared.at()).normalized()
	if haven!=null and haven.distance_to(me.at())>2.*me.h: away=(away*.5+(haven-me.at()).normalized()).normalized()
	# Quick off the mark, but it does not last.
	me.intent.move=away.rotated(.25*sin(me.age*2.1)*circle)*lerpf(1.,.55,smoothstep(3.,7.,winded))

# Two raptors: one dances in front of the giant, the other slips behind its back and
# leaps from there. Turning round makes them change places.
func _pair(dir:Vector2,gap:float,off:float,ready:bool) -> bool:
	if foe!=giant: return false
	var mate=null
	for b in pack:
		if b!=self and b.me.alive() and b.hunting() and b.foe==giant and b.me.at().distance_to(giant.at())<9.*me.h: mate=b
	if mate==null: return false
	var i=me.intent
	var seen:float=absf(giant.facing.angle_to(-dir))         # 0: right before its eyes
	var other:float=absf(giant.facing.angle_to(mate.me.at()-giant.at()))
	bait=seen<other+(.45 if bait else -.45) if bait==mate.bait or absf(seen-other)>.45 else bait
	if bait:
		feint-=.0166*me.tempo
		if feint<-.55: feint=rng.randf_range(.9,1.5)
		if ready and gap<.45 and off<.7 and seen>1.2:
			_go("bite",2.4)
			return true
		# In and out of reach, never quite there.
		var want:=.55 if feint<0. else 1.25
		i.move=(dir*clampf((gap-want)*2.2,-1.,1.)+dir.orthogonal()*circle*.45).limit_length(1.)
		return true
	if ready and seen>1.9 and gap>.35 and gap<1.75 and off<.4 and mate.me.state!="windup" and mate.me.state!="dive":
		giant.say("뒤에서 온다!","bad")
		_go("pounce",2.7)
		return true
	# Round the giant at a distance, the shorter way to its back.
	var turn:float=signf(giant.facing.cross(-dir))
	if absf(turn)<.5: turn=circle
	var round_:Vector2=(-dir).rotated(turn*.6)*(1.55*me.h+giant.radius()+.5*me.h)+giant.at()-me.at()
	i.move=round_.normalized() if seen<2.6 else dir*clampf(gap-1.2,-1.,1.)
	return true

# What the Brachiosaurus does once a part of it has given way.
func _colossal(d:float,off:float,ready:bool) -> bool:
	if me.part==me.HIND:
		# Front end up, back end guarded: whoever comes from behind meets the tail.
		if ready and d<.50 and off>1.05:
			_go("tail",1.5)
			return true
		if ready and d<.55 and off<.9 and me.cooldown.slam<=0. and rng.randf()<.6:
			me.cooldown.slam=7.
			_go("slam",2.)
			return true
	elif me.part>=me.NECK:
		if ready and d<.80 and off<.75:
			_go("sweep",2.4)
			return true
		if d<.55 and off<1.2:
			me.intent.move=Vector2.ZERO
			me.intent.aim=foe.position
			return true
	return false

func _flees() -> bool:
	return me.body.get("timid",false) and me.mass<.68*me.prime and breath>0.

func _close(dir:Vector2,gap:float,near:float) -> void:
	if gap>near: me.intent.move=dir
	elif rest>.6: me.intent.move=-dir*.5

func _circle(dir:Vector2,gap:float,at:float) -> void:
	me.intent.move=(dir.orthogonal()*circle+dir*clampf(gap-at,-1.,1.)).normalized()*.85
