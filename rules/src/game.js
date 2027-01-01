// House of Cards rules. No graphics, timers or input here.
//
//   let state = createGame({ players: ["me", "hedwig"] });
//   const { state: next, events } = applyAction(state, legalActions(state)[0]);
//
// State is plain JSON and is never changed in place. Events describe what
// happened, in order, for a front end to animate. In every pile, index 0 is
// the top.

import { createDeck } from "./cards.js";
import { randomInt, shuffle } from "./random.js";

export const HAND_SIZE = 2;
export const LIMIT_DRAW = 2;
export const MAX_DEALT = 59;
// Nobody can hold more than this many times the cards they were dealt, hand
// and deck together: 20 cards in a game with four.
export const MAX_CARDS_FACTOR = 2;

export const DEFAULTS = {
    2: { limit: 21, cardsPerPlayer: 10 },
    3: { limit: 23, cardsPerPlayer: 10 },
    4: { limit: 31, cardsPerPlayer: 10 },
    // One deck has to do for everyone, so bigger games deal fewer cards.
    5: { limit: 47, cardsPerPlayer: 9 },
    6: { limit: 53, cardsPerPlayer: 8 },
    7: { limit: 53, cardsPerPlayer: 7 },
    8: { limit: 53, cardsPerPlayer: 6 },
};

export function createGame({
    players,
    limit,
    cardsPerPlayer,
    firstPlayer,
    seed = Math.floor(Math.random() * 4294967296),
}) {
    if (!Array.isArray(players) || !DEFAULTS[players.length])
        throw new Error("House of Cards needs 2 to 8 players");
    if (new Set(players).size !== players.length)
        throw new Error("Player ids must be unique");

    limit ??= DEFAULTS[players.length].limit;
    cardsPerPlayer ??= DEFAULTS[players.length].cardsPerPlayer;

    // A starting card can be a 9, so the limit has to be above that.
    if (!Number.isInteger(limit) || limit < 10)
        throw new Error("Limit must be a whole number of at least 10");
    if (!Number.isInteger(cardsPerPlayer) || cardsPerPlayer < HAND_SIZE)
        throw new Error(`Each player needs at least ${HAND_SIZE} cards`);
    if (cardsPerPlayer * players.length > MAX_DEALT)
        throw new Error(`At most ${MAX_DEALT} cards can be dealt in total`);
    if (firstPlayer !== undefined && !players.includes(firstPlayer))
        throw new Error(`Unknown first player: ${firstPlayer}`);

    const state = {
        limit,
        maxCards: cardsPerPlayer * MAX_CARDS_FACTOR,
        rng: seed >>> 0,
        phase: "play", // "play" | "reshuffle" | "over"
        round: 0,
        sum: 0,
        multiplier: 1, // doubled by each Echo
        lastNumber: null, // what the last number counted as, for Mirror
        mirrored: null, // what a waiting Mirror makes the next card count as
        current: 0,
        players: [],
        leftover: createDeck(),
        discard: [],
        rankings: [],
    };

    shuffle(state, state.leftover);
    state.players = players.map((id) => {
        const cards = state.leftover.splice(0, cardsPerPlayer);
        return { id, hand: cards.splice(0, HAND_SIZE), deck: cards };
    });
    state.current =
        firstPlayer === undefined
            ? randomInt(state, players.length)
            : players.indexOf(firstPlayer);
    startRound(state, []);
    return state;
}

export function currentPlayer(state) {
    return state.phase === "over" ? null : state.players[state.current].id;
}

export function legalActions(state) {
    const player = state.players[state.current];
    if (state.phase === "play")
        return player.hand.map((card) => ({
            type: "play",
            player: player.id,
            cardId: card.id,
        }));
    if (state.phase === "reshuffle")
        return [true, false].map((reshuffle) => ({
            type: "reshuffle",
            player: player.id,
            reshuffle,
        }));
    return [];
}

export function applyAction(previous, action) {
    if (previous.phase === "over") throw new Error("The game is over");
    if (action.type !== previous.phase)
        throw new Error(`Expected a "${previous.phase}" action`);
    if (action.player !== currentPlayer(previous))
        throw new Error(`It is not ${action.player}'s turn`);

    const state = structuredClone(previous);
    const events = [];
    if (action.type === "play") playCard(state, action.cardId, events);
    else resolveReshuffle(state, action.reshuffle, events);
    return { state, events };
}

