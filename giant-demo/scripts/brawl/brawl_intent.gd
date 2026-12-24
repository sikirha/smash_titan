extends RefCounted
# What a fighter wants to do this tick. The keyboard, a bot or a remote player
# all fill in the same fields, so the fighting rules never read input devices.

const BUTTONS := ["punch","kick","grab","jump","brace","eat","slam","skill_a","skill_b","drop"]

var move := Vector2.ZERO        # planar direction in the world (x, z), length 0..1
var stick := Vector2.ZERO       # raw left/right and up/down, used while climbing
var aim := Vector3.ZERO         # world point under the cursor
var ray_from := Vector3.ZERO     # line of sight through the cursor, for picking a body part
var ray := Vector3.ZERO
var down := {}                  # button -> held now
var hits := {}                  # button -> pressed since the last tick

func press(button:String) -> void:
	hits[button]=true
	down[button]=true

func release(button:String) -> void:
	down[button]=false

func tap(button:String) -> void:
	hits[button]=true

func held(button:String) -> bool:
	return down.get(button,false)

func clear() -> void:
	move=Vector2.ZERO
	stick=Vector2.ZERO
	down.clear()
	hits.clear()
