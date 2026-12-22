class_name GiftSoul
extends RefCounted
## One talking present, finished toy or bit of junk: who it is and how much patience it has left. Design: design/gdd/living-gifts.md

enum Mood { CALM, MUTTER, SHAKE, ATTACK, DAZED }

var part: Part
var kind := ""                     ## personality key from tuning.gifts.personalities
var mood := Mood.CALM
var anger := 0.0                   ## seconds it has been left lying around
var last_say := -99.0
var beat := 0.0                    ## seconds to its next hop
var rest := 0.0                    ## dazed or recovering
var grace := 0.0                   ## seconds before it attacks again after being put down
var hit_cd := 0.0
var roll_in := 0.0                 ## seconds to its next roll for the courage to attack
var rattle := 0.0
var latched := false
var returned := false              ## came back out of the chute
var bites := false
var face: GiftFace
var told := {}                     ## things it already said once per carry: "grinder", "chute"


func _init(p: Part, k: String) -> void:
	part = p
	kind = k


func valid() -> bool:
	return is_instance_valid(part) and not part.is_queued_for_deletion()


func angry() -> bool:
	return mood >= Mood.SHAKE and mood != Mood.DAZED
