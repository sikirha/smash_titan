extends "res://scripts/jurassic/beast.gd"
# Ice Age animals and people. On top of what every beast can do:
#   cling     a smilodon that lands on someone stays there and takes flesh off
#   steer/run_on/skid   a woolly rhino runs far, cannot turn and pays for a miss;
#             solid things in its way stun it (crashed)
#   wrestle   an elasmotherium's head can be caught in mid charge by someone of
#             about its size: a contest of strength, and the loser goes over
#   light     people: picked up whole, never climbed or hauled by a tail

# Weights and heights are those of the real animals; stature is what lies between
# them and the size law of the giant.
const ICE := {
	"wolf":     {"stature":1.79,"long":[.62,.80],"girth":.15,"speed":[.7,2.1],"keen":.93,"turn":10.,"hp":52.,"upper":.52,"frail":3.6,"timid":true,"four":true,"notice":{"pounce":.46},"moves":["bite","pounce"]},
	"smilodon": {"stature":1.22,"long":[.58,.76],"girth":.18,"speed":[.5,1.9],"keen":.93,"turn":8.,"hp":130.,"upper":.60,"frail":2.6,"four":true,"cling":true,"notice":{"pounce":.55},"moves":["bite","swipe","pounce"]},
	"bear":     {"stature":1.10,"long":[.55,.75],"girth":.24,"speed":[.4,1.5],"keen":.84,"turn":5.5,"hp":150.,"upper":.58,"frail":2.,"four":true,"moves":["bite","swipe"]},
	"rhino":    {"stature":.87,"long":[.62,1.00],"girth":.25,"speed":[.35,1.5],"keen":.86,"turn":3.6,"hp":190.,"upper":.60,"frail":1.7,"four":true,"steer":.12,"run_on":2.1,"skid":1.1,"notice":{"charge":.80},"moves":["toss","charge"]},
	"elasmotherium":{"stature":.92,"long":[.55,.95],"girth":.23,"speed":[.35,1.6],"keen":.88,"turn":4.,"hp":240.,"upper":.60,"frail":1.5,"four":true,"steer":.30,"run_on":1.6,"skid":.9,"wrestle":true,"notice":{"charge":1.05},"moves":["toss","charge"]},
	"mammoth":  {"stature":1.13,"long":[.40,.62],"girth":.20,"speed":[.30,1.1],"keen":.80,"turn":2.6,"hp":400.,"upper":.60,"frail":1.,"four":true,"steer":.25,"run_on":1.5,"skid":.8,"notice":{"charge":.90},"moves":["swipe","toss","charge"]},
	"hunter":   {"stature":3.02,"long":[.10,.10],"girth":.13,"speed":[.6,1.9],"keen":.80,"turn":10.,"hp":34.,"upper":.5,"frail":4.,"light":true,"timid":true,"notice":{"spear":.60,"fire":.75},"moves":["spear"]},
	"archer":   {"stature":3.02,"long":[.10,.10],"girth":.13,"speed":[.6,1.9],"keen":.80,"turn":10.,"hp":30.,"upper":.5,"frail":4.,"light":true,"timid":true,"notice":{"spear":.60,"fire":.85},"moves":["fire"]},
	"shaman":   {"stature":3.02,"long":[.10,.10],"girth":.13,"speed":[.5,1.6],"keen":.78,"turn":10.,"hp":30.,"upper":.5,"frail":4.,"light":true,"moves":["drum"]},
}
const PEOPLE := ["hunter","archer","shaman"]
const RAMS := ["rhino","elasmotherium","mammoth"]
const EVEN := .74               # this share of its height and it can be wrestled

var run_data := {}
var bled := 0.                  # time between two bites of a clinging cat
var dazed := false              # stunned by its own charge: wide open
var drumming := 0.

func kinds() -> Dictionary:
	return ICE

func person() -> bool:
	return kind in PEOPLE

# Runs with the head down and pays for what it runs into.
# A long run stays dangerous to its last step.
func data() -> Dictionary:
	var d:Dictionary=super.data()
	if state!="charge" or not body.has("run_on"): return d
	if run_data.is_empty(): run_data=d.merged({"until":body.run_on,"end":body.run_on+.25},true)
	return run_data

func rams() -> bool:
	return kind in RAMS

func guards(who) -> bool:
	if person() or dazed: return false
	return super.guards(who)

func swat(who) -> void:
	super.swat(who)

func tick(dt:float) -> void:
	if dazed and state!="hurt": dazed=false
	super.tick(dt)
	if state=="charge" and rams(): _butt()

# --- a cat on the back ------------------------------------------------------------------

