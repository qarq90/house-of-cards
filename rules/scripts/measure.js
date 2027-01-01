// Plays bot games and prints how long they take.
// node scripts/measure.js <players> <limit> <cards each> [games] [random seats]
// "random seats" is how many players make random moves instead, for comparison.
import { applyAction, chooseAction, createGame, legalActions } from "../src/index.js";

const [count, limit, cards, games = 300, randomSeats = 0] = process.argv
    .slice(2)
    .map(Number);
const MAX_TURNS = 20000;
const ids = Array.from({ length: count }, (_, i) => `p${i + 1}`);
const wins = Object.fromEntries(ids.map((id) => [id, 0]));
const first = [];
const full = [];
let unfinished = 0;

let pick = 1;
function randomAction(state) {
    const actions = legalActions(state);
    pick = (Math.imul(pick, 1103515245) + 12345) >>> 0;
    return actions[(pick >>> 16) % actions.length];
}

for (let seed = 1; seed <= games; seed++) {
    let state = createGame({ players: ids, limit, cardsPerPlayer: cards, seed });
    let turns = 0;
    let firstOut = null;
    while (state.phase !== "over" && turns < MAX_TURNS) {
        const action =
            state.current < randomSeats ? randomAction(state) : chooseAction(state);
        if (action.type === "play") turns++;
        state = applyAction(state, action).state;
        if (firstOut === null && state.rankings.length > 0) firstOut = turns;
    }
    if (state.phase !== "over") unfinished++;
    if (state.rankings.length > 0) wins[state.rankings[0]]++;
    first.push(firstOut ?? turns);
    full.push(turns);
}

const at = (list, q) =>
    [...list].sort((a, b) => a - b)[Math.min(list.length - 1, Math.floor(list.length * q))];
console.log(
    `${count}p limit ${limit} cards ${cards} random ${randomSeats}` +
        ` | winner: median ${at(first, 0.5)}, 90% ${at(first, 0.9)}` +
        ` | whole game: median ${at(full, 0.5)}, 90% ${at(full, 0.9)}, max ${at(full, 1)}` +
        ` | unfinished ${unfinished} | wins ${ids.map((id) => wins[id]).join("/")}`,
);
