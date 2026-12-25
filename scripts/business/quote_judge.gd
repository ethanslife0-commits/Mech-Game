class_name QuoteJudge
extends RefCounted
## How a customer reacts to a price, and what it does to your respect.
## Everything is measured as ratio = your price / the fair price (Economy).
##
##   limit  = 1.00 + 0.45 * respect/100 + mood (+0.10 for regulars, -0.08 when heat >= 60)
##   ratio <= limit                  -> accept
##   ratio <= limit + HAGGLE_BAND    -> haggle: they counter at about (limit - 0.05) * fair
##   above that                      -> turn it down and leave
## Nobody trusts a new shop: with no respect they won't pay a cent over fair (stingy ones
## haggle even that). A well-known honest shop gets away with about 45% over.
## mood is each customer's own wallet (-0.1 stingy .. +0.1 easygoing).

const ACCEPT_BASE := 1.00
const RESPECT_BONUS := 0.45
const REGULAR_BONUS := 0.10
const HEAT_PENALTY := 0.08
const HEAT_UNEASY := 60
const HAGGLE_BAND := 0.35
## At or under this you're "honest" (+respect); over GOUGE you're ripping people off (-respect).
const HONEST := 1.05
const GOUGE := 1.30
## Way over this and a turned-down customer tells people about it.
const INSULT := 1.6
## Under this the customer can't believe their luck (the "way better than the last place" lines).
const BARGAIN := 0.85


static func accept_limit(respect: int, mood: float, regular: bool, heat: int) -> float:
	var limit := ACCEPT_BASE + RESPECT_BONUS * clampf(respect / 100.0, 0.0, 1.0) + mood
	if regular:
		limit += REGULAR_BONUS
	if heat >= HEAT_UNEASY:
		limit -= HEAT_PENALTY
	return limit


## Returns {verdict: "accept"|"haggle"|"refuse", ratio: float, counter: int (haggle only)}.
static func judge(price: int, fair: int, respect: int, mood: float, regular: bool, heat: int,
		named: Dictionary = {}) -> Dictionary:
	var ratio := float(price) / maxf(1.0, float(fair))
	var limit := NamedCustomers.accept_limit(named, respect, mood, regular, heat) if not named.is_empty() \
		else accept_limit(respect, mood, regular, heat)
	if ratio <= limit:
		return {"verdict": "accept", "ratio": ratio, "counter": price}
	if ratio <= limit + HAGGLE_BAND:
		var counter := round_to_5(fair * (limit - 0.05))
		counter = clampi(counter, 5, maxi(5, price - 5))
		return {"verdict": "haggle", "ratio": ratio, "counter": counter}
	return {"verdict": "refuse", "ratio": ratio, "counter": 0}


## You said no to their counter-offer: do they pay your price anyway?
## Better known shops get the benefit of the doubt more often.
static func folds_after_haggle(respect: int, mood: float) -> bool:
	return randf() < 0.25 + respect / 200.0 + mood


## Respect change when a job is paid for: honest pricing and good work build it,
## gouging and sloppy work cost it.
static func respect_for_job(ratio: float, quality: float, job_respect: int) -> int:
	var n := 0
	if ratio <= HONEST:
		n += 1
	elif ratio > GOUGE:
		n -= 2
	if quality >= 0.75:
		n += job_respect
	elif quality >= 0.5:
		n += ceili(job_respect / 2.0)
	else:
		n -= 1
	return n


## Respect change when a customer walks away from a quote.
static func respect_for_refusal(ratio: float) -> int:
	return -1 if ratio > INSULT else 0


## Happy at pickup when the work was decent and the price didn't sting.
static func happy(ratio: float, quality: float) -> bool:
	return quality >= 0.55 and ratio <= GOUGE


static func round_to_5(x: float) -> int:
	return maxi(0, roundi(x / 5.0) * 5)
