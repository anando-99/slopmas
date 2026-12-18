class_name Events
extends Node
## One announcement channel: gameplay says what happened, effects and sound react. Nothing here changes the game.

signal happened(what: StringName, where: Vector3, info: Dictionary)
signal message(text: String, seconds: float)


func tell(what: StringName, where := Vector3.ZERO, info := {}) -> void:
	happened.emit(what, where, info)


## Short on-screen message, by strings.csv key.
func say(key: String, seconds := 1.4) -> void:
	message.emit(tr(key), seconds)
