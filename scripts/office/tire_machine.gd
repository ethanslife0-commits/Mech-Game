class_name TireMachine
extends Node2D
## The tire changer (upgrade "tire_machine"). Only there once you buy it and place it
## (BuildMode); the Office makes it solid in the walk area.


func _ready() -> void:
	var tex := Blockout.art("tire_machine")
	if tex:
		Blockout.standing_sprite(self, tex)
	var block := Blockout.holder(self)
	block.visible = tex == null
	# Cabinet, the column at the back with its mounting arm, and a tire on the turntable.
	Blockout.box(block, Rect2(-24, -20, 48, 22), 40, Color("2f6fb0"), Color("24548a"))
	Blockout.box(block, Rect2(10, -22, 10, 8), 78, Color("8a8f99"))
	Blockout.rect(block, Rect2(-14, -96, 34, 7), Color("8a8f99"))
	Blockout.circle(block, Vector2(0, -50), 21, Color("2b2b30"), 0.45)
	Blockout.circle(block, Vector2(0, -50), 11, Color("b8bcc4"), 0.45)

