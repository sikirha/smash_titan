extends RefCounted
# Tuning table for every basic move. Times are in the fighter's own seconds: a
# giant five times taller runs through them about half as fast (Brawler.tempo).
# Lengths are in body heights, so the same table fits a 10 cm or a 50 m fighter.
#   hit/until : when the move can connect      end    : when control returns
#   reach     : gap it covers beyond the bodies  power : kick to the balance
#   knock     : speed given to the target       damage : health
#   limb      : which half of the body weight drives it
const TABLE := {
	"jab":      {"hit":.16,"until":.25,"end":.36,"reach":.34,"power":1.45,"knock":.55,"damage":3.5,"stun":.24,"limb":"upper","at":.76},
	"cross":    {"hit":.16,"until":.26,"end":.40,"reach":.36,"power":1.75,"knock":.70,"damage":4.5,"stun":.26,"limb":"upper","at":.76},
	"hook":     {"hit":.23,"until":.34,"end":.60,"reach":.36,"power":3.10,"knock":1.30,"damage":8.,"stun":.36,"limb":"upper","at":.86},
	"push":     {"hit":.12,"until":1.25,"end":1.50,"reach":.36,"power":1.70,"knock":.95,"damage":1.5,"stun":.0,"limb":"upper","at":.72,"breaks":true},
	"headbutt": {"hit":.14,"until":.22,"end":.46,"reach":.5,"power":1.2,"knock":.0,"damage":6.,"stun":.0,"limb":"upper","at":.9,"breaks":true},
	"dive":     {"hit":.08,"until":.62,"end":.80,"reach":.16,"power":5.6,"knock":1.9,"damage":9.,"stun":.4,"limb":"all","at":.70,"blockable":true},
	"slide":    {"hit":.05,"until":.50,"end":.66,"reach":.20,"power":5.0,"knock":.35,"damage":6.,"stun":.35,"limb":"lower","at":.12,"blockable":true},
	"stomp":    {"hit":.24,"until":.32,"end":.52,"reach":.40,"power":2.6,"knock":.9,"damage":9.,"stun":.4,"limb":"lower","at":.1,"breaks":true},
	"slam":     {"hit":.44,"until":.50,"end":.86,"reach":2.1,"power":4.2,"knock":1.3,"damage":6.,"stun":.35,"limb":"all","at":.1,"cooldown":9.},
	"body":     {"power":5.2,"knock":1.7,"damage":12.,"stun":.4,"limb":"all","at":.6,"breaks":true},
	"rock":     {"power":3.6,"knock":1.1,"damage":9.,"stun":.35,"limb":"all","at":.75},
	"crush":    {"power":5.0,"knock":.9,"damage":13.,"stun":.4,"limb":"all","at":.5,"breaks":true},
	# --- animals
	"nip":      {"hit":.17,"until":.27,"end":.50,"reach":.50,"power":1.05,"knock":.40,"damage":4.,"stun":.18,"limb":"upper","at":.45},
	"bite":     {"hit":.32,"until":.44,"end":.86,"reach":.62,"power":2.1,"knock":.80,"damage":10.,"stun":.34,"limb":"upper","at":.55},
	"chomp":    {"hit":.42,"until":.54,"end":1.05,"reach":.62,"power":2.1,"knock":.80,"damage":10.,"stun":.34,"limb":"upper","at":.55},
	"charge":   {"hit":.0,"until":1.15,"end":1.4,"reach":.26,"power":4.9,"knock":2.0,"damage":11.,"stun":.4,"limb":"all","at":.45,"blockable":true},
	"pounce":   {"hit":.06,"until":.70,"end":.90,"reach":.24,"power":4.6,"knock":1.4,"damage":10.,"stun":.4,"limb":"all","at":.70,"blockable":true},
	"tail":     {"hit":.50,"until":.70,"end":1.10,"reach":1.15,"power":3.6,"knock":1.5,"damage":9.,"stun":.35,"limb":"lower","at":.18,"behind":true,"arc":1.75,"hop":true},
	"trample":  {"power":2.2,"knock":1.2,"damage":3.,"stun":.2,"limb":"lower","at":.3},
}

const GRAB := {"hit":.09,"until":.32,"end":.58,"reach":.34}
const CLIMB_REACH := 1.15       # own heights from the big body's skin
const CLIMB_RATIO := 1.7        # this many times taller: a grab becomes a climb
const CARRY_RATIO := .35        # below this weight share the body rides in the hand
const SPIN_DELAY := .20         # right button held this long after the catch
const SPIN_MAX := 2.3

# Skills for Q and R. Every fighter also has the ground slam on F.
const SKILLS := {
	"inhale": {"name":"들이마시기","cooldown":8.,"note":"앞의 적과 먹을 것을 끌어당겨요"},
	"laser":  {"name":"눈 레이저","cooldown":10.,"note":"겨눈 곳을 태우며 밀어내요"},
	"harden": {"name":"돌몸","cooldown":12.,"note":"4초 동안 거의 기울지 않지만 느려져요"},
	"roar":   {"name":"포효","cooldown":9.,"note":"주변의 공격을 끊고 매달린 적을 떨어뜨려요"},
}
