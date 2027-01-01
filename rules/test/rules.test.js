import test from "node:test";
import assert from "node:assert/strict";
import { readFileSync, existsSync } from "node:fs";
import {
    SPECIAL_PRIORITY,
    applyAction,
    createDeck,
    createGame,
    currentPlayer,
    legalActions,
} from "../src/index.js";

const deck = createDeck();
const byId = new Map(deck.map((card) => [card.id, card]));

// Builds an exact position. Cards not mentioned go to the leftover deck.
// "7" means any 7 and "echo" any Echo; each use takes a different copy.
function setup({
    hands,
    decks = [],
    start = "0",
    limit = 21,
    leftover,
    ...options
}) {
    const state = createGame({
        players: ["a", "b", "c", "d"].slice(0, hands.length),
        firstPlayer: "a",
        seed: 1,
        limit,
        ...options,
    });
    const pool = createDeck();
    const take = (name) => {
        const i = pool.findIndex((c) => c.name === name);
        assert.notEqual(i, -1, `no ${name} left`);
        return pool.splice(i, 1)[0];
    };
    const startCard = take(start);
    state.discard = [startCard];
    state.sum = startCard.value;
    state.lastNumber = startCard.type === "number" ? startCard.value : null;
    state.players.forEach((p, i) => {
        p.hand = hands[i].map(take);
        p.deck = (decks[i] ?? []).map(take);
    });
    state.leftover = leftover ? leftover.map(take) : pool;
    return state;
}

function play(state, name) {
    const player = state.players[state.current];
    const card = player.hand.find((c) => c.name === name);
    assert.ok(card, `${player.id} does not hold ${name}`);
    return applyAction(state, {
        type: "play",
        player: player.id,
        cardId: card.id,
    });
}

// Two players take turns playing the listed cards; returns the final state.
function playAll(names, options = {}) {
    const hands = [[], []];
    names.forEach((name, i) => hands[i % 2].push(name));
    hands.forEach((hand) => hand.push("0")); // so that nobody runs out
    let state = setup({ hands, limit: 99, ...options });
    for (const name of names) state = play(state, name).state;
    return state;
}

const names = (cards) => cards.map((c) => c.name);
const total = (p) => p.hand.length + p.deck.length;
const cardCount = (s) =>
    s.leftover.length +
    s.discard.length +
    s.players.reduce((n, p) => n + total(p), 0);

test("deck: 100 unique cards that match the web game's data and art", () => {
    const data = JSON.parse(
        readFileSync(
            new URL("../../static/data/all_cards.json", import.meta.url),
        ),
    );
    assert.equal(byId.size, 100);
    assert.deepEqual(
        deck.map((c) => `/static/cards/${c.id}.png`).sort(),
        data.map((c) => c.src).sort(),
    );
    for (const { src, value, house } of data) {
        const card = byId.get(src.split("/").pop().replace(".png", ""));
        assert.equal(card.value, value);
        assert.equal(card.house, house);
        assert.ok(existsSync(new URL(`../..${src}`, import.meta.url)));
    }
});

test("setup: deals cards and starts round 1", () => {
    for (const [count, limit, cards, most] of [
        [2, 21, 10, 20], [3, 23, 10, 20], [4, 31, 10, 20],
        [5, 47, 9, 18], [6, 53, 8, 16], [7, 53, 7, 14], [8, 53, 6, 12],
    ]) {
        const s = createGame({
            players: [..."abcdefgh"].slice(0, count),
            seed: 5,
        });
        assert.equal(s.limit, limit);
        assert.equal(s.maxCards, most);
        assert.equal(s.round, 1);
        assert.equal(s.discard.length, 1);
        assert.equal(s.sum, s.discard[0].value);
        for (const p of s.players) {
            assert.equal(p.hand.length, 2);
            assert.equal(p.deck.length, cards - 2);
        }
        assert.equal(cardCount(s), 100);
    }
});

