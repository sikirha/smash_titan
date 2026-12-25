extends RefCounted
# Tuning table for every basic move. Times are in the fighter's own seconds: a
# giant five times taller runs through them about half as fast (Brawler.tempo).
# Lengths are in body heights, so the same table fits a 10 cm or a 50 m fighter.
#   hit/until : when the move can connect      end    : when control returns
#   reach     : gap it covers beyond the bodies  power : kick to the balance
#   knock     : speed given to the target       damage : health
#   limb      : which half of the body weight drives it
#   touch     : the limb that has to meet the other body for the blow to count
#   ideal     : gap the step before the blow tries to leave, side: how far it swings
#               the target off the straight line (positive = to the striker's right)
const TABLE := {
	"jab":      {"hit":.15,"until":.24,"end":.36,"reach":.34,"power":1.45,"knock":.45,"damage":3.5,"stun":.26,"limb":"upper","at":.88,"touch":"hand_l","ideal":.17},
	"cross":    {"hit":.17,"until":.27,"end":.42,"reach":.36,"power":1.85,"knock":.60,"damage":4.5,"stun":.30,"limb":"upper","at":.72,"touch":"hand_r","ideal":.13},
	"hook":     {"hit":.24,"until":.35,"end":.62,"reach":.36,"power":3.9,"knock":1.20,"damage":8.,"stun":.42,"limb":"upper","at":.90,"touch":"hand_l","ideal":.11,"side":.6},
	"kick":     {"hit":.21,"until":.32,"end":.56,"reach":.50,"power":2.3,"knock":1.75,"damage":6.,"stun":.36,"limb":"lower","at":.58,"touch":"foot_r","ideal":.21},
	"trip":     {"hit":.27,"until":.42,"end":.74,"reach":.46,"power":5.8,"knock":.25,"damage":5.,"stun":.35,"limb":"lower","at":.10,"touch":"foot_r","ideal":.12,"side":1.0,"parts":["leg_l","leg_r"]},
	"boot":     {"hit":.24,"until":.34,"end":.58,"reach":.46,"power":2.0,"knock":1.9,"damage":8.,"stun":.3,"limb":"lower","at":.10,"touch":"foot_r","ideal":.16},
	"punt":     {"hit":.24,"until":.36,"end":.60,"reach":.50,"power":3.4,"knock":2.2,"damage":10.,"stun":.4,"limb":"lower","at":.10,"touch":"foot_r","ideal":.14},
	"knee":     {"hit":.17,"until":.24,"end":.50,"reach":.5,"power":1.5,"knock":.0,"damage":8.5,"stun":.0,"limb":"lower","at":.55},
	"push":     {"hit":.12,"until":1.25,"end":1.50,"reach":.36,"power":1.70,"knock":.95,"damage":1.5,"stun":.0,"limb":"upper","at":.72,"breaks":true},
	"headbutt": {"hit":.14,"until":.22,"end":.46,"reach":.5,"power":1.2,"knock":.0,"damage":6.,"stun":.0,"limb":"upper","at":.9,"breaks":true},
	"dive":     {"hit":.06,"until":4.,"end":4.,"reach":.16,"power":5.6,"knock":1.9,"damage":9.,"stun":.4,"limb":"all","at":.70,"blockable":true,"touch":"head"},
	"smash":    {"hit":.12,"until":4.,"end":4.,"reach":.22,"power":4.2,"knock":.7,"damage":11.,"stun":.45,"limb":"upper","at":.80,"touch":"fists"},
	"dropkick": {"hit":.08,"until":4.,"end":4.,"reach":.20,"power":4.6,"knock":2.7,"damage":11.,"stun":.45,"limb":"all","at":.60,"blockable":true,"touch":"feet"},
	"slide":    {"hit":.05,"until":.62,"end":.78,"reach":.20,"power":5.0,"knock":.35,"damage":6.,"stun":.35,"limb":"lower","at":.12,"blockable":true,"touch":"legs","parts":["leg_l","leg_r"]},
	"stomp":    {"hit":.24,"until":.32,"end":.52,"reach":.40,"power":2.6,"knock":.9,"damage":9.,"stun":.4,"limb":"lower","at":.1,"breaks":true},
	"slam":     {"hit":.44,"until":.50,"end":.86,"reach":2.1,"power":4.2,"knock":1.3,"damage":6.,"stun":.35,"limb":"all","at":.1,"cooldown":9.},
	"body":     {"power":5.2,"knock":1.7,"damage":12.,"stun":.4,"limb":"all","at":.6,"breaks":true},
	"rock":     {"power":3.6,"knock":1.1,"damage":9.,"stun":.35,"limb":"all","at":.75},
	"crush":    {"power":5.0,"knock":.9,"damage":13.,"stun":.4,"limb":"all","at":.5,"breaks":true},
	# --- carried over from the first duel
	"arm":      {"hit":.10,"until":99.,"end":99.,"reach":.3,"power":3.0,"knock":.9,"damage":8.,"stun":.45,"limb":"all","at":.84,"touch":"arm_r","side":-.35},
	"shoulder": {"power":3.0,"knock":1.4,"damage":12.,"stun":.4,"limb":"all","at":.70},
	"pound":    {"hit":.12,"end":.27,"power":1.,"knock":.0,"damage":5.5,"stun":.0,"limb":"upper","at":.9},
	"hammer":   {"hit":.24,"end":.52,"power":1.,"knock":.0,"damage":7.,"stun":.0,"limb":"upper","at":.1},
	"face":     {"hit":.10,"until":.14,"end":.23,"reach":.5,"power":1.,"knock":.0,"damage":4.2,"stun":.0,"limb":"upper","at":.9},
	"club":     {"hit":.24,"until":.36,"end":.60,"reach":.36,"ideal":.26,"power":3.4,"knock":1.2,"damage":9.,"stun":.42,"limb":"upper","at":.80},
	# --- animals
	"nip":      {"hit":.17,"until":.27,"end":.50,"reach":.50,"power":1.05,"knock":.40,"damage":4.,"stun":.18,"limb":"upper","at":.45,"touch":"jaw"},
	"bite":     {"hit":.32,"until":.44,"end":.86,"reach":.62,"power":2.1,"knock":.80,"damage":10.,"stun":.34,"limb":"upper","at":.55,"touch":"jaw"},
	"chomp":    {"hit":.42,"until":.54,"end":1.05,"reach":.62,"power":2.1,"knock":.80,"damage":10.,"stun":.34,"limb":"upper","at":.55,"touch":"jaw"},
	"charge":   {"hit":.0,"until":1.15,"end":1.4,"reach":.26,"power":4.9,"knock":2.0,"damage":11.,"stun":.4,"limb":"all","at":.45,"blockable":true,"touch":"ram"},
	"pounce":   {"hit":.06,"until":.70,"end":.90,"reach":.24,"power":4.6,"knock":1.4,"damage":10.,"stun":.4,"limb":"all","at":.70,"blockable":true,"touch":"ram"},
	"tail":     {"hit":.50,"until":.70,"end":1.10,"reach":1.15,"power":3.6,"knock":1.5,"damage":9.,"stun":.35,"limb":"lower","at":.18,"behind":true,"arc":1.75,"hop":true,"touch":"tail"},
	"sweep":    {"hit":.70,"until":1.36,"end":1.45,"reach":.2,"power":3.4,"knock":1.6,"damage":9.,"stun":.4,"limb":"upper","at":.10,"touch":"neck","hop":true},
	"swipe":    {"hit":.40,"until":.58,"end":1.05,"reach":.62,"power":3.2,"knock":1.5,"damage":10.,"stun":.40,"limb":"upper","at":.55,"touch":"paw","side":.5},
	"toss":     {"hit":.36,"until":.52,"end":1.00,"reach":.55,"power":3.6,"knock":1.1,"damage":10.,"stun":.40,"limb":"upper","at":.50,"touch":"horn"},
	"jab_spear": {"hit":.30,"until":.42,"end":.80,"reach":.70,"power":1.6,"knock":.5,"damage":9.,"stun":.2,"limb":"upper","at":.55},
	"trample":  {"power":2.2,"knock":1.2,"damage":3.,"stun":.2,"limb":"lower","at":.3},
}

