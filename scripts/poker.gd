extends RefCounted
## Five-card draw video poker, "Jacks or Better" rules. Pure game logic; the
## screen is drawn by computer.gd.
## A card is an int 0..51: rank = card / 4 (0 = two ... 12 = ace), suit = card % 4.

const RANK_NAMES := ["2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K", "A"]
const SPADES := 0
const HEARTS := 1
const DIAMONDS := 2
const CLUBS := 3

## Hand name and what it pays per credit bet (the bet itself included).
const PAYOUTS := [
	["ROYAL FLUSH", 250], ["STRAIGHT FLUSH", 50], ["FOUR OF A KIND", 25],
	["FULL HOUSE", 9], ["FLUSH", 6], ["STRAIGHT", 4],
	["THREE OF A KIND", 3], ["TWO PAIR", 2], ["JACKS OR BETTER", 1],
]
const JACK := 9

var rng := RandomNumberGenerator.new()
var deck: Array[int] = []
var hand: Array[int] = []
var held: Array[bool] = [false, false, false, false, false]
var state := "bet"   # bet -> hold -> result -> bet
var outcome := -1    # index into PAYOUTS, or -1 for no win


func _init() -> void:
	rng.randomize()


func deal() -> void:
	deck.clear()
	for c in 52:
		deck.append(c)
	for i in range(51, 0, -1):  # Fisher-Yates shuffle
		var j := rng.randi_range(0, i)
		var tmp := deck[i]
		deck[i] = deck[j]
		deck[j] = tmp
	hand.clear()
	for i in 5:
		hand.append(deck.pop_back())
	held = [false, false, false, false, false]
	outcome = -1
	state = "hold"


func toggle_hold(index: int) -> void:
	if state == "hold" and index >= 0 and index < 5:
		held[index] = not held[index]


## Replaces the cards that are not held and scores the hand.
func draw() -> void:
	if state != "hold":
		return
	for i in 5:
		if not held[i]:
			hand[i] = deck.pop_back()
	outcome = evaluate(hand)
	state = "result"


func multiplier() -> int:
	return 0 if outcome < 0 else int(PAYOUTS[outcome][1])


func outcome_name() -> String:
	return "NO WIN" if outcome < 0 else str(PAYOUTS[outcome][0])


## Index into PAYOUTS for five cards, or -1 if the hand pays nothing.
static func evaluate(cards: Array) -> int:
	var ranks: Array[int] = []
	var counts := {}
	var flush := true
	for c in cards:
		var r := int(c) / 4
		ranks.append(r)
		counts[r] = int(counts.get(r, 0)) + 1
		if int(c) % 4 != int(cards[0]) % 4:
			flush = false
	ranks.sort()
	var straight := false
	if counts.size() == 5:
		straight = ranks[4] - ranks[0] == 4 or ranks == [0, 1, 2, 3, 12]  # ace-low
	var groups: Array = counts.values()
	groups.sort()
	groups.reverse()

	if straight and flush:
		return 0 if ranks[0] == 8 else 1  # ten to ace is royal
	if groups[0] == 4:
		return 2
	if groups[0] == 3 and groups[1] == 2:
		return 3
	if flush:
		return 4
	if straight:
		return 5
	if groups[0] == 3:
		return 6
	if groups[0] == 2 and groups[1] == 2:
		return 7
	if groups[0] == 2:
		for r in counts:
			if counts[r] == 2 and int(r) >= JACK:
				return 8
	return -1