test("setup: rejects invalid options", () => {
    const bad = [
        { players: ["a"] },
        { players: [..."abcdefghi"] },
        { players: ["a", "a"] },
        { players: ["a", "b"], limit: 9 },
        { players: ["a", "b"], cardsPerPlayer: 1 },
        { players: ["a", "b", "c", "d"], cardsPerPlayer: 15 }, // 60 dealt
        { players: ["a", "b"], firstPlayer: "z" },
    ];
    for (const options of bad) assert.throws(() => createGame(options));
});

// [cards played in turn, resulting sum, starting card]
const combinations = [
    // Numbers and Echo
    [["5", "3"], 8],
    [["echo", "5"], 10],
    [["echo", "5", "3"], 13],
    [["echo", "echo", "5"], 20],
    [["echo", "echo", "echo", "5"], 40],
    [["echo", "swap", "5"], 10],
    // Mirror: the next card counts as the last number
    [["6", "mirror"], 6],
    [["6", "mirror", "9"], 12],
    [["6", "mirror", "9", "3"], 15],
    [["6", "mirror", "9", "mirror", "8"], 18], // the 9 was a 6
    [["6", "mirror", "echo"], 12],
    [["6", "mirror", "echo", "5"], 17],
    [["6", "mirror", "swap"], 12],
    [["6", "mirror", "mirror"], 6],
    [["6", "mirror", "mirror", "5"], 11],
    [["6", "mirror", "mirror", "mirror", "5"], 12],
    [["6", "echo", "mirror"], 6],
    [["6", "echo", "mirror", "5"], 12],
    [["6", "echo", "mirror", "echo", "5"], 17],
    [["6", "echo", "echo", "mirror", "5"], 12],
    [["6", "echo", "mirror", "mirror", "5"], 11],
    [["echo", "7", "mirror", "3"], 21],
    [["6", "swap", "mirror", "5"], 12],
    [["mirror", "3"], 12, "6"],
    [["mirror", "3"], 3, "echo"],
    [["echo", "mirror", "5"], 5, "swap"],
    // Shield
    [["6", "shield", "5"], 11],
    [["echo", "shield", "5"], 5],
    [["echo", "echo", "shield", "5"], 5],
    [["echo", "swap", "shield", "5"], 5],
    [["6", "mirror", "shield"], 6],
    [["6", "mirror", "shield", "5"], 11],
    [["6", "mirror", "shield", "shield", "5"], 11],
    [["6", "echo", "mirror", "shield", "5"], 11],
    [["6", "mirror", "echo", "shield", "5"], 17],
    [["6", "shield", "mirror", "3"], 12],
    [["shield", "echo", "5"], 10],
    [["shield", "shield", "echo", "5"], 10],
    [["5", "swap", "swap", "3"], 8],
    // Special starting cards count as 0 and do nothing
    ...SPECIAL_PRIORITY.map((name) => [["5"], 5, name]),
];
for (const [cards, sum, start = "0"] of combinations)
    test(`${start} + ${cards.join(", ")} = ${sum}`, () => {
        assert.equal(playAll(cards, { start }).sum, sum);
    });

test("Hallows ends the round whatever came before it", () => {
    for (const before of [
        [],
        ["6"],
        ["echo"],
        ["6", "mirror"],
        ["shield"],
        ["swap"],
    ]) {
        const s = playAll([...before, "hallows"], {
            decks: [["1"], ["1"]],
        });
        assert.equal(s.phase, "reshuffle");
        assert.equal(s.sum, s.limit);
    }
});

for (const [label, start, hand] of [
    ["exact hit", "9", "2"],
    ["Hallows", "9", "hallows"],
])
    test(`${label}: others draw 2 and the same player starts`, () => {
        const limit = 11;
        const before = setup({
            hands: [[hand, "1"], ["1", "1"], ["1", "1"]],
            decks: [["3", "4"], ["3"], ["3"]],
            start,
            limit,
        });
        const { state, events } = play(before, hand);
        assert.ok(events.some((e) => e.type === "limitHit"));
        assert.deepEqual(state.players.map(total), [3, 5, 5]);
        assert.equal(state.phase, "reshuffle");

        const next = applyAction(state, {
            type: "reshuffle",
            player: "a",
            reshuffle: false,
        }).state;
        assert.equal(currentPlayer(next), "a");
        assert.equal(next.round, before.round + 1);
        assert.deepEqual(names(next.players[0].hand), ["1", "3"]);
    });

