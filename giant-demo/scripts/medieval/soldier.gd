extends "res://scripts/iceage/ice_beast.gd"
# The garrison that fights in earnest: spearmen and their captain on foot, knights on
# horseback. The rest of the soldiers belong to the crowd (people.gd).

const RANKS := {
	"guard":   {"stature":1.40,"long":[.10,.16],"girth":.14,"speed":[.6,1.8],"keen":.80,"turn":8.,"hp":84.,"upper":.52,"frail":3.,"light":true,"notice":{"thrust":.42,"spear":.60},"moves":["thrust","spear"]},
	"captain": {"stature":1.34,"long":[.10,.16],"girth":.15,"speed":[.6,1.9],"keen":.84,"turn":9.,"hp":130.,"upper":.55,"frail":2.4,"light":true,"notice":{"thrust":.38,"spear":.60},"moves":["thrust"]},
	"knight":  {"stature":.79,"long":[.55,.78],"girth":.20,"speed":[.5,2.2],"keen":.96,"turn":3.6,"hp":150.,"upper":.60,"frail":2.,"four":true,"steer":.30,"run_on":1.9,"skid":.45,"notice":{"charge":.75},"moves":["charge","bite"]},
}

func kinds() -> Dictionary:
	return RANKS

func person() -> bool:
	return kind!="knight"

func rams() -> bool:
	return kind=="knight"

# A lance is lowered at whoever stands before the horse; only the side is open.
func guards(who) -> bool:
	if person() or dazed or state=="charge" and t>.2: return false
	return super.guards(who)

func _own_state(dt:float,own:float) -> void:
	if state=="windup" and planned=="thrust":
		vel=vel.move_toward(-facing*.15*h*tempo,6.*h*tempo*own)
		turn_to(aim_dir(),body.turn*(1. if t<notice()*.6 else .2),own)
		look=facing
		if t>=notice():
			enter("punch","jab_spear")
			_aim_low()
			arena.note("swing",self)
		return
	super._own_state(dt,own)
