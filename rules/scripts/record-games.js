// Records games for checking ports of these rules. Every step stores a
// fingerprint of the whole state and its events, and the move each bot picks.
// node scripts/record-games.js > ../godot/tests/recorded_games.json
import { createHash } from "node:crypto";
import { applyAction, BOTS, chooseAction, createGame, legalActions } from "../src/index.js";

const MAX_STEPS = 300;
const SETUPS = [
    [2, 21, 10], [2, 19, 15], [2, 10, 29], [2, 60, 5],
    [3, 23, 10], [3, 10, 19],
    [4, 31, 10], [4, 27, 7], [4, 10, 14], [4, 21, 2],
    [5, 45, 9], [6, 59, 8], [7, 75, 7], [8, 89, 6],
];

const ids = (cards) => cards.map((card) => card.id).join(",");

function describe(event) {
    const detail =
        event.type === "played" ? event.card.id
        : event.type === "shielded" ? (event.cancelled ?? "")
        : event.type === "swapped" ? ids([event.fromHand, event.fromDeck])
        : event.type === "sum" ? `${event.sum}x${event.multiplier}=${event.mirrored ?? -1}`
        : event.type === "penalty" ? `${event.count}${event.full ? " full" : ""}`
        : event.type === "drew" ? ids(event.cards)
        : event.type === "finished" ? event.place
        : event.type === "gameOver" ? event.rankings.join(",")
        : event.type === "roundStarted" ? `${event.round},${event.card?.id ?? ""},${event.sum}`
        : "";
    const type = event.type.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`);
    return `${type}:${event.player ?? ""}:${detail}`;
}

function fingerprint(state, events) {
    const text = [
        state.rng, state.phase, state.round, state.sum, state.multiplier,
        state.lastNumber ?? -1, state.mirrored ?? -1, state.current,
        ids(state.leftover), ids(state.discard), state.rankings.join(","),
        ...state.players.map((p) => `${p.id}:${ids(p.hand)}:${ids(p.deck)}`),
        ...events.map(describe),
    ].join("|");
    return createHash("sha256").update(text).digest("hex").slice(0, 12);
}

const value = (action) => action.cardId ?? action.reshuffle;

const games = [];
for (let game = 0; game < 70; game++) {
    const [count, limit, cards] = SETUPS[game % SETUPS.length];
    const seed = 4000000000 + game * 1234567;
    let state = createGame({
        players: [..."abcdefgh"].slice(0, count),
        limit,
        cardsPerPlayer: cards,
        seed,
    });
    const record = { count, limit, cards, seed, start: fingerprint(state, []), steps: [] };
    let pick = seed;
    while (state.phase !== "over" && record.steps.length < MAX_STEPS) {
        const actions = legalActions(state);
        pick = (Math.imul(pick, 1103515245) + 12345) >>> 0;
        const picks = BOTS.map((bot) => chooseAction(state, bot));
        const bot = picks[record.steps.length % BOTS.length];
        // Mix bot moves and random ones to reach unusual positions.
        const action = pick >>> 31 ? bot : actions[(pick >>> 16) % actions.length];
        const result = applyAction(state, action);
        state = result.state;
        record.steps.push([value(action), picks.map(value), fingerprint(state, result.events)]);
    }
    games.push(record);
}
process.stdout.write(
    `[\n${games.map((game) => JSON.stringify(game)).join(",\n")}\n]\n`,
);
