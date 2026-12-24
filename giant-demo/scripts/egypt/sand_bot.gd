extends "res://scripts/medieval/soldier_bot.gd"
# How the Pharaoh's side fights.

var spell := 5.                 # until the next big trick
var turn_left := 0.

func setup(beast,giant,stage_,seed_:int) -> void:
	super.setup(beast,giant,stage_,seed_)
	match beast.kind:
		"guard","overseer":
			see=9.
			leash=40.
			roam=2.2
		"chariot":
			see=20.
			leash=90.
			roam=8.
		"scorpion":
			see=6.
			leash=30.
			roam=2.
		"cobra":
			see=5.
			leash=20.
			roam=1.2
		"sphinx":
			see=6.
			leash=8.
			roam=1.

func step(dt:float) -> void:
	if "asleep" in me and me.kind=="sphinx": me.asleep=calm
	spell=maxf(0.,spell-dt)
	if calm and me.kind=="sphinx":
		me.intent.clear()
		return
	super.step(dt)

func _attack(dir:Vector2,gap:float,off:float,ready:bool) -> void:
	var i=me.intent
	match me.kind:
		"guard","overseer":
			if ready and gap<.62 and off<.5: return _go("thrust",1.8 if me.kind=="overseer" else 2.2)
			if ready and me.kind=="guard" and gap>2.6 and gap<7. and off<.3 and rng.randf()<.25: return _go("spear",3.4)
			if rest>.4 or _others_busy()>0: _circle(dir,gap,1.35)
			else: _close(dir,gap,.42)
		"chariot":
			away=maxf(0.,away-1./60.)
			if ready and gap>1.7 and gap<6.5 and off<.16:
				away=1.9
				return _go("charge",2.6)
			if ready and gap>2.2 and gap<9. and off<1.2 and rng.randf()<.02: return _go("fire",1.6)
			if away>0. or gap<1.6 and rest>.2:
				i.move=(-dir).rotated(.55*circle)
				return
			if _others_busy()>0: _circle(dir,gap,3.6)
			elif off>.3 or gap>6.5: i.move=dir
			elif gap<2.4: i.move=(-dir).rotated(.5*circle)
			else: i.move=dir*.7
		"scorpion":
			if ready and gap<.75 and off<.9 and spell<=0.:
				spell=rng.randf_range(5.,8.)*stage.patience()
				return _go("sting",2.2)
			if ready and gap>1.1 and gap<3.2 and off<.25 and rng.randf()<.5: return _go("charge",2.8)
			if ready and gap<.42 and off<.8: return _go("swipe" if rng.randf()<.65 else "bite",1.7)
			if rest>.7: _circle(dir,gap,.9)
			else: _close(dir,gap,.25)
		"cobra":
			if ready and off>1.7 and gap<.8: return _go("tail",1.9)
			if ready and gap>1.2 and gap<4.5 and off<.4 and spell<=0.:
				spell=rng.randf_range(4.,7.)*stage.patience()
				return _go("spit",1.8)
			if ready and gap>.9 and gap<2.6 and off<.25 and rng.randf()<.4: return _go("charge",2.8)
			if ready and gap<.55 and off<.6: return _go("bite",1.7)
			if rest>.6: _circle(dir,gap,1.1)
			else: _close(dir,gap,.35)
		"sphinx":
			if ready and spell<=0. and gap>.25:
				spell=rng.randf_range(5.5,8.5)*(.7 if me.merged else 1.)*stage.patience()
				return _go("beam" if me.gem>0. and rng.randf()<.55 else "sand",2.)
			if ready and gap>.8 and gap<3. and off<.22 and rng.randf()<.5: return _go("charge",3.2)
			if ready and gap<.48 and off<1.1:
				if me.cooldown.slam<=0. and rng.randf()<.3:
					me.cooldown.slam=9.
					return _go("slam",2.6)
				return _go("swipe",2.1)
			_close(dir,gap,.25)
