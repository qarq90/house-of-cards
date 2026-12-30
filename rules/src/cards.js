export const HOUSES = ["gryffindor", "hufflepuff", "ravenclaw", "slytherin"];

// Highest priority first. A higher special beats a lower one when they clash.
export const SPECIAL_PRIORITY = ["hallows", "shield", "mirror", "echo", "swap"];

// Card ids match the art file names: "gryffindor_7_1" -> gryffindor_7_1.png
export function createDeck() {
    const deck = [];
    for (const house of HOUSES) {
        for (let value = 0; value <= 9; value++) {
            for (const copy of [1, 2]) {
                deck.push({
                    id: `${house}_${value}_${copy}`,
                    house,
                    type: "number",
                    name: String(value),
                    value,
                });
            }
        }
        for (const name of SPECIAL_PRIORITY) {
            deck.push({
                id: `${house}_${name}`,
                house,
                type: "special",
                name,
                value: 0,
            });
        }
    }
    return deck;
}
