import test from "node:test";
import assert from "node:assert/strict";
import { applyAction, createGame, legalActions } from "../src/index.js";

// Plays a whole game with random legal moves, checking every step.
function randomGame(count, seed) {
    let pick = seed;
    let s = createGame({
        players: [..."abcdefgh"].slice(0, count),
        seed,
    });
    let turns = 0;
    while (s.phase !== "over" && turns < 20000) {
        const actions = legalActions(s);
        assert.ok(actions.length > 0, "a player is stuck");
        pick = (Math.imul(pick, 1103515245) + 12345) >>> 0;
        s = applyAction(s, actions[(pick >>> 16) % actions.length]).state;
        turns++;
        const all = [
            ...s.leftover,
            ...s.discard,
            ...s.players.flatMap((p) => [...p.hand, ...p.deck]),
        ];
        assert.equal(new Set(all.map((c) => c.id)).size, 100);
        assert.equal(all.length, 100);
        if (s.phase === "play") assert.ok(s.sum < s.limit);
        for (const p of s.players)
            assert.ok(p.hand.length + p.deck.length <= s.maxCards);
        assert.ok(s.leftover.length > 0, "the leftover deck ran out");
    }
    return { state: s, turns };
}

// Each player count has its own test file, so that Node runs them in parallel.
export function testRandomGames(count) {
    test(`${count} players: no card is lost or copied, and every game ends`, (t) => {
        const lengths = [];
        for (let seed = 1; seed <= 100; seed++) {
            const { state, turns } = randomGame(count, seed);
            assert.equal(state.phase, "over", `seed ${seed}`);
            assert.equal(new Set(state.rankings).size, count);
            lengths.push(turns);
        }
        lengths.sort((a, b) => a - b);
        t.diagnostic(
            `${count} players: median ${lengths[50]} turns, longest ${lengths.at(-1)}`,
        );
    });

    test(`${count} players: the same seed and moves replay the same game`, () => {
        assert.deepEqual(randomGame(count, 42), randomGame(count, 42));
    });
}
