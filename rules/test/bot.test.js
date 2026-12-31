import test from "node:test";
import assert from "node:assert/strict";
import {
    applyAction,
    BOTS,
    chooseAction,
    chooseCard,
    createDeck,
    createGame,
} from "../src/index.js";

const deck = createDeck();
const card = (name) => deck.find((c) => c.name === name);

// [first card, second card, expected choice, table]
const base = { sum: 0, limit: 21, multiplier: 1, lastNumber: 5, mirrored: null, previous: "5" };
const echo = { multiplier: 2, previous: "echo" };
const mirror = { mirrored: 5, previous: "mirror" };
const cases = [
    // Two numbers
    ["3", "8", "8", {}],
    ["3", "8", "3", { sum: 18 }],
    ["3", "8", "3", { sum: 15 }],
    ["3", "8", "8", { sum: 13 }],
    ["3", "8", "3", { sum: 20 }],
    ["3", "8", "8", echo],
    ["3", "8", "3", { ...echo, sum: 15 }],
    ["3", "8", "3", { ...echo, sum: 10 }],
    ["3", "8", "8", { ...echo, sum: 5 }],
    // Number and Hallows
    ["8", "hallows", "hallows", { sum: 18 }],
    ["8", "hallows", "hallows", { ...echo, sum: 10 }],
    ["8", "hallows", "8", {}],
    ["8", "hallows", "8", { sum: 13 }],
    // Number that would bust, and another special
    ["8", "shield", "shield", { sum: 18 }],
    ["8", "echo", "echo", { sum: 18 }],
    ["8", "swap", "swap", { sum: 18 }],
    ["8", "mirror", "mirror", { sum: 15 }],
    ["8", "shield", "shield", { ...echo, sum: 10 }],
    ["8", "echo", "echo", { ...echo, sum: 10 }],
    ["8", "swap", "swap", { ...echo, sum: 10 }],
    ["8", "mirror", "mirror", { ...echo, sum: 10 }],
    // Safe number and a special
    ["8", "shield", "shield", {}],
    ["8", "shield", "8", { previous: "shield" }],
    ["8", "echo", "echo", {}],
    ["8", "echo", "8", echo],
    ["8", "swap", "swap", {}],
    ["8", "shield", "shield", { sum: 13, limit: 22 }],
    ["8", "shield", "8", { sum: 13 }],
    ["3", "mirror", "mirror", { sum: 19 }],
    ["8", "mirror", "8", {}],
    // On a Mirror everything but Hallows, Shield and Mirror counts as 5
    ["3", "8", "8", { ...mirror, sum: 15 }],
    ["8", "shield", "8", mirror],
    ["8", "swap", "8", mirror],
    ["8", "echo", "8", mirror],
    ["8", "shield", "shield", { ...mirror, sum: 18 }],
    ["8", "mirror", "mirror", { ...mirror, sum: 18 }],
    ["swap", "mirror", "mirror", { ...mirror, sum: 18 }],
    ["0", "swap", "swap", { sum: 20 }],
    // Hallows and any other special
    ["hallows", "shield", "hallows", {}],
    ["hallows", "echo", "hallows", {}],
    ["hallows", "mirror", "hallows", {}],
    ["hallows", "mirror", "hallows", { sum: 16 }],
    ["hallows", "swap", "hallows", {}],
    ["hallows", "echo", "hallows", echo],
    // Special and special
    ["shield", "echo", "shield", echo],
    ["shield", "mirror", "shield", mirror],
    ["shield", "swap", "swap", {}],
    ["echo", "mirror", "mirror", echo],
    ["echo", "mirror", "mirror", { ...echo, lastNumber: null }],
    ["echo", "mirror", "echo", mirror],
    ["echo", "mirror", "echo", { lastNumber: null, previous: null }],
    ["echo", "swap", "swap", echo],
    ["echo", "swap", "echo", { previous: "swap" }],
    ["mirror", "swap", "swap", mirror],
    ["mirror", "swap", "mirror", { previous: "swap" }],
    // Not in the tables: our priority order
    ["shield", "echo", "shield", {}],
    ["shield", "mirror", "shield", {}],
    ["echo", "mirror", "mirror", {}],
    ["mirror", "swap", "mirror", { sum: 19 }],
    ["mirror", "shield", "shield", { sum: 16 }],
];
for (const [a, b, expected, change] of cases)
    test(`${a} or ${b} -> ${expected} ${JSON.stringify(change)}`, () => {
        const table = { ...base, ...change };
        table.previous = table.previous && card(table.previous);
        assert.equal(chooseCard([card(a), card(b)], table).name, expected);
        assert.equal(chooseCard([card(b), card(a)], table).name, expected);
    });

