class_name CustomerVisit
extends RefCounted
## One customer's trip to the shop, from pulling in to driving off: who they are, the
## job, the price you agreed on, and where it's at. Saved (to_dict) so a car left in the
## bay is still there after a reload or a trip to the junkyard.

enum State {
	ARRIVING,     ## driving in
	WAIT_TALK,    ## parked, waiting in the lot with a "!" to be talked to
	TALKING,      ## talking / quoting right now
	TO_BAY,       ## deal done, the car is pulling into the bay
	IN_BAY,       ## in the bay, waiting for someone to work on it
	WORKING,      ## the player is doing the mini-games
	FINISHING,    ## the work is done, time is passing (minutes_left)
	APPRENTICE,   ## the apprentice has it (minutes_left)
	READY,        ## done, the customer comes to pay ("$")
	LEAVING,      ## driving off
}

var id: int = 0
var job_id: String = ""
## 4 for the four-new-tires sale, 1 otherwise.
var count: int = 1
var tire_sale: bool = false
var drop_line: String = ""
## 0 = Bay 1, 1 = Bay 2.
var lane: int = 0
var state: State = State.ARRIVING
var price: int = 0
## Fixed pay for job-board jobs (no haggling). 0 = quoted normally.
var fixed_pay: int = 0
## Who pays: "customer" or "dante" (Dante's free repairs).
var payer: String = "customer"
## This customer's wallet: -0.1 stingy .. +0.1 easygoing (see QuoteJudge).
var mood: float = 0.0
## The regular's record if this is a returning customer ({} = a new face).
var regular: Dictionary = {}
var cast_id: String = ""
## A customer from data/customers.json ("" = not one of them).
var named_id: String = ""
var look: CharacterAppearance
var voice: String = "owner1"
var model: String = "sedan"
var paint: Color = Color.WHITE
## The story's tutorial customer: the scene drives it, not the shop.
var scripted: bool = false
var quality: float = 0.0
var minutes_left: int = 0
## How long they were told it would take, and how long they've waited so far (game minutes).
var promised: int = 0
var waited: int = 0
var patience: int = 120
var nagged: bool = false
var parts_taken: bool = false

## In-world nodes (not saved).
var car: CustomerCar
var person: Customer


func job() -> Dictionary:
	return Economy.JOBS.get(job_id, {})


func kind() -> String:
	return String(job().get("kind", "basic"))


## Odd jobs and after-hours work are set up ahead of time: no quote, no haggling.
func is_arranged() -> bool:
	return kind() in ["odd", "after_hours"]


func display_name() -> String:
	if cast_id != "":
		return Cast.display_name(cast_id)
	if named_id != "":
		return String(named().get("name", "Customer"))
	return "Regular" if not regular.is_empty() else "Customer"


## Their entry in data/customers.json ({} if this isn't one of them).
func named() -> Dictionary:
	return NamedCustomers.find(named_id) if named_id != "" else {}


func job_name() -> String:
	return "4 New Tires" if tire_sale else String(job().get("name", job_id))


## Parts this visit uses: part id -> count.
func parts() -> Dictionary:
	var out := {}
	var p: Dictionary = job().get("parts", {})
	for k in p:
		out[k] = int(p[k]) * count
	return out


## What the parts cost you.
func parts_cost() -> int:
	var total := 0
	var p := parts()
	for k in p:
		total += int(Economy.PARTS[k].cost) * int(p[k])
	return total


## For the tire sale the tires are sold at your shelf price; other jobs' parts are in the labor.
func shelf_total() -> int:
	return GameState.price_of("tire_new") * count if tire_sale else 0


## The price the customer thinks is fair.
func fair_price() -> int:
	var fair := Economy.fair_price(job_id) * count
	if tire_sale:
		fair += Economy.fair_price("tire_new") * count
	return fair


func minutes() -> int:
	return int(job().get("minutes", 30)) * count


func ratio() -> float:
	return float(price) / maxf(1.0, float(fair_price()))


## Parts that aren't on the shelf: part id -> how many more you need.
func missing_parts() -> Dictionary:
	var out := {}
	if parts_taken:
		return out
	var p := parts()
	for k in p:
		var short := int(p[k]) - GameState.stock_of(k)
		if short > 0:
			out[k] = short
	return out


## The part a customer would hear about ("you're gonna need a new [PART]"): the first
## part that's an actual replacement, not a fluid or a consumable.
func headline_part() -> String:
	for k in parts():
		if k in ["oil", "washer_fluid", "plug_kit", "patch_kit", "coolant", "windshield_resin", "blank_plate"]:
			continue
		return String(Economy.PARTS[k].name).to_lower()
	return ""


func to_dict() -> Dictionary:
	return {
		"id": id, "job": job_id, "count": count, "tire_sale": tire_sale, "line": drop_line,
		"lane": lane, "state": int(state), "price": price, "fixed_pay": fixed_pay, "payer": payer,
		"mood": mood, "regular": regular, "cast": cast_id, "named": named_id,
		"look": look.to_dict() if look else {}, "voice": voice, "model": model,
		"paint": paint.to_html(false), "quality": quality, "minutes_left": minutes_left,
		"promised": promised, "waited": waited, "patience": patience, "nagged": nagged,
		"parts_taken": parts_taken,
	}


static func from_dict(d: Dictionary) -> CustomerVisit:
	var v := CustomerVisit.new()
	v.id = int(d.get("id", 0))
	v.job_id = String(d.get("job", "oil_change"))
	v.count = int(d.get("count", 1))
	v.tire_sale = bool(d.get("tire_sale", false))
	v.drop_line = String(d.get("line", ""))
	v.lane = int(d.get("lane", 0))
	v.state = int(d.get("state", State.WAIT_TALK)) as State
	v.price = int(d.get("price", 0))
	v.fixed_pay = int(d.get("fixed_pay", 0))
	v.payer = String(d.get("payer", "customer"))
	v.mood = float(d.get("mood", 0.0))
	v.regular = d.get("regular", {})
	v.cast_id = String(d.get("cast", ""))
	v.named_id = String(d.get("named", ""))
	v.look = Cast.look(v.cast_id) if v.cast_id != "" else CharacterAppearance.from_dict(d.get("look", {}))
	v.voice = String(d.get("voice", "owner1"))
	v.model = String(d.get("model", "sedan"))
	v.paint = Color(String(d.get("paint", "ffffff")))
	v.quality = float(d.get("quality", 0.0))
	v.minutes_left = int(d.get("minutes_left", 0))
	v.promised = int(d.get("promised", 0))
	v.waited = int(d.get("waited", 0))
	v.patience = int(d.get("patience", 120))
	v.nagged = bool(d.get("nagged", false))
	v.parts_taken = bool(d.get("parts_taken", false))
	return v
