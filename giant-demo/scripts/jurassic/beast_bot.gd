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

func setup(beast,giant,stage_,seed_:int) -> void:
	me=beast
	foe=giant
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
	_notice()
	me.hunting=hunting() or forced>0.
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
	if hunting() and foe.alive(): _hunt(dt)
	else: _stroll(dt)

func _notice() -> void:
	var hurt:bool=me.hp<last_hp-.01
	last_hp=me.hp
	if calm or not foe.alive():
		anger=0.
		return
	if hurt: anger=maxf(anger,6. if foe.mass>me.mass*ignore else 1.6)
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
			if ready and gap>.55 and gap<1.7 and off<.35 and rng.randf()<.7: return _go("pounce",2.2)
			if ready and gap<.5 and off<.7: return _go("bite",1.5)
			if rest>.4 or _others_busy()>0: _circle(dir,gap,1.6)
			else: _close(dir,gap,.3)
		"dilophosaurus":
			if ready and off>1.7 and gap<.9: return _go("tail",1.6)
			if ready and gap>1.3 and gap<5. and off<.4 and rng.randf()<.5: return _go("spit",2.4)
			if ready and gap<.5 and off<.7: return _go("bite",1.5)
			_close(dir,gap,.3)
		"rex":
			if ready and off>1.8 and gap<.9: return _go("tail",1.6)
			if ready and gap>1. and gap<3.2 and off<.3 and rng.randf()<.6: return _go("charge",2.4)
			if ready and gap<.5 and off<.65: return _go("chomp" if rng.randf()<.4 else "bite",1.6)
			_close(dir,gap,.3)
		"brachiosaurus":
			var d:float=foe.at().distance_to(me.at())/me.h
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

func _flees() -> bool:
	return me.body.get("timid",false) and me.mass<.68*me.prime and breath>0.

func _close(dir:Vector2,gap:float,near:float) -> void:
	if gap>near: me.intent.move=dir
	elif rest>.6: me.intent.move=-dir*.5

func _circle(dir:Vector2,gap:float,at:float) -> void:
	me.intent.move=(dir.orthogonal()*circle+dir*clampf(gap-at,-1.,1.)).normalized()*.85
