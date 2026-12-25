extends "res://scripts/brawl/brawler.gd"
# An animal in the brawl. It shares balance, falling, pins, grabs and climbing
# with the giants and differs only in shape and in what it can do: bite, charge,
# pounce, whip its tail, spit, snatch prey up in its jaws. A BeastBot picks the
# move by calling begin(); every big move is announced by a windup.

# stature: drawn height against the shared size law. long: [behind, ahead] of the
# middle, girth: half width, all in body heights. speed: [stroll, chase].
const KINDS := {
	"repenomamus":   {"stature":1.,"long":[.55,.75],"girth":.27,"speed":[.55,1.75],"keen":0.85,"turn":9.,"hp":62.,"upper":.52,"frail":2.6,"moves":["nip","charge"]},
	"compsognathus": {"stature":1.,"long":[.45,.55],"girth":.14,"speed":[.7,2.05],"keen":0.92,"turn":12.,"hp":34.,"upper":.52,"frail":5.,"timid":true,"moves":["nip"]},
	"raptor":        {"stature":1.,"long":[.50,.60],"girth":.16,"speed":[.6,1.95],"keen":0.95,"turn":9.,"hp":80.,"upper":.55,"frail":3.4,"notice":{"pounce":.52},"moves":["bite","pounce"]},
	"dilophosaurus": {"stature":1.,"long":[.45,.55],"girth":.16,"speed":[.5,1.6],"keen":0.82,"turn":6.,"hp":120.,"upper":.58,"frail":2.4,"sturdy":.32,"moves":["bite","spit","tail"]},
	"rex":           {"stature":1.,"long":[.45,.60],"girth":.19,"speed":[.42,1.45],"keen":0.85,"turn":4.6,"hp":240.,"upper":.64,"frail":1.6,"sturdy":.20,"rams":true,"steer":.32,"run_on":1.55,"skid":.75,"moves":["bite","chomp","charge","tail"]},
	"brachiosaurus": {"stature":1.47,"long":[.42,.42],"girth":.15,"speed":[.24,.40],"keen":0.8,"turn":2.2,"hp":420.,"upper":.60,"frail":1.,"huge":true,"moves":["tail"]},
}
const Tussle := preload("res://scripts/brawl/tussle.gd")
const WINDUP := {"charge":.62,"pounce":.42,"spit":.5,"tail":.0}

var kind := "raptor"
var body := {}
var bite_low := 0.              # how far down the jaws have to go, for the drawing
var hunting := false            # runs instead of strolling
var planned := ""               # move after the windup
var fed := false                # carcass already given up its meat
const HASTE := 2.0
var prey_speed := 0.
var spat := 0.
var chew := 0.
var bite_at := Vector3.ZERO     # where the jaws are going
var tail_side := 1.             # which way the tail whips
var turn_rate := 0.             # radians per own second, smoothed
var flat := false               # trodden into the ground
var tussle = null               # fights back while someone kneels on it (Tussle)
var pin_lost := 0.              # health lost to fists on the ground lately (body.sturdy)
var pin_at := -99.
var kept := 0.                  # health share other animals cannot take: that one is the giant's
var slain := false              # finished by another animal
var spur := 1.                  # runs this much faster or slower than its kind
var roused := -9.               # just threw somebody off: not pinned again before this time
var run_data := {}
var dazed := false              # stunned by its own charge: wide open

# Every kind of this era.
func kinds() -> Dictionary:
	return KINDS

func set_kind(name:String) -> void:
	kind=name
	body=kinds()[name]
	upper_share=body.upper
	max_hp=body.hp
	hp=max_hp
	frail=body.frail
	skills=[]
	own_scale=true
	tussle=Tussle.new(self) if not body.get("light",false) and not body.get("huge",false) else null

func tick(dt:float) -> void:
	var before:=facing
	if dazed and state!="hurt": dazed=false
	super.tick(dt)
	if state=="charge" and rams(): _butt()
	if tussle!=null and pinned_by!=null and freeze<=0.: tussle.tick(dt)
	if freeze>0. or dt<=0.: return
	turn_rate=lerpf(turn_rate,before.angle_to(facing)/(dt*tempo),1.-exp(-8.*dt))
	trip_load=maxf(0.,trip_load-.10*dt*tempo)