// [cards played in turn, limit, expected penalty]
for (const [cards, limit, penalty] of [
    [["9", "8"], 16, 8],
    [["9", "echo", "8"], 24, 8],
    [["9", "mirror", "2"], 16, 9],
    [["9", "mirror", "swap"], 16, 9],
    [["9", "echo", "mirror", "2"], 16, 9],
])
    test(`bust with ${cards.join(", ")}: draw ${penalty} and start again`, () => {
        const s = playAll(cards, { limit });
        const buster = s.players[(cards.length - 1) % 2];
        assert.equal(s.sum > s.limit, true);
        assert.equal(currentPlayer(s), buster.id);
        assert.equal(buster.deck.length, penalty);
    });

test("a Swap that a Mirror turns into a number swaps nothing", () => {
    const before = setup({
        hands: [["mirror", "1"], ["swap", "2"]],
        decks: [["3"], ["4", "5"]],
        start: "6",
    });
    const { state } = play(play(before, "mirror").state, "swap");
    assert.equal(state.sum, 12);
    assert.deepEqual(names(state.players[1].hand), ["2", "4"]);
});

test("a card that a Mirror counts as the right number hits the limit", () => {
    const s = playAll(["9", "mirror", "2"], { limit: 18 });
    assert.equal(s.round, 2);
    assert.equal(s.players[0].deck.length, 0);
    assert.equal(s.players[1].deck.length, 2);
});

test("a new round clears Echo, and the discards go back to the leftover deck", () => {
    let s = setup({
        hands: [["echo", "echo", "hallows"], ["0", "0"]],
        decks: [["1"], []],
    });
    s = play(s, "echo").state;
    s = play(s, "0").state;
    s = play(s, "echo").state;
    s = play(s, "0").state;
    assert.equal(s.phase, "over"); // b ran out of cards

    s = setup({
        hands: [["echo", "1"], ["hallows", "1"]],
        decks: [["1"], ["1"]],
    });
    s = play(s, "echo").state;
    s = play(s, "hallows").state;
    s = applyAction(s, {
        type: "reshuffle",
        player: "b",
        reshuffle: false,
    }).state;
    assert.equal(s.multiplier, 1);
    assert.equal(s.discard.length, 1);
    assert.equal(cardCount(s), 100);
});

test("reshuffle keeps the same cards and deals a new hand of two", () => {
    const before = play(
        setup({ hands: [["hallows", "1"], ["1", "1"]], decks: [["2", "3", "4", "5"]] }),
        "hallows",
    ).state;
    const ids = (p) => [...p.hand, ...p.deck].map((c) => c.id).sort();
    const { state } = applyAction(before, {
        type: "reshuffle",
        player: "a",
        reshuffle: true,
    });
    assert.deepEqual(ids(state.players[0]), ids(before.players[0]));
    assert.equal(state.players[0].hand.length, 2);
});

test("Swap: the old card goes under the deck and two new cards are held", () => {
    const s = play(
        setup({
            hands: [["swap", "1"], ["0", "0"]],
            decks: [["2", "3"]],
        }),
        "swap",
    ).state;
    assert.deepEqual(names(s.players[0].hand), ["2", "3"]);
    assert.deepEqual(names(s.players[0].deck), ["1"]);
});

test("Swap does nothing without a deck or a second hand card", () => {
    let s = play(setup({ hands: [["swap", "1"], ["0", "0"]] }), "swap").state;
    assert.deepEqual(names(s.players[0].hand), ["1"]);
    s = play(
        setup({ hands: [["swap"], ["0", "0"]], decks: [["2", "3", "4"]] }),
        "swap",
    ).state;
    assert.deepEqual(names(s.players[0].hand), ["2", "3"]);
});

