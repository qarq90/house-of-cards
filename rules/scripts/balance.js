// Plays the four bots against each other and prints how often each one wins.
// node scripts/balance.js [games]
// Every seating order is used equally often, so that no bot has a better seat.
import { applyAction, BOTS, chooseAction, createGame } from "../src/index.js";

const games = Number(process.argv[2] ?? 2400);

function play(players, seed) {
    let state = createGame({ players, seed });
    for (let turn = 0; state.phase !== "over" && turn < 20000; turn++)
        state = applyAction(state, chooseAction(state, state.players[state.current].id)).state;
    return state.rankings;
}

function orders(list) {
    if (list.length < 2) return [list];
    return list.flatMap((first) =>
        orders(list.filter((bot) => bot !== first)).map((rest) => [first, ...rest]));
}

function pairs() {
    return BOTS.flatMap((a, i) => BOTS.slice(i + 1).map((b) => [a, b]));
}

const percent = (part, all) => `${((100 * part) / all).toFixed(1)}%`;

const seatings = orders(BOTS);
const wins = Object.fromEntries(BOTS.map((bot) => [bot, 0]));
const places = Object.fromEntries(BOTS.map((bot) => [bot, 0]));
for (let i = 0; i < games; i++) {
    const rankings = play(seatings[i % seatings.length], i + 1);
    wins[rankings[0]]++;
    rankings.forEach((bot, place) => (places[bot] += place + 1));
}
console.log(`All four, ${games} games (25% is fair):`);
for (const bot of BOTS)
    console.log(`  ${bot.padEnd(12)} wins ${percent(wins[bot], games)}, average place ${(places[bot] / games).toFixed(2)}`);

console.log(`Head to head, ${games / 2} games each (50% is fair):`);
for (const pair of pairs()) {
    let first = 0;
    for (let i = 0; i < games / 2; i++) {
        const players = i % 2 ? pair : [...pair].reverse();
        if (play(players, i + 1)[0] === pair[0]) first++;
    }
    console.log(`  ${pair[0]} beats ${pair[1]} ${percent(first, games / 2)}`);
}