func height_for(m:float) -> float:
	return super.height_for(m)*float(body.get("stature",1.))

func radius() -> float:
	return body.girth*h

func ahead(k:float) -> Vector2:
	return at()+facing*k*h

func core(from:Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(from,ahead(-body.long[0]*.5),ahead(body.long[1]*.5))

func feet() -> Array:
	return ["foot_l","foot_r","fore_l","fore_r"] if body.get("four",body.get("huge",false)) else ["foot_l","foot_r"]

# Animals keel over sideways: the body stays along its own axis.
func lying_side() -> Vector2:
	return fall_dir.orthogonal() if absf(fall_dir.dot(facing))>.95 else (fall_dir-facing*fall_dir.dot(facing)).normalized()

func lying_line() -> Array:
	var side:=lying_side()*.12*h
	return [ahead(-body.long[0])+side,ahead(body.long[1])+side]

func lying_spot() -> Vector2:
	return at()+lying_side()*.1*h

func seat() -> Dictionary:
	# Astride the flank, just behind the shoulder, fists on the neck.
	return {"at":at()+lying_side()*.12*h+facing*.05*h,"dir":facing,"high":girth_up(),"mark":rig.point("neck")}

func girth_up() -> float:
	return body.girth*h*.8

# It gets loose by what it does (Tussle), hardly by waiting.
func pin_strain(own:float,share:float,shook:bool) -> float:
	return own*.05 if tussle!=null and pinned_by.state=="mount" else super.pin_strain(own,share,shook)

# Health the fists may still take while it lies there: a tyrannosaur is not beaten in one go.
func pin_room() -> float:
	if not body.has("sturdy"): return INF
	if arena.clock-pin_at>9.: pin_lost=0.
	return body.sturdy*max_hp-pin_lost

func spend_pin(who,harm:float,extra:float) -> void:
	var amount:=minf(harm,pin_room()+extra*max_hp)
	if amount>0.:
		pin_lost+=amount
		pin_at=arena.clock
		hurt_by(who,amount,Vector2.ZERO)
	if extra>0. and body.has("sturdy") and alive():
		# Two fists on the skull end it for now: it comes to and gets up.
		roused=arena.clock+4.
		down_left=.9

func break_out() -> void:
	limp=0.
	if tussle!=null and pinned_by!=null: tussle.throw_off(facing.orthogonal()*(1. if tussle.rng.randf()<.5 else -1.))

# Even a lighter giant keeps an animal on its side for a few blows.
func stays_pinned(share:float) -> bool:
	return share>=.22

func hp_cap() -> float:
	return max_hp

# Flesh belongs to the giant; animals only bleed.
func gain(_weight:float) -> void:
	pass

func _escape_burst(_amount:float) -> void:
	pass

# How fast it goes, as a share of its chase.
func stride_share() -> float:
	return vel.length()/(h*tempo*chase_pace())

# At full chase it is a little slower than its prey at full run (`prey_speed`, m/s):
# whoever keeps running gets away, whoever starts late is caught.
func chase_pace() -> float:
	var natural:float=body.speed[1]
	var fast:=natural*HASTE
	if prey_speed>0.: fast=clampf(float(body.keen)*prey_speed/(h*tempo),.5*natural,fast)
	return fast*spur

func zeal() -> float:
	return minf(1.3,pace()/maxf(.1,swift()*RUN))

func _is_beast(who) -> bool:
	return who!=null and is_instance_valid(who) and who!=self and who.has_method("guards")

# Teeth and falls among animals never take what the giant has come for.
func spared_by(who) -> bool:
	return kept>0. and _is_beast(who)

func hurt_by(by,amount:float,dir:Vector2) -> void:
	var other:bool=_is_beast(by) or by==null and arena.clock-hit_at<3. and _is_beast(hit_by)
	if other and kept>0.:
		amount=minf(amount,hp-kept*max_hp)
		if amount<=0.: return
	super.hurt_by(by,amount,dir)
	if other and hp<=0.: slain=true

func tangle(amount:float) -> void:
	trip_load+=amount/(1.+.5*trips)

# Jaws and claws keep hands off from the front. Openings: after a bite, off balance,
# or from the side and behind.
func guards(who) -> bool:
	if dazed or body.get("huge",false) or mass<.7*who.mass or h>1.9*who.h: return false
	if not (state in ["move","brace","windup","charge","punch"]) or state=="punch" and t>data().until: return false
	if tilt.length()>.35 or tugged_by!=null: return false
	return facing.dot((who.at()-at()).normalized())>.60

func swat(who) -> void:
	var away:Vector2=(who.at()-at()).normalized()
	who.lift=maxf(0.,who.position.y-arena.ground(who.position))
	who.enter("hurt")
	who.stun=.38
	who.vel=away*1.7*who.h*who.tempo
	who.unbalance(away*1.2)
	who.take_blow("chest",away,.7,who.chest_point())
	who.hurt_by(self,2.,away)
	who.say("정면은 막힌다! 옆이나 뒤로","bad")
	arena.note("block",who)

# Caught by the tail it hangs or flies nose outward.
func place_in_hands() -> void:
	var by=holder
	if by!=null and by.state!="finish" and by.hold_kind=="head" and by.rig!=null and not by.light_load() and by.spin<=0.:
		# The skull stays between the two hands, the body hangs on behind it.
		var skull:Vector3=rig.point("head")-position
		var long_:float=clampf(Vector2(skull.x,skull.z).length(),.2*h,1.1*h)
		position=by.position+dir3(by.facing)*(.32*by.h+long_)
		position.y=arena.ground(position)
		facing=-by.facing
		look=facing
		return
	if by==null or by.rig==null or by.state=="finish" or by.has_method("jaw_spot") or by.spin<=0. and by.hold_kind!="tail" and not by.light_load():
		super.place_in_hands()
		return
	# The part that was taken stays in the hands, the rest of the body swings around it.
	var part:=held_part()
	var hands:Vector3=by.rig.point("hand_r")
	if by.spin>0.:
		var out:float=.30*by.h if part!="body" else .16*by.h+1.1*girth_up()
		hands=by.position+dir3(by.facing)*out+Vector3.UP*lerpf(.30,.60,smoothstep(0.,.5,by.spin))*by.h
	match part:
		"tail": facing=by.facing
		"head": facing=-by.facing
		_: facing=by.facing.orthogonal()
	look=facing
	position=hands-rig.hold_off[part].rotated(Vector3.UP,atan2(facing.x,facing.y))*h
	# Feet above the ground; the hands follow the body up.
	if by.spin>0.: position.y=maxf(position.y,by.position.y+{"tail":.03,"head":.07,"body":.12}[part]*h)

# What the holder has in its hands: "tail", "head" (or neck), or "body".
func held_part() -> String:
	if holder.hold_kind in ["tail","head"]: return holder.hold_kind
	return "head" if holder.hold_kind=="front" and holder.light_load() else "body"

# It leaves the hands lying the way it was swung.
func become_thrown(by,speed:Vector2,up:float,charge:float) -> void:
	var before:=facing
	super.become_thrown(by,speed,up,charge)
	facing=before

func jaw_spot() -> Vector3:
	return rig.point("jaw")

func head_ground() -> Vector2:
	var p:Vector3=head_point()
	return Vector2(p.x,p.z)

func busy() -> bool:
	return not (state in ["move","brace"])

func begin(move:String) -> void:
	if state!="move": return
	facing=facing.normalized()
	match move:
		"nip","bite","chomp","tail","toss","swipe":
			enter("punch",move)
			var foe=arena.aimed_at(self,-facing if move=="tail" else facing,2.)
			if move=="tail" and foe!=null: tail_side=1. if facing.cross(foe.at()-at())>0. else -1.
			_aim_low()
			arena.note("swing",self)
		"stomp": enter("stomp","stomp")
		"slam": enter("slam","slam")
		_:
			planned=move
			enter("windup",move)
			arena.note("growl",self)

func _aim_low() -> void:
	# Jaws travel to the height of whatever is being bitten.
	var foe=arena.aimed_at(self,facing,2.)
	var high:float=foe.chest_point().y-position.y if foe!=null else .4*h
	bite_at=foe.chest_point() if foe!=null else position+dir3(facing)*(body.long[1]+.3)*h+Vector3.UP*.4*h
	bite_low=clampf(1.-high/(.8*h),0.,1.)

# --- moving -------------------------------------------------------------------------

func _move(_dt:float,own:float) -> void:
	var want:=intent.move.limit_length(1.)
	var top:float=chase_pace() if hunting else body.speed[0]
	var goal:=Vector2.ZERO
	if want.length()>.05:
		turn_to(want.normalized(),body.turn*(1.4 if vel.length()<.3*h*tempo else 1.),own)
		# Legs push along the spine: slow down to turn, never glide sideways.
		goal=facing*want.length()*top*h*tempo*clampf(.25+.85*facing.dot(want.normalized()),.12,1.)
	elif intent.aim!=Vector3.ZERO and hunting: turn_to(aim_dir(),body.turn,own)
	if not climbers.is_empty(): goal*=.8
	if tugged_by!=null: goal*=1./(1.+tugged_by.mass/mass*(1.1 if tugged_by.braced_tug() else .35))
	vel=vel.move_toward(goal,(7. if goal.length()>vel.length() else 9.)*h*tempo*own)
	look=facing
	if press("brace") and not climbers.is_empty(): enter("shake")

func turn_to(dir:Vector2,rate:float,own:float) -> void:
	if dir.length_squared()<.0001: return
	if not climbers.is_empty(): rate*=.6
	if tugged_by!=null: rate*=.65/(1.+tugged_by.mass/mass*(2. if tugged_by.braced_tug() else 1.))
	facing=facing.rotated(clampf(facing.angle_to(dir),-rate*own,rate*own)).normalized()

func _punch(_dt:float,own:float) -> void:
	var d:=data()
	var foe=arena.aimed_at(self,facing,1.2)
	var step_in:=0.
	if t<d.hit and move_name!="tail":
		if foe!=null:
			turn_to((foe.at()-at()).normalized(),body.turn*.5,own)
			if arena.nearest_skin(self,foe).gap>.25*h: step_in=.9
			# The bite is aimed until the jaws are on their way; then it can be dodged.
			if t<d.hit*.75: bite_at=foe.chest_point()
	vel=vel.move_toward(facing*step_in*h*tempo,6.*h*tempo*own)
	look=facing
	if t>=d.hit and t<=d.until:
		if move_name=="chomp" and _snatch(d): return
		arena.sweep(self,d)
		if state!="punch": return
	# Big jaws that closed on nothing take a moment to come back up.
	if t>=d.end+(.24 if arena.full and struck.is_empty() and move_name in ["bite","chomp"] else 0.): enter("move")

# Big jaws lift small prey off the ground, worry it and toss it.
func _snatch(d:Dictionary) -> bool:
	if carry!=null or spent: return false
	for f in arena.foes(self):
		if f.h>h*1.1 or not f.on_feet() or f.bracing(): continue
		var skin:Dictionary=arena.nearest_skin(self,f)
		if skin.gap>d.reach*.8*h or absf(facing.angle_to(f.at()-at()))>.7: continue
		take(f)
		chew=0.
		f.hurt_by(self,6.*clampf(arena.strength(self,f,"upper"),.5,1.4),facing)
		if carry==f:
			if f.team==0: f.say("물렸다! WASD를 흔들어!","bad")
			arena.note("bite",self)
			return true
	return false

func light_load() -> bool:
	return false

func _hold(_dt:float,own:float) -> void:
	var prey=carry
	if prey==null or not is_instance_valid(prey) or prey.holder!=self:
		carry=null
		enter("move")
		return
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	chew+=own
	grip-=own*.16
	if grip<=0.:
		_drop()
		if prey.team==0: prey.say("빠져나왔다!","good")
		enter("hurt")
		stun=.5
		unbalance(-facing*1.4)
		return
	if chew>.55 and not spent:
		spent=true
		prey.hurt_by(self,5.,facing)
	if chew>1.25: _throw(facing.rotated(.5*signf(sin(prey.position.x*7.))))

# --- running into things ----------------------------------------------------------------

# A long run stays dangerous to its last step.
func data() -> Dictionary:
	var d:Dictionary=super.data()
	if state!="charge" or not body.has("run_on"): return d
	if run_data.is_empty(): run_data=d.merged({"until":body.run_on,"end":body.run_on+.25},true)
	return run_data

# Runs with the head down and pays for what it runs into.
func rams() -> bool:
	return body.get("rams",false)

# The skull arrives long before the middle of the body does.
func _butt() -> void:
	if not arena.world.has_method("near"): return
	var nose:Vector2=ahead(body.long[1]*.88)
	for thing in arena.world.near(nose,2.6):
		if thing.down or thing.fall>=0. or thing.soft or h>thing.tough*1.9 or h>7.: continue
		var off:Vector2=arena.world.offset(thing,nose)
		if off.length()>thing.r+.06*h or facing.dot(-off)<0.: continue
		var broke:bool=arena.world.hurt(thing,1.1*pow(h/thing.tough,2.),facing,self)
		crashed(thing,broke)
		return

# The world stopped a charge (Forest.collide). broke: the thing gave way.
func crashed(thing:Dictionary,broke:bool) -> void:
	if state!="charge" or not rams(): return
	if thing.tough<.42*h: return
	daze(1.3 if broke else 2.3)
	hurt_by(null,(7. if broke else 13.),-facing)
	arena.note("heavy",self,1.3,position+dir3(facing)*body.long[1]*h+Vector3.UP*.4*h)
	say("머리를 박았다! 지금이다","good")

func daze(time:float) -> void:
	enter("hurt")
	stun=time
	dazed=true
	vel*=-.12

# --- moves of its own ------------------------------------------------------------------

# Seconds a big move is announced.
func notice() -> float:
	return body.get("notice",{}).get(planned,WINDUP.get(planned,.5))

func _own_state(_dt:float,own:float) -> void:
	match state:
		"windup":
			vel=vel.move_toward(-facing*.12*h*tempo if planned!="spit" else Vector2.ZERO,5.*h*tempo*own)
			turn_to(aim_dir(),body.turn*(.8 if t<notice()*.7 else .15),own)
			look=facing
			if t<notice(): return
			match planned:
				"charge":
					enter("charge","charge")
					arena.note("whoosh",self)
				"pounce":
					enter("dive","pounce")
					vel=facing*2.7*h*tempo
					lift_vel=1.75*h*tempo
					arena.note("whoosh",self)
				"spit":
					enter("cast","spit")
		"charge":
			vel=vel.move_toward(facing*2.75*h*tempo,11.*h*tempo*own)
			# It cannot steer once it is moving: step aside or stand firm.
			turn_to(aim_dir(),body.get("steer",.45),own)
			look=facing
			arena.sweep(self,data())
			if state!="charge": return
			if not struck.is_empty() and t>.1:
				enter("hurt")
				stun=.35
				vel*=.45
			elif t>=body.get("run_on",data().until):
				enter("hurt")
				stun=body.get("skid",.55)

func _dive(_dt:float,_own:float) -> void:
	var d:=data()
	if t>=d.hit: arena.sweep(self,d)
	if state!="dive": return
	if t>.12 and grounded():
		enter("hurt")
		stun=.55 if struck.is_empty() else .25
		vel*=.3

func _cast(_dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	look=facing
	if move_name=="spit" and t>.08 and not spent:
		spent=true
		arena.note("spit",self)
		arena.world.spit(self,intent.aim)
	if t>=.55: enter("move")

func start_trample(prey) -> void:
	super.start_trample(prey)

func rise_time() -> float:
	return .85
