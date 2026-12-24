extends "res://scripts/medieval/armour_giant.gd"
# The statues of the temple court. Both duel like the guardian of the Medieval castle
# and lose their plates the same way; each has one power of its own:
#   Anubis  strikes the ground and pillars of sand run at whoever stands ahead
#   Horus   takes to the air, a red circle follows the giant, and down he comes

const STONES := {"head":10.,"chest":16.,"belly":11.,"arms":11.,"legs":12.}
const PARTS := {
	"anubis":{"head":"자칼 가면","chest":"황금 목걸이","belly":"황금 허리띠","arms":"팔 장식","legs":"다리 돌판"},
	"horus": {"head":"매 가면","chest":"날개 갑옷","belly":"황금 허리띠","arms":"팔 장식","legs":"다리 돌판"},
}
const AIR := [.55,1.25,2.35,2.75]   # seconds: off the ground, circle shown, circle fixed, landed

var air_t := 0.
var spot := {}                  # the red circle

func set_kind(name:String) -> void:
	super.set_kind(name)
	kind=name
	names=PARTS[name]
	plate=STONES.duplicate()
	max_hp=118.
	hp=max_hp
	skills=[]

func top_pace() -> float:
	return super.top_pace()*1.15

func special() -> void:
	if not state in ["move","brace"]: return
	if kind=="horus":
		air_t=0.
		spot={}
		enter("soar")
		arena.note("whoosh",self,1.4)
		say("날아오른다!","bad")
	else: enter("slam","slam")

func _slam(dt:float,own:float) -> void:
	var before:=spent
	super._slam(dt,own)
	if kind!="anubis" or before or not spent: return
	var hero=arena.world.stage.hero
	var dir:Vector2=(hero.at()-at()).normalized()
	for k in 5: arena.world.call_pillar(at()+dir*(.8+.55*k)*h,.24*h,.55+.22*k,7.)

func _own_state(dt:float,own:float) -> void:
	if state!="soar":
		super._own_state(dt,own)
		return
	air_t+=dt
	lift_vel=0.
	grace=.1
	var hero=arena.world.stage.hero
	var to:Vector2=hero.at()-at()
	if air_t<AIR[0]:
		lift=0.
		vel=vel.move_toward(Vector2.ZERO,8.*h*dt)
		return
	if air_t<AIR[2]:
		lift=lerpf(lift,2.6*h,1.-exp(-3.2*dt))
		vel=to*3.2 if air_t>AIR[0]+.3 else Vector2.ZERO
		vel=vel.limit_length(3.*h)
		if to.length()>.1*h: facing=facing.rotated(clampf(facing.angle_to(to),-3.*dt,3.*dt)).normalized()
		look=facing
		if air_t>AIR[1]:
			if spot.is_empty():
				spot={"at":hero.position,"r":.62*h,"left":AIR[3]-air_t,"total":AIR[3]-AIR[1]}
				arena.stomp_marks.append(spot)
			spot.at=Vector3(hero.position.x,0,hero.position.z)
		return
	# The circle stands still; whoever leaves it in time is safe.
	var k:=clampf((air_t-AIR[2])/(AIR[3]-AIR[2]),0.,1.)
	var goal:=Vector2(spot.at.x,spot.at.z)
	vel=Vector2.ZERO
	var near:Vector2=at().lerp(goal,1.-exp(-14.*dt))
	position.x=near.x
	position.z=near.y
	lift=maxf(.001,2.6*h*(1.-k*k))
	if k<1.: return
	lift=0.
	_strike_down(goal)

func _strike_down(goal:Vector2) -> void:
	var hero=arena.world.stage.hero
	var world=arena.world
	grace=0.
	arena.note("slam",self,2.,Vector3(goal.x,0,goal.y))
	for i in 5: world.dust(Vector3(goal.x+cos(i*1.26)*.4*h,.1*h,goal.y+sin(i*1.26)*.4*h),.34*h,Color("#dcc79c"))
	world.smash(Vector3(goal.x,.2*h,goal.y),.6*h,1.2,facing,self)
	if world.people!=null: world.people.struck(Vector3(goal.x,.4,goal.y),.6*h,4.,Vector2.ZERO,null)
	enter("hurt")
	stun=1.5
	var off:Vector2=hero.at()-goal
	if hero.alive() and off.length()<.62*h+hero.radius()*.3 and not hero.state in ["held","ko"] and hero.lift<.6*hero.h:
		var dir:Vector2=off.normalized() if off.length()>.05 else facing
		if hero.bracing():
			hero.say("막았다!","good")
			arena.note("block",hero)
			hero.hurt_by(null,5.,dir)
			hero.unbalance(dir*1.6)
		else:
			hero.take_blow("head",dir,1.5,hero.head_point())
			hero.hurt_by(self,14.,dir)
			hero.start_fall(dir)
	else: say("발톱이 땅에 박혔다! 지금이다","good")