function playCard(state, cardId, events) {
    const player = state.players[state.current];
    const index = player.hand.findIndex((card) => card.id === cardId);
    if (index === -1) throw new Error(`${cardId} is not in ${player.id}'s hand`);

    const [card] = player.hand.splice(index, 1);
    state.discard.push(card);
    events.push({ type: "played", player: player.id, card });

    let penalty = card.value;
    const count = (value) => {
        state.sum += value * state.multiplier; // a Mirror leaves no Echo
        state.multiplier = 1;
        state.mirrored = null;
        state.lastNumber = value;
        penalty = value;
    };

    if (card.name === "hallows") {
        state.sum = state.limit;
        state.multiplier = 1;
        state.mirrored = null;
    } else if (card.name === "shield") {
        const cancelled =
            state.multiplier > 1 ? "echo" : state.mirrored !== null ? "mirror" : null;
        state.multiplier = 1;
        state.mirrored = null;
        events.push({ type: "shielded", player: player.id, cancelled });
    } else if (card.name === "mirror") {
        // It uses up any Echo. Two Mirrors cancel each other. With no number
        // yet, there is nothing to copy.
        state.multiplier = 1;
        state.mirrored = state.mirrored === null ? state.lastNumber : null;
    } else if (state.mirrored !== null) {
        // Even an Echo or a Swap turns into the number, and loses its effect.
        count(state.mirrored);
    } else if (card.type === "number") {
        count(card.value);
    } else if (card.name === "echo") {
        state.multiplier *= 2;
    } else if (card.name === "swap") {
        swapWithDeck(player, events);
    }
    events.push({
        type: "sum",
        sum: state.sum,
        multiplier: state.multiplier,
        mirrored: state.mirrored,
    });

    if (state.sum >= state.limit) {
        endRound(state, player, penalty, events);
        return;
    }
    refillHand(player, events);
    finishIfEmpty(state, player, events);
    if (state.phase !== "over") advanceTurn(state);
}

function swapWithDeck(player, events) {
    if (player.hand.length === 0 || player.deck.length === 0) return;
    const fromHand = player.hand.pop();
    const fromDeck = player.deck.shift();
    player.hand.push(fromDeck);
    player.deck.push(fromHand);
    events.push({ type: "swapped", player: player.id, fromHand, fromDeck });
}

function endRound(state, player, penalty, events) {
    const bust = state.sum > state.limit;
    events.push({ type: bust ? "bust" : "limitHit", player: player.id });

    // The round's cards go under the leftover deck before anyone draws, so a
    // draw can only reach them once the leftover deck itself has run out.
    state.leftover.push(...state.discard.splice(0));

    if (bust) drawFromLeftover(state, player, penalty, events);
    else
        for (const other of activePlayers(state))
            if (other !== player)
                drawFromLeftover(state, other, LIMIT_DRAW, events);

    finishIfEmpty(state, player, events);
    if (state.phase === "over") return;
    if (isFinished(player)) {
        advanceTurn(state);
        startRound(state, events);
    } else if (player.deck.length === 0) {
        startRound(state, events); // nothing to reshuffle
    } else {
        state.phase = "reshuffle";
    }
}

function resolveReshuffle(state, reshuffle, events) {
    if (typeof reshuffle !== "boolean")
        throw new Error("reshuffle must be true or false");
    const player = state.players[state.current];
    if (reshuffle) {
        player.deck.push(...player.hand.splice(0));
        shuffle(state, player.deck);
        events.push({ type: "reshuffled", player: player.id });
    }
    refillHand(player, events);
    state.phase = "play";
    startRound(state, events);
}

function startRound(state, events) {
    // Penalties can empty the leftover deck; the round then starts at 0.
    const index = randomInt(state, state.leftover.length);
    const card = state.leftover.splice(index, 1)[0] ?? null;
    if (card) state.discard.push(card);
    state.round++;
    // A special starting card counts as 0 and has no effect.
    state.sum = card?.value ?? 0;
    state.lastNumber = card?.type === "number" ? card.value : null;
    state.multiplier = 1;
    state.mirrored = null;
    events.push({
        type: "roundStarted",
        round: state.round,
        card,
        sum: state.sum,
        player: currentPlayer(state),
    });
}

function drawFromLeftover(state, player, count, events) {
    const held = player.hand.length + player.deck.length;
    const room = Math.max(0, state.maxCards - held);
    const cards = state.leftover.splice(0, Math.min(count, room));
    player.deck.push(...cards);
    events.push({
        type: "penalty",
        player: player.id,
        count: cards.length,
        full: count > room, // the maximum spared them some cards
    });
}

function refillHand(player, events) {
    const count = Math.max(0, HAND_SIZE - player.hand.length);
    const cards = player.deck.splice(0, count);
    if (cards.length === 0) return;
    player.hand.push(...cards);
    events.push({ type: "drew", player: player.id, cards });
}

function isFinished(player) {
    return player.hand.length === 0 && player.deck.length === 0;
}

function activePlayers(state) {
    return state.players.filter((player) => !isFinished(player));
}

function finishIfEmpty(state, player, events) {
    if (!isFinished(player)) return;
    state.rankings.push(player.id);
    events.push({
        type: "finished",
        player: player.id,
        place: state.rankings.length,
    });
    const remaining = activePlayers(state);
    if (remaining.length === 1) {
        state.rankings.push(remaining[0].id);
        state.phase = "over";
        events.push({ type: "gameOver", rankings: [...state.rankings] });
    }
}

function advanceTurn(state) {
    do state.current = (state.current + 1) % state.players.length;
    while (isFinished(state.players[state.current]));
}
