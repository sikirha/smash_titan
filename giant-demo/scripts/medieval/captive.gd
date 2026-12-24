extends "res://scripts/jurassic/morsel.gd"
# One person within reach of the giant, as a prop: can be taken hold of, swung,
# thrown, kicked or eaten. The crowd draws the body, this only says where it is.

var people
var who

func dress(hero) -> void:
	r=.46
	mass=75.
	unit=maxf(.22,hero.h/8.)
	heft=hero.mass
	hull=9.
	material="protein"
	tint=Color("#c98a6a")
	# A person is a meal at 2 m and a crumb at 20.
	worth=hero.prime*.034*pow(clampf(1.7/hero.h/.8,0.,1.),1.15)
	food=1.
	position=Vector3(who.at.x,.85,who.at.y)

# People are not drawn in like berries until the giant is big enough to swallow them.
func stays(hero) -> bool:
	return hero.h<5. or who.mood=="held"

func become_held(by) -> void:
	super.become_held(by)
	who.mood="held"
	who.t=0.
	people.misdeed(who.at,3.)
	people.stage.sound.play("scream",position,.9,.9)

func become_free() -> void:
	super.become_free()
	_let_go(Vector2.ZERO,0.)

func become_thrown(by,speed:Vector2,up:float,how:float) -> void:
	super.become_thrown(by,speed,up,how)
	people.stage.sound.play("scream",position,1.1,1.)

func kick(planar:Vector2,up:float) -> void:
	if who.mood!="held": people.knock(who,planar.normalized() if planar.length()>.01 else Vector2.RIGHT,maxf(1.5,up),true)

func hit_by(by,move:Dictionary) -> bool:
	if who.mood=="held": return false
	people.knock(who,by.facing,by.h,by==stage.hero,float(move.get("power",1.))*.35)
	return true

func feed(by) -> void:
	who.mood="held"
	people.misdeed(who.at,4.)
	super.feed(by)

func taste() -> String:
	return "꿀꺽!"

func _let_go(vel_:Vector2,hard:float) -> void:
	who.at=people._clear(Vector2(position.x,position.z))
	who.y=maxf(0.,position.y-.85)
	who.vel=vel_
	who.rise=0.
	who.mood="fly"
	who.t=0.
	who.fell_far=hard>0.
	if hard>0.: people._count(who)
	who.prop=null
	gone=true
	hide()

func tick(dt:float) -> void:
	if pulled>0.:
		who.mood="held"
		super.tick(dt)
		return
	if held_by==null and resting:
		position=Vector3(who.at.x,who.y+.85,who.at.y)
		return
	super.tick(dt)
	if held_by==null and not gone and resting: _let_go(Vector2.ZERO,1.)

func scrap() -> bool:
	return true
