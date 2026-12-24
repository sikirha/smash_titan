extends "res://scripts/egypt/colossus.gd"
# The giant robot. It duels like the guardian and the statues and sheds its plates the
# same way; between the blows it
#   volley   sends missiles from the shoulders into red circles
#   soar     flies up and comes down on the giant (Colossus)
#   ray      below two thirds of its strength: a beam from the chest that runs after
#            the giant along the ground

const SHELL := {"head":10.,"chest":18.,"belly":12.,"arms":12.,"legs":13.}
const SHELL_NAMES := {"head":"머리 장갑","chest":"가슴 장갑","belly":"허리 장갑","arms":"팔 장갑","legs":"다리 장갑"}
const CHARGE := 1.1             # seconds of glow before the beam
const RAY_END := 3.5

var volley_t := 0.
var fired := 0
var ray_t := 0.
var beam_at := Vector3.ZERO
var burn := 0.
var foretold := {}

func set_kind(_name:String) -> void:
	kind="robot"
	names=SHELL_NAMES
	plate=SHELL.duplicate()
	max_hp=125.
	hp=max_hp
	skills=[]
	own_scale=true
	upper_share=.56

func use(power:String) -> void:
	if not state in ["move","brace"]: return
	match power:
		"soar":
			air_t=0.
			spot={}
			enter("soar")
			arena.note("whoosh",self,1.6)
			say("분사 추진!","bad")
		"volley":
			volley_t=0.
			fired=0
			enter("volley")
			say("미사일 발사!","bad")
		"ray":
			ray_t=0.
			var hero=arena.world.stage.hero
			beam_at=position.lerp(hero.position,.45)
			beam_at.y=0.
			enter("ray")
			say("가슴이 달아오른다!","bad")

func _own_state(dt:float,own:float) -> void:
	match state:
		"volley": _volley(dt,own)
		"ray": _ray(dt,own)
		_: super._own_state(dt,own)

func _volley(dt:float,own:float) -> void:
	volley_t+=dt
	var army=arena.world.stage.army
	var hero=arena.world.stage.hero
	vel=vel.move_toward(Vector2.ZERO,6.*h*own)
	turn_to((hero.at()-at()).normalized(),3.,own)
	look=facing
	if fired<6 and volley_t>.45+.13*fired:
		var side:=dir3(facing.orthogonal())*(.16 if fired%2 else -.16)*h
		var from:Vector3=chest_point()+Vector3.UP*.12*h+side
		var goal:Vector2=hero.at()+hero.vel*rng_(.2,.9)+Vector2.from_angle(fired*2.4)*(.15 if fired==0 else rng_(.4,1.1))*hero.h
		army.drop(goal,.29*hero.h,1.35+.05*fired,6.,from)
		army.fx.explosion(from,.05*h)
		fired+=1
	if volley_t>1.6: enter("move")

func rng_(a:float,b:float) -> float:
	return arena.world.rng.randf_range(a,b)

func _ray(dt:float,own:float) -> void:
	ray_t+=dt
	var stage=arena.world.stage
	var hero=stage.hero
	vel=vel.move_toward(Vector2.ZERO,6.*h*own)
	if ray_t<CHARGE:
		turn_to((hero.at()-at()).normalized(),4.,own)
		look=facing
		return
	if not foretold.has("ray"):
		foretold["ray"]=true
		arena.note("laser",self,1.4,chest_point())
	var to:Vector3=hero.position-beam_at
	to.y=0.
	beam_at+=to.normalized()*minf(to.length(),.95*hero.h*dt)
	turn_to((Vector2(beam_at.x,beam_at.z)-at()).normalized(),4.,own)
	look=facing
	if fposmod(ray_t,.08)<dt: stage.army.fx.explosion(beam_at+Vector3.UP*.03*h,.07*h)
	burn-=dt
	if burn<=0.:
		burn=.2
		var flat:=Vector2(beam_at.x,beam_at.z)
		for t in arena.world.near(flat,.08*h):
			if not t.down and t.fall<0.: arena.world.hurt(t,1.2*pow(.6*h/t.tough,2.),facing,null)
		if hero.at().distance_to(flat)<.09*h+hero.radius() and hero.lift<.5*hero.h: stage.army.strike(2.6,facing,hero.position+Vector3.UP*.3*hero.h,.25)
	if ray_t>RAY_END:
		foretold.erase("ray")
		enter("move")