const PUSH_HOLD := .20          # real seconds the left button stays down before a punch turns into a push
const RUN_IN := [.5,1.5]        # shoulder charge: share of its blow just as the shoulder drops, and at full energy
# Leg tackle: how many times taller than the slider a body may be and still go down,
# at no, half and full energy of the run.
const TACKLE := [.7,1.05,2.05]
const CHAIN := .30              # time after a punch or kick in which the next one still continues the series
const FLESH_FLOOR := .35         # share of the starting weight at which a giant drops (BrawlMatch.full)
const GRAB := {"hit":.09,"until":.32,"end":.58,"reach":.34}
const CLIMB_REACH := 1.15       # own heights from the big body's skin
const CLIMB_RATIO := 1.7        # this many times taller: a grab becomes a climb
const CARRY_RATIO := .35        # below this weight share the body rides in the hand
const SPIN_DELAY := .20         # right button held this long after the catch
const SPIN_MAX := 2.3

# Skills for Q and R. Every fighter also has the ground slam.
const SKILLS := {
	"inhale": {"name":"들이마시기","cooldown":8.,"note":"앞의 적과 먹을 것을 끌어당겨요"},
	"laser":  {"name":"눈 레이저","cooldown":10.,"note":"겨눈 곳을 태우며 밀어내요"},
	"harden": {"name":"돌몸","cooldown":12.,"note":"4초 동안 거의 기울지 않지만 느려져요"},
	"roar":   {"name":"포효","cooldown":9.,"note":"주변의 공격을 끊고 매달린 적을 떨어뜨려요"},
}
