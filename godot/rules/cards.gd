class_name Cards
## The 100-card deck. A card is a Dictionary: id, house, type, name, value.
## Ids match the art: "gryffindor_7_1" is assets/cards/gryffindor_7_1.png.

const HOUSES: Array[String] = ["gryffindor", "hufflepuff", "ravenclaw", "slytherin"]

## Highest priority first. A higher special beats a lower one when they clash.
const SPECIAL_PRIORITY: Array[String] = ["hallows", "shield", "mirror", "echo", "swap"]


static func create_deck() -> Array:
	var deck := []
	for house in HOUSES:
		for value in 10:
			for copy in [1, 2]:
				deck.append({
					"id": "%s_%d_%d" % [house, value, copy],
					"house": house,
					"type": "number",
					"name": str(value),
					"value": value,
				})
		for special in SPECIAL_PRIORITY:
			deck.append({
				"id": "%s_%s" % [house, special],
				"house": house,
				"type": "special",
				"name": special,
				"value": 0,
			})
	return deck
