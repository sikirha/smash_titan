extends "res://scripts/jurassic/beast_bot.gd"
# How the animals and people of the Ice Age hunt.

const RUNNERS := ["rhino","elasmotherium","mammoth"]

var driven := 0.                # seconds the drums still push it at the giant
var beat := 3.
var camp := Vector2.ZERO        # people stay near their fire

func setup(beast,giant,stage_,seed_:int) -> void:
	super.setup(beast,giant,stage_,seed_)
	camp=home
	match beast.kind:
		"hunter","archer":
			see=8.5
			leash=14.
			roam=1.6
		"shaman":
			see=13.
			leash=3.
			roam=.6
		"smilodon": see=6.
		"rhino","elasmotherium":
			see=5.
			leash=16.
			roam=3.

func step(dt:float) -> void:
	driven=maxf(0.,driven-dt)
	if driven>0. and foe.alive(): anger=maxf(anger,1.)
	if me.alive() and me.state=="climb":
		me.intent.move=Vector2.ZERO
		me.intent.stick=Vector2.ZERO
		_cling(dt)
		return
	if me.alive() and me.state=="lock":
		_contest(dt)
		return
	super.step(dt)

# Claws in, a bite every half second, creeping up toward the neck.
func _cling(dt:float) -> void:
	me.intent.down["brace"]=false
	me.intent.stick=Vector2(0,.12 if me.climb_s<.80 else 0.)
	pause-=dt*me.tempo
	if pause<=0.:
		pause=.62
		me.intent.tap("punch")
	anger=4.

func _contest(dt:float) -> void:
	me.intent.move=me.facing*.6
	if rng.randf()<dt*1.3*stage.contest(): me.intent.tap("punch")
	anger=5.

func _notice() -> void:
	super._notice()
	# People run for it once the giant towers over them.
	if me.kind=="shaman" and not calm and foe.alive() and me.at().distance_to(foe.at())<see*me.h: anger=maxf(anger,2.)

func _flees() -> bool:
	if me.person(): return false
	return super._flees()

func _attack(dir:Vector2,gap:float,off:float,ready:bool) -> void:
	var i=me.intent
	match me.kind:
		"wolf":
			# One at a time: the others trot around the giant and look for its back.
			if ready and gap>.9 and gap<2.1 and off<.35 and rng.randf()<.5: return _go("pounce",2.4)
			if ready and gap<.55 and off<.7:
				_go("bite",1.5)
				retreat=.7
				return
			if rest>.3 or _others_busy()>0: _circle(dir,gap,1.7)
			else: _close(dir,gap,.25)
		"smilodon":
			if ready and gap>.55 and gap<1.6 and off<.30: return _go("pounce",3.0)
			if ready and gap<.45 and off<.8: return _go("swipe" if rng.randf()<.55 else "bite",1.7)
			if rest>.6: _circle(dir,gap,1.3)
			else: _close(dir,gap,.30)
		"bear":
			if ready and gap<.50 and off<.9: return _go("swipe" if rng.randf()<.6 else "bite",1.7)
			_close(dir,gap,.25)
		"rhino":
			if ready and gap>.7 and gap<5. and off<.22: return _go("charge",2.6)
			if ready and gap<.40 and off<.6: return _go("toss",1.9)
			if gap<1.0 and off>.9 and rest<=.4: i.move=me.facing.rotated(-.5*signf(me.facing.cross(dir)))
			elif rest>.8 and gap<1.6: i.move=-dir
			else: _close(dir,gap,.25)
		"elasmotherium":
			if ready and gap>.8 and gap<4.5 and off<.20: return _go("charge",3.0)
			if ready and gap<.40 and off<.6: return _go("toss",2.1)
			# Makes room for the next run instead of pushing on.
			if gap<1.4 and rest>.3: i.move=(-dir).rotated(.5*circle)
			else: _close(dir,gap,.8 if ready else 2.2)
		"mammoth":
			var angry:bool=me.hp<.5*me.max_hp
			if ready and gap>.55 and gap<3. and off<.25 and rng.randf()<(.8 if angry else .5): return _go("charge",2.6 if angry else 3.4)
			if ready and gap<.42 and off<1.1:
				var r:=rng.randf()
				if r<.45: return _go("swipe",2.1)
				if r<.75 and off<.6: return _go("toss",2.3)
				if me.cooldown.slam<=0. and r<.90:
					me.cooldown.slam=10.
					return _go("slam",2.6)
				if off<1.: return _go("swipe",2.)
			_close(dir,gap,.22)
		"hunter","archer":
			var far:float=gap
			if me.at().distance_to(camp)>leash*me.h:
				i.move=(camp-me.at()).normalized()
				return
			if ready and far>1.6 and far<8. and off<.3: return _go("spear" if me.kind=="hunter" else "fire",3.2 if me.kind=="hunter" else 3.9)
			if far<3.0: i.move=(-dir).rotated(.5*circle)
			elif far>6.: i.move=dir
			else: i.move=dir.orthogonal()*circle*.5
		"shaman":
			beat-=rng.randf()*.0
			if rest<=0.:
				me.begin("drum")
				rest=5.5
				stage.drums(me)
			elif gap<2.: i.move=-dir
