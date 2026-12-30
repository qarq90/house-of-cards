// Seeded randomness (mulberry32). The seed lives in the game state, so the same
// seed and the same moves always replay the same game.
export function random(state) {
    state.rng = (state.rng + 0x6d2b79f5) >>> 0;
    let t = state.rng;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

export function randomInt(state, max) {
    return Math.floor(random(state) * max);
}

export function shuffle(state, cards) {
    for (let i = cards.length - 1; i > 0; i--) {
        const j = randomInt(state, i + 1);
        [cards[i], cards[j]] = [cards[j], cards[i]];
    }
}
