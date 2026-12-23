extends "res://scripts/brawl/brawler.gd"
# An animal in the brawl. It shares balance, falling, pins, grabs and climbing
# with the giants and differs only in shape and in what it can do: bite, charge,
# pounce, whip its tail, spit, snatch prey up in its jaws. A BeastBot picks the
# move by calling begin(); every big move is announced by a windup.

# stature: drawn height against the shared size law. long: [behind, ahead] of the
# middle, girth: half width, all in body heights. speed: [stroll, chase].
const KINDS := {
	"repenomamus":   {"stature":1.,"long":[.55,.75],"girth":.27,"speed":[.55,1.75],"turn":9.,"hp":62.,"upper":.52,"frail":2.6,"moves":["nip","charge"]},
	"compsognathus": {"stature":1.,"long":[.45,.55],"girth":.14,"speed":[.7,2.05],"turn":12.,"hp":34.,"upper":.52,"frail":5.,"moves":["nip"]},
	"raptor":        {"stature":1.,"long":[.50,.60],"girth":.16,"speed":[.6,1.95],"turn":9.,"hp":66.,"upper":.55,"frail":3.4,"moves":["bite","pounce"]},
	"dilophosaurus": {"stature":1.,"long":[.45,.55],"girth":.16,"speed":[.5,1.6],"turn":6.,"hp":92.,"upper":.58,"frail":2.4,"moves":["bite","spit","tail"]},
	"rex":           {"stature":1.,"long":[.45,.60],"girth":.19,"speed":[.42,1.45],"turn":4.6,"hp":150.,"upper":.64,"frail":1.6,"moves":["bite","chomp","charge","tail"]},
	"brachiosaurus": {"stature":1.47,"long":[.42,.42],"girth":.15,"speed":[.24,.40],"turn":2.2,"hp":150.,"upper":.60,"frail":1.,"moves":["tail"]},
}
const WINDUP := {"charge":.62,"pounce":.42,"spit":.5,"tail":.0}

var kind := "raptor"
var body := {}
var bite_low := 0.              # how far down the jaws have to go, for the drawing
var hunting := false            # runs instead of strolling
var planned := ""               # move after the windup
var fed := false                # carcass already given up its meat
var spat := 0.
var chew := 0.

func set_kind(name:String) -> void:
	kind=name
	body=KINDS[name]
	upper_share=body.upper
	max_hp=body.hp
	hp=max_hp
	frail=body.frail
	skills=[]

func height_for(m:float) -> float:
	return super.height_for(m)*float(body.get("stature",1.))

func radius() -> float:
	return body.girth*h

func ahead(k:float) -> Vector2:
	return at()+facing*k*h

func core(from:Vector2) -> Vector2:
	return Geometry2D.get_closest_point_to_segment(from,ahead(-body.long[0]*.5),ahead(body.long[1]*.5))

func feet() -> Array:
	return ["foot_l","foot_r","fore_l","fore_r"] if kind=="brachiosaurus" else ["foot_l","foot_r"]

# Animals keel over sideways: the body stays along its own axis.
func lying_side() -> Vector2:
	return fall_dir.orthogonal() if absf(fall_dir.dot(facing))>.95 else (fall_dir-facing*fall_dir.dot(facing)).normalized()

func lying_line() -> Array:
	var side:=lying_side()*.12*h
	return [ahead(-body.long[0])+side,ahead(body.long[1])+side]

func lying_spot() -> Vector2:
	return at()+lying_side()*.1*h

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
		"nip","bite","chomp","tail":
			enter("punch",move)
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
	bite_low=clampf(1.-high/(.8*h),0.,1.)

# --- moving -------------------------------------------------------------------------

func _move(_dt:float,own:float) -> void:
	var want:=intent.move.limit_length(1.)
	var top:float=body.speed[1] if hunting else body.speed[0]
	var goal:=Vector2.ZERO
	if want.length()>.05:
		turn_to(want.normalized(),body.turn*(1.4 if vel.length()<.3*h*tempo else 1.),own)
		# Legs push along the spine: slow down to turn, never glide sideways.
		goal=facing*want.length()*top*h*tempo*clampf(.25+.85*facing.dot(want.normalized()),.12,1.)
	elif intent.aim!=Vector3.ZERO and hunting: turn_to(aim_dir(),body.turn,own)
	if not climbers.is_empty(): goal*=.8
	vel=vel.move_toward(goal,(7. if goal.length()>vel.length() else 9.)*h*tempo*own)
	look=facing
	if press("brace") and not climbers.is_empty(): enter("shake")

func turn_to(dir:Vector2,rate:float,own:float) -> void:
	if dir.length_squared()<.0001: return
	if not climbers.is_empty(): rate*=.6
	facing=facing.rotated(clampf(facing.angle_to(dir),-rate*own,rate*own)).normalized()

func _punch(_dt:float,own:float) -> void:
	var d:=data()
	var foe=arena.aimed_at(self,facing,1.2)
	var step_in:=0.
	if t<d.hit and move_name!="tail":
		if foe!=null:
			turn_to((foe.at()-at()).normalized(),body.turn*.5,own)
			if arena.nearest_skin(self,foe).gap>.25*h: step_in=.9
	vel=vel.move_toward(facing*step_in*h*tempo,6.*h*tempo*own)
	look=facing
	if t>=d.hit and t<=d.until:
		if move_name=="chomp" and _snatch(d): return
		arena.sweep(self,d)
		if state!="punch": return
	if t>=d.end: enter("move")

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
			f.say("물렸다! WASD를 흔들어!","bad")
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
		prey.say("빠져나왔다!","good")
		enter("hurt")
		stun=.5
		unbalance(-facing*1.4)
		return
	if chew>.55 and not spent:
		spent=true
		prey.hurt_by(self,5.,facing)
	if chew>1.25: _throw(facing.rotated(.5*signf(sin(prey.position.x*7.))))

# --- moves of its own ------------------------------------------------------------------

func _own_state(_dt:float,own:float) -> void:
	match state:
		"windup":
			vel=vel.move_toward(-facing*.12*h*tempo if planned!="spit" else Vector2.ZERO,5.*h*tempo*own)
			turn_to(aim_dir(),body.turn*(.8 if t<WINDUP[planned]*.7 else .15),own)
			look=facing
			if t<WINDUP[planned]: return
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
			turn_to(aim_dir(),.45,own)
			look=facing
			arena.sweep(self,data())
			if state!="charge": return
			if not struck.is_empty() and t>.1:
				enter("hurt")
				stun=.35
				vel*=.45
			elif t>=data().until:
				enter("hurt")
				stun=.55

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
