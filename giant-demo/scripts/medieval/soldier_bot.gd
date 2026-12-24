extends "res://scripts/iceage/ice_bot.gd"
# How the garrison fights: guards ring the giant and stab in turns, a knight rides
# off, wheels round and charges again.

var bend := 0.
var bend_side := 1.
var bend_dir := Vector2.ZERO
var away := 0.                  # seconds a knight still rides off after a run

func setup(beast,giant,stage_,seed_:int) -> void:
	super.setup(beast,giant,stage_,seed_)
	match beast.kind:
		"guard","captain":
			see=9.
			leash=34.
			roam=2.2
		"knight":
			see=20.
			leash=60.
			roam=8.

func _notice() -> void:
	super._notice()
	# Soldiers come when the bell rings, whatever they see themselves.
	if not calm and foe.alive() and stage.hunted(me): anger=maxf(anger,2.)

func step(dt:float) -> void:
	super.step(dt)
	if me.alive() and not me.busy() and me.intent.move.length()>.1: _round(dt)

# Houses stand between a soldier and the giant: along the wall until the way is free.
func _round(dt:float) -> void:
	bend=maxf(0.,bend-dt)
	var want:Vector2=me.intent.move.normalized()
	var r:float=me.radius()
	for t in stage.world.near(me.at()+want*(r+.7*me.h),r+.3):
		if t.down or t.fall>=0. or t.soft: continue
		var off:Vector2=stage.world.offset(t,me.at())
		if off.length()-t.r>r+1.1*me.h or off.dot(want)>-.15*off.length(): continue
		if bend<=0.: bend_side=1. if off.orthogonal().dot(want)>=0. else -1.
		bend=1.6
		bend_dir=(off.normalized().orthogonal()*bend_side+off.normalized()*.25).normalized()
		break
	if bend>0.: me.intent.move=bend_dir.lerp(want,1.-clampf(bend/1.2,0.,1.)).normalized()*me.intent.move.length()

func _flees() -> bool:
	return false

func _attack(dir:Vector2,gap:float,off:float,ready:bool) -> void:
	var i=me.intent
	match me.kind:
		"guard","captain":
			if ready and gap<.62 and off<.5: return _go("thrust",1.7 if me.kind=="captain" else 2.2)
			if ready and me.kind=="guard" and gap>2.6 and gap<7. and off<.3 and rng.randf()<.25: return _go("spear",3.4)
			if rest>.4 or _others_busy()>0: _circle(dir,gap,1.35)
			else: _close(dir,gap,.42)
		"knight":
			away=maxf(0.,away-1./60.)
			if ready and gap>1.7 and gap<6.5 and off<.16:
				away=1.7
				return _go("charge",2.4)
			if away>0. or gap<1.6 and rest>.2:
				# Out of reach first, then round.
				i.move=(-dir).rotated(.55*circle)
				return
			if gap<.35 and off<.5 and ready: return _go("bite",1.8)
			if _others_busy()>0: _circle(dir,gap,3.4)
			elif off>.3 or gap>6.5: i.move=dir
			elif gap<2.4: i.move=(-dir).rotated(.5*circle)
			else: i.move=dir*.7
