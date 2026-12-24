extends "res://scripts/medieval/soldier.gd"
# Whoever fights for the Pharaoh, short of the gods: overseers and spearmen, chariots,
# the giant scorpion, the cobra Apophis and the sphinx. On top of what a soldier does:
#   sting   a marked spot; a miss leaves the sting stuck in the sand, wide open
#   cobra   too long to hold: caught by the tail it is swung whole (egypt_match.gd)
#   sphinx  hide of stone while the gem on its brow is sound (`gem`)

const SANDS := {
	"guard":   {"stature":1.40,"long":[.10,.16],"girth":.14,"speed":[.6,1.8],"keen":.80,"turn":8.,"hp":84.,"upper":.52,"frail":3.,"light":true,"notice":{"thrust":.42,"spear":.60},"moves":["thrust","spear"]},
	"overseer":{"stature":1.34,"long":[.10,.16],"girth":.15,"speed":[.6,1.9],"keen":.84,"turn":9.,"hp":125.,"upper":.55,"frail":2.4,"light":true,"notice":{"thrust":.40},"moves":["thrust"]},
	"chariot": {"stature":.79,"long":[.95,.80],"girth":.24,"speed":[.5,2.2],"keen":.96,"turn":3.,"hp":140.,"upper":.60,"frail":2.,"four":true,"steer":.30,"run_on":1.9,"skid":.55,"notice":{"charge":.75,"fire":.65},"moves":["charge","fire"]},
	"scorpion":{"stature":.79,"long":[.55,.62],"girth":.30,"speed":[.45,1.7],"keen":.84,"turn":5.,"hp":190.,"upper":.52,"frail":1.7,"four":true,"notice":{"sting":.85,"charge":.65},"moves":["swipe","bite","sting","charge"]},
	"cobra":   {"stature":1.03,"long":[.50,.22],"girth":.15,"speed":[.45,1.6],"keen":.84,"turn":5.,"hp":230.,"upper":.60,"frail":1.6,"steer":.6,"run_on":1.2,"skid":.7,"notice":{"spit":.60,"charge":.80},"moves":["bite","spit","tail","charge"]},
	"sphinx":  {"stature":1.16,"long":[.62,.52],"girth":.20,"speed":[.28,1.0],"keen":.72,"turn":2.6,"hp":330.,"upper":.60,"frail":1.,"four":true,"steer":.28,"run_on":1.5,"skid":1.0,"notice":{"charge":.95,"beam":.95,"sand":.70},"moves":["swipe","charge","slam","beam","sand"]},
}
const STING := .30              # radius of the marked spot, in own heights
const GEM := 46.                # what the gem on the brow stands

var sting_at := Vector3.ZERO    # where the sting comes down
var stuck := false
var called := 0                 # pillars of sand risen in this spell
var beam_at := Vector3.ZERO     # where the light from the gem meets the ground
var beam_burn := 0.
var asleep := false             # still a statue
var gem := GEM
var merged := false

func kinds() -> Dictionary:
	return SANDS

func set_kind(name:String) -> void:
	super.set_kind(name)
	if name=="sphinx": asleep=true

func person() -> bool:
	return kind in ["guard","overseer"]

func rams() -> bool:
	return kind in ["chariot","sphinx"]

func guards(who) -> bool:
	if stuck or asleep or kind in ["chariot"] and state=="hurt": return false
	return super.guards(who)

func tick(dt:float) -> void:
	if asleep: grace=maxf(grace,.3)
	if state!="hurt": stuck=false
	super.tick(dt)

func begin(move:String) -> void:
	super.begin(move)
	if state!="windup": return
	match move:
		"sting":
			sting_at=Vector3(intent.aim.x,0,intent.aim.z)
			var out:=Vector2(sting_at.x,sting_at.z)-at()
			if out.length()>1.15*h: sting_at=position+dir3(out.normalized())*1.15*h
			var time:=(notice()+.10)/tempo
			arena.stomp_marks.append({"at":sting_at,"r":STING*h,"left":time,"total":time})
		"beam":
			beam_at=position+dir3(facing.rotated(.75*(1. if randf()<.5 else -1.)))*1.2*h

func _own_state(dt:float,own:float) -> void:
	if state=="windup" and planned in ["sting","beam","sand"]:
		vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
		turn_to(aim_dir(),body.turn*(.5 if t<notice()*.5 else .0),own)
		look=facing
		if t>=notice():
			called=0
			enter(planned)
			if state=="beam": arena.note("laser",self,1.,head_point())
		return
	match state:
		"sting":
			vel=Vector2.ZERO
			if t>=.10 and not spent:
				spent=true
				_stab()
				return
			if t>=.55: enter("move")
		"sand":
			vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
			if t>=.30*called and called<(5 if merged else 4):
				called+=1
				var foe=arena.world.stage.hero
				var ahead_:Vector2=foe.at()+foe.vel*(.55 if called%2 else .2)
				arena.world.call_pillar(ahead_,.17*h,1.0,8.)
			if t>=1.9: enter("move")
		"beam": _beam(dt,own)
		_: super._own_state(dt,own)