func _dive(dt:float,own:float) -> void:
	if body.get("cling",false) and t>data().hit:
		for f in arena.foes(self):
			if not f.on_feet() or f.bracing() or f.climb_on!=null or f.h<.45*h or not f.climbers.is_empty(): continue
			# Measured from the nose: the claws are in before the head bumps.
			if arena.nearest_skin(self,f).gap-body.long[1]*.5*h>.60*h or f.lift>.5*f.h: continue
			var side:=1. if f.facing.cross(at()-f.at())>0. else -1.
			arena.note("bite",self)
			f.hurt_by(self,5.,facing)
			f.unbalance(facing*1.3)
			attach(f,side,.62,.9*side)
			f.say("매달렸다! Q로 털어내기","bad")
			return
	super._dive(dt,own)

func _climb(dt:float,own:float) -> void:
	super._climb(dt,own)

# --- running into things ----------------------------------------------------------------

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

# --- a contest of strength -----------------------------------------------------------------

func wrestles(who) -> bool:
	return body.get("wrestle",false) and alive() and not who.lying()

func even_with(who) -> bool:
	return who.h>=EVEN*h

# Hands on the head of a charging animal. True when that settled the charge.
func head_taken(who) -> bool:
	if state!="charge" or not wrestles(who): return false
	var to:Vector2=who.at()-at()
	if facing.dot(to.normalized())<.75 or who.facing.dot(-facing)<.3: return false
	var gap:float=to.length()-body.long[1]*h-.12*who.h
	if gap>.62*who.h+.10*vel.length(): return false
	if not even_with(who):
		who.say("너무 작다! 튕겨 나갔다","bad")
		return false
	who.lift=0.
	who.lift_vel=0.
	who.tilt=Vector2.ZERO
	who.tilt_vel=Vector2.ZERO
	start_lock(who)
	who.say("머리를 잡았다! 밀어붙여!","good")
	return true

func _lock(dt:float,own:float) -> void:
	var foe=lock_with
	super._lock(dt,own)
	if state!="lock" or foe==null: return
	# Head to chest: the giant is kept at the end of the skull, not inside it.
	var out:Vector2=(foe.at()-at()).normalized()
	var want:Vector2=at()+out*(body.long[1]*.90*h+.20*foe.h)
	var step:Vector2=(want-foe.at())*(1.-exp(-14.*own))
	foe.position.x+=step.x
	foe.position.z+=step.y

func grip_spot(right:bool) -> Vector3:
	return rig.grip(right)

func outmuscled(who,toward:Vector2) -> void:
	tilt=Vector2.ZERO
	hurt_by(who,24.,toward)
	if state in ["fall","down","ko"]: return
	var side:Vector2=toward.orthogonal()*(1. if toward.cross(who.aim_dir())>0. else -1.)
	start_fall((side+toward*.3).normalized())
	say("뿔을 비틀어 넘어뜨렸다!","good")
	arena.note("heavy",self,1.5)

func overran(who) -> void:
	who.hurt_by(self,9.,facing)
	if not who.alive(): return
	who.become_thrown(self,facing*2.2*who.h*who.tempo,1.5*who.h*who.tempo,.3)
	who.say("힘에서 밀렸다!","bad")

# --- people ---------------------------------------------------------------------------------

func lying_line() -> Array:
	if not person(): return super.lying_line()
	return [at(),at()+fall_dir*h*.95]

func lying_side() -> Vector2:
	return super.lying_side() if not person() else fall_dir

func seat() -> Dictionary:
	if not person(): return super.seat()
	return {"at":at()+fall_dir*.6*h,"dir":fall_dir,"high":0.,"mark":head_point()}

func place_in_hands() -> void:
	if not person():
		super.place_in_hands()
		return
	var by=holder
	if by==null: return
	var hand:Vector3=by.rig.point("hand_r") if by.rig!=null else by.chest_point()
	position=hand-Vector3.UP*.55*h
	if by.spin>0.: position=by.position+dir3(by.facing)*.30*by.h+Vector3.UP*(lerpf(.30,.60,smoothstep(0.,.5,by.spin))*by.h-.5*h)
	facing=-by.facing
	look=facing

func _own_state(dt:float,own:float) -> void:
	if state=="windup" and planned in ["spear","fire"]:
		vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
		turn_to(aim_dir(),body.turn,own)
		look=facing
		if t>=notice():
			var how:=planned
			enter("cast",how)
			arena.world.shoot(self,intent.aim,how=="fire")
			arena.note("swing",self)
		return
	if state=="drum":
		vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
		look=facing
		drumming+=dt
		if t>=2.4: enter("move")
		return
	super._own_state(dt,own)

func begin(move:String) -> void:
	if move=="drum":
		if state=="move": enter("drum","drum")
		return
	super.begin(move)
	if move=="swipe" and rig!=null and "paw" in rig:
		var foe=arena.aimed_at(self,facing,2.)
		rig.paw=1. if foe==null or facing.cross(foe.at()-at())>0. else -1.