// [bot, held longest, drawn last, expected choice, table]
const styles = [
    ["crookshanks", "8", "hallows", "hallows", {}],
    ["crookshanks", "8", "mirror", "mirror", {}],
    ["crookshanks", "8", "swap", "8", { sum: 12 }], // 20 is close to the limit
    ["crookshanks", "3", "8", "8", {}],
    ["dobby", "3", "swap", "3", {}],
    ["dobby", "echo", "3", "3", {}],
    ["dobby", "hallows", "3", "3", {}],
    ["dobby", "3", "8", "8", {}],
    ["trevor", "3", "6", "3", {}],
    ["trevor", "3", "8", "8", {}],
    ["trevor", "3", "swap", "3", {}],
    ["trevor", "swap", "3", "swap", {}],
];
for (const [bot, a, b, expected, change] of styles)
    test(`${bot}: ${a}, then ${b} -> ${expected} ${JSON.stringify(change)}`, () => {
        const table = { ...base, ...change, previous: card("5") };
        assert.equal(chooseCard([card(a), card(b)], table, bot).name, expected);
    });

test("every bot hits the limit and never busts when it can avoid it", () => {
    for (const bot of BOTS)
        for (const [a, b, expected, sum] of [
            ["3", "8", "3", 18], ["3", "8", "8", 13], ["3", "8", "3", 15],
            ["swap", "8", "swap", 15], ["8", "echo", "8", 13],
        ]) {
            const table = { ...base, sum, previous: card("5") };
            assert.equal(chooseCard([card(a), card(b)], table, bot).name, expected);
            assert.equal(chooseCard([card(b), card(a)], table, bot).name, expected);
        }
});

test("only some bots reshuffle", () => {
    const state = {
        ...createGame({ players: ["a", "b"], firstPlayer: "a", seed: 3 }),
        phase: "reshuffle",
    };
    const choices = (hand) => {
        state.players[0].hand = hand.map(card);
        return BOTS.map((bot) => chooseAction(state, bot).reshuffle);
    };
    assert.deepEqual(choices(["3", "8"]), [true, true, true, false]);
    assert.deepEqual(choices(["3", "swap"]), [false, false, true, false]);
});

test("the bots ignore hidden cards", () => {
    const state = createGame({ players: ["a", "b"], firstPlayer: "a", seed: 3 });
    const choose = () => BOTS.map((bot) => chooseAction(state, bot));
    const choice = choose();
    state.players[1].hand.reverse();
    state.players[1].deck.reverse();
    state.players[0].deck.reverse();
    state.leftover.reverse();
    assert.deepEqual(choose(), choice);
});

test("bots play full games to the end", () => {
    for (const count of [2, 3, 4])
        for (let seed = 1; seed <= 10; seed++) {
            let state = createGame({
                players: ["a", "b", "c", "d"].slice(0, count),
                seed,
            });
            for (let i = 0; i < 20000 && state.phase !== "over"; i++)
                state = applyAction(state, chooseAction(state, BOTS[state.current])).state;
            assert.equal(state.phase, "over", `${count} players, seed ${seed}`);
        }
});
