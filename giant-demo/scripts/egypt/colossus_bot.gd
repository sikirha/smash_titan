extends "res://scripts/medieval/armour_bot.gd"
# The duelling head of a statue, with its own power every now and then.

var spell := 6.

func step(dt:float) -> void:
	if me.state=="soar": return
	super.step(dt)
	if calm or not me.alive() or not foe.alive(): return
	spell=maxf(0.,spell-dt)
	if spell>0. or me.state!="move" or not me.climbers.is_empty(): return
	var d:float=foe.at().distance_to(me.at())/me.h
	if d>(5. if me.kind=="horus" else 3.4) or me.kind=="anubis" and d<.5: return
	spell=rng.randf_range(8.,12.)*stage.patience()
	for b in me.intent.BUTTONS: me.intent.release(b)
	me.special()
