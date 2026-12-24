extends "res://scripts/iceage/ice_bot.gd"
# The guardian's head: the duelling bot of the practice ground behind the same face
# every animal's mind shows to the era script.

const Duel := preload("res://scripts/brawl/brawl_bot.gd")
var duel := Duel.new()
var started := false

func setup(beast,giant,stage_,seed_:int) -> void:
	me=beast
	foe=giant
	stage=stage_
	home=me.at()
	target=home
	rng.seed=seed_
	calm=true

func hunting() -> bool:
	return not calm and me.alive() and foe.alive()

func step(dt:float) -> void:
	me.asleep=calm
	me.hunting=hunting()
	if not me.alive(): return
	if calm:
		me.intent.clear()
		if forced>0. and target.distance_to(me.at())>.2*me.h: me.intent.move=(target-me.at()).normalized()*.5
		forced=maxf(0.,forced-dt)
		return
	if not started:
		started=true
		duel.setup(me,foe,"equal",.5,rng.randi())
	anger=3.
	rest=maxf(0.,rest-dt)
	# Slower to act than a sparring partner: each blow is a tower falling.
	duel.skill=clampf(.40-.10*stage.tries,.1,.4)
	duel.step(dt)
	if rest>0. and me.state=="move" and foe.at().distance_to(me.at())<1.2*me.h:
		for b in me.intent.BUTTONS: me.intent.release(b)
