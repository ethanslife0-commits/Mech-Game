class_name Customer
extends ShopPerson
## A customer standing around the shop. Tapping them walks you over; the shop decides
## what happens (talk and quote, pay, or a grumble about the wait).

var visit: CustomerVisit


func _init(v: CustomerVisit = null) -> void:
	visit = v


func _ready() -> void:
	super._ready()
	display_name = "Customer"
	if visit:
		set_look(visit.look)
		name = "Customer%d" % visit.id
