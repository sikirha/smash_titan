extends "res://scripts/medieval/town_pilot.gd"
# The pilot in Egypt: stands still while the overseer looks, snaps the chain, runs
# from the beam and from the circles.

var click := 0.

func _lesson(dt:float) -> void:
	var me=stage.hero
	match stage.lessons[stage.lesson].id:
		"eat":
			if stage.gazing>0.:
				me.intent.move=Vector2.ZERO
				return
			super._lesson(dt)
		"snap":
			click-=dt
			if click<=0.:
				click=.16
				me.intent.tap("punch")
		_: super._lesson(dt)

func _react(dt:float) -> bool:
	var me=stage.hero
	for b in stage.rivals:
		if b.kind=="sphinx" and b.state=="beam":
			# Round the sphinx, away from the light.
			_timers(dt)
			var from:Vector2=me.at()-Vector2(b.beam_at.x,b.beam_at.z)
			var round_:Vector2=(me.at()-b.at()).normalized().orthogonal()
			if round_.dot(from)<0.: round_=-round_
			me.intent.move=round_
			return true
	return super._react(dt)
