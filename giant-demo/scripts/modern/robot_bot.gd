extends "res://scripts/egypt/colossus_bot.gd"
# The duelling head of the robot: every few seconds one of its three powers.

var last_power := ""

func step(dt:float) -> void:
	if me.state in ["volley","ray"]: return
	spell=99.                  # the statues' own countdown is not used here
	var wait:=spell_in-dt
	spell_in=wait
	super.step(dt)
	if calm or not me.alive() or not foe.alive() or wait>0. or me.state!="move" or not me.climbers.is_empty(): return
	var d:float=foe.at().distance_to(me.at())/me.h
	var can:=["volley"]
	if d<5.: can.append("soar")
	if d<4. and me.hp<.66*me.max_hp: can.append("ray")
	if can.size()>1: can.erase(last_power)
	last_power=can[rng.randi()%can.size()]
	spell_in=rng.randf_range(6.,9.)*stage.patience()
	for b in me.intent.BUTTONS: me.intent.release(b)
	me.use(last_power)

var spell_in := 4.