test("finishing: turns skip finished players and rankings are in order", () => {
    let s = setup({ hands: [["1"], ["1"], ["1", "1"]] });
    s = play(s, "1").state;
    assert.deepEqual(s.rankings, ["a"]);
    assert.equal(currentPlayer(s), "b");
    s = play(s, "1").state;
    assert.equal(s.phase, "over");
    assert.deepEqual(s.rankings, ["a", "b", "c"]);
    assert.deepEqual(legalActions(s), []);
});

test("finishing on Hallows: the next player starts the round", () => {
    const s = play(
        setup({ hands: [["hallows"], ["1", "1"], ["1", "1"]] }),
        "hallows",
    ).state;
    assert.deepEqual(s.rankings, ["a"]);
    assert.equal(s.phase, "play");
    assert.equal(currentPlayer(s), "b");
    assert.equal(s.round, 2);
});

test("busting with your last card keeps you in the game", () => {
    const s = play(
        setup({ hands: [["5"], ["1", "1"]], start: "9", limit: 10 }),
        "5",
    ).state;
    assert.deepEqual(s.rankings, []);
    assert.equal(total(s.players[0]), 5);
});

test("an exhausted leftover deck gives what it has and the game goes on", () => {
    let s = setup({
        hands: [["9", "1"], ["1", "1"]],
        start: "9",
        limit: 10,
        leftover: ["2"],
    });
    s = play(s, "9").state;
    assert.equal(total(s.players[0]), 4); // 1 kept + leftover 2 + both discards
    s = applyAction(s, {
        type: "reshuffle",
        player: "a",
        reshuffle: false,
    }).state;
    assert.equal(s.sum, 0);
    assert.equal(s.phase, "play");
});

const penalties = (events) =>
    events
        .filter((e) => e.type === "penalty")
        .map((e) => [e.player, e.count, e.full]);
const lowCards = (count) =>
    Array.from({ length: count }, (_, i) => String(1 + (i % 6)));

test("a bust never takes you over the most cards you can hold", () => {
    for (const [inDeck, count, full] of [
        [12, 7, false], // 13 left after playing, so exactly 20
        [13, 6, true],
        [18, 1, true],
    ]) {
        const { state, events } = play(
            setup({
                hands: [["7", "1"], ["0", "0"]],
                decks: [lowCards(inDeck), []],
                start: "9",
                limit: 10,
            }),
            "7",
        );
        assert.deepEqual(penalties(events), [["a", count, full]]);
        assert.equal(total(state.players[0]), 20);
        assert.equal(cardCount(state), 100);
    }
});

test("hitting the limit gives full players fewer cards or none", () => {
    const { state, events } = play(
        setup({
            hands: [["hallows", "9"], ["9", "9"], ["8", "8"], ["7", "7"]],
            decks: [["9"], lowCards(18), [...lowCards(16), "8"], ["7"]],
        }),
        "hallows",
    );
    assert.deepEqual(penalties(events), [
        ["b", 0, true],
        ["c", 1, true],
        ["d", 2, false],
    ]);
    assert.deepEqual(state.players.map(total), [2, 20, 20, 5]);
    assert.equal(cardCount(state), 100);
});

test("illegal actions are rejected and never change the state", () => {
    const s = setup({ hands: [["1", "2"], ["3", "4"]] });
    const copy = structuredClone(s);
    const cardId = s.players[0].hand[0].id;
    const bad = [
        { type: "play", player: "b", cardId: s.players[1].hand[0].id },
        { type: "play", player: "a", cardId: s.players[1].hand[0].id },
        { type: "reshuffle", player: "a", reshuffle: true },
    ];
    for (const action of bad) assert.throws(() => applyAction(s, action));
    applyAction(s, { type: "play", player: "a", cardId });
    assert.deepEqual(s, copy);
});