func _stab() -> void:
	arena.note("stomp",self,1.,sting_at)
	arena.world.dust(sting_at+Vector3.UP*.1*h,.28*h)
	arena.world.smash(sting_at,.2*h,1.,facing,self)
	for f in arena.foes(self):
		var off:Vector2=f.at()-Vector2(sting_at.x,sting_at.z)
		if off.length()>STING*h+f.radius()*.3 or f.lift>.5*f.h or f.state in ["held","ko"]: continue
		var dir:Vector2=off.normalized() if off.length()>.02*h else facing
		if f.bracing():
			f.say("막았다!","good")
			arena.note("block",f)
			f.unbalance(dir*1.2)
			continue
		f.take_blow("chest",dir,1.1,f.chest_point())
		f.hurt_by(self,13.,dir)
		f.unbalance(dir*2.8)
		f.dizzy=4.
		f.say("독이 퍼진다! 똑바로 걷기 어렵다","bad")
		return
	# Nothing there: the sting is in the sand and stays there for a while.
	daze(2.4)
	stuck=true
	say("독침이 모래에 박혔다! 지금이다","good")

func _beam(dt:float,own:float) -> void:
	vel=vel.move_toward(Vector2.ZERO,6.*h*tempo*own)
	var foe=arena.world.stage.hero
	var to:Vector3=foe.position-beam_at
	to.y=0.
	# The light creeps after the giant a little slower than it can run.
	var speed:float=(.78 if merged else .66)*foe.top_speed()
	if to.length()>.05: beam_at+=to.normalized()*minf(to.length(),speed*dt)
	turn_to((Vector2(beam_at.x,beam_at.z)-at()).normalized(),body.turn*.6,own)
	look=facing
	arena.world.scorch(beam_at,.10*h,dt)
	beam_burn-=dt
	if beam_burn<=0. and foe.alive() and Vector2(beam_at.x,beam_at.z).distance_to(foe.at())<.09*h+foe.radius() and foe.lift<foe.h*.6:
		beam_burn=.22
		var soft:=.3 if foe.bracing() else 1.
		foe.hurt_by(self,4.2*soft,facing)
		foe.unbalance(facing*.7*soft)
		foe.take_blow("chest",facing,.4*soft,foe.chest_point())
		if soft<1.: arena.note("block",foe,.5)
	if t>=(1.9 if merged else 1.5): enter("move")

# --- the cobra's length -----------------------------------------------------------------

func swung() -> bool:
	return kind=="cobra" and state=="held" and holder!=null and holder.hold_kind=="tail"

# From the hands to the head when swung.
func reach_out() -> float:
	return 2.25*h

func place_in_hands() -> void:
	if not swung():
		super.place_in_hands()
		return
	var by=holder
	var rise_:=smoothstep(0.,.5,by.spin)
	position=by.position+dir3(by.facing)*(.35*by.h+1.55*h)+Vector3.UP*lerpf(.0,.42,rise_)*by.h
	facing=by.facing
	look=facing

func lying_line() -> Array:
	return [at(),at()+fall_dir*.95*h] if kind=="cobra" else super.lying_line()

func lying_side() -> Vector2:
	return fall_dir if kind=="cobra" else super.lying_side()

func seat() -> Dictionary:
	if kind!="cobra": return super.seat()
	return {"at":at()+fall_dir*.6*h,"dir":fall_dir,"high":girth_up(),"mark":head_point()}

func girth_up() -> float:
	return .10*h if kind in ["cobra","scorpion"] else super.girth_up()

# --- the gem -------------------------------------------------------------------------------

func hurt_by(by,amount:float,dir:Vector2) -> void:
	if kind!="sphinx" or gem<=0. or amount>=900.:
		super.hurt_by(by,amount,dir)
		return
	if asleep or grace>0.: return
	var head:bool=by!=null and (by.climb_on==self and by.climb_zone()=="head" or by.climb_on==null and String(blow.get("part",""))=="head")
	if head: _crack(amount*1.7)
	super.hurt_by(by,amount*(.45 if head else .32),dir)

# A stone thrown at it: aimed well enough to hit the brow, whatever else it hits.
func battered(amount:float,dir:Vector2) -> void:
	if asleep or grace>0. or not alive(): return
	take_blow("head",dir,1.,head_point())
	if kind=="sphinx" and gem>0.:
		_crack(amount*1.1)
		super.hurt_by(arena.world.stage.hero,amount*.5,dir)
	else: hurt_by(arena.world.stage.hero,amount*1.4,dir)
	unbalance(dir*1.2)

func _crack(amount:float) -> void:
	gem-=amount
	arena.world.chips(rig.point("gem"),.03*h,Color("#46e0ff"),5,Vector2.ZERO)
	if gem>0.:
		say("이마 보석에 금이 갔다!","hit")
		return
	gem=0.
	say("보석이 깨졌다!","hit")
	arena.world.chips(rig.point("gem"),.05*h,Color("#46e0ff"),24,facing)
	daze(3.4)
	arena.world.stage.plate_off("gem")

# The Pharaoh climbs into the stone: taller, whole again, and in a hurry.
func merge() -> void:
	merged=true
	gem=GEM*1.15
	hp=maxf(hp,max_hp*.62)
	prime*=1.45
	mass=prime
	weigh()
