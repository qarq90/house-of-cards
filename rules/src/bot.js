// A bot that follows the decision tables in misc/bot_choices_*.md. It only uses
// what a real player can see: its own hand, the sum and the cards on the table.

import { SPECIAL_PRIORITY } from "./cards.js";
import { legalActions } from "./game.js";

export function chooseAction(state) {
    const actions = legalActions(state);
    if (actions.length === 0) return null;
    const { hand } = state.players[state.current];
    if (state.phase === "reshuffle") {
        // The tables don't cover this: swap a hand of plain numbers for a new one.
        const reshuffle = hand.every((card) => card.type === "number");
        return actions.find((action) => action.reshuffle === reshuffle);
    }
    const card = chooseCard(hand, visibleTable(state));
    return actions.find((action) => action.cardId === card.id);
}

function visibleTable(state) {
    const { sum, limit, multiplier, lastNumber, discard } = state;
    // The first discard is the starting card, which nobody played.
    const previous = discard.length > 1 ? discard.at(-1) : null;
    return { sum, limit, multiplier, lastNumber, previous };
}

export function chooseCard(hand, table) {
    if (hand.length < 2) return hand[0];
    const [a, b] = hand;
    const sumA = sumAfter(a, table);
    const sumB = sumAfter(b, table);

    // Hallows beats any other special, but is kept while a number is safe.
    const hallows = hand.find((card) => card.name === "hallows");
    if (hallows) {
        const other = hallows === a ? b : a;
        const safe = sumAfter(other, table) <= table.limit;
        return other.type === "number" && safe ? other : hallows;
    }

    if (sumA === table.limit) return a;
    if (sumB === table.limit) return b;

    // Never bust when the other card is safe; if both bust, take the smaller
    // penalty.
    const bustA = sumA > table.limit;
    const bustB = sumB > table.limit;
    if (bustA && bustB)
        return penalty(a, table) <= penalty(b, table) ? a : b;
    if (bustA) return b;
    if (bustB) return a;

    if (a.type === "number" && b.type === "number")
        return a.value >= b.value ? a : b;
    if (a.type === "special" && b.type === "special")
        return chooseSpecial(a, b, table);
    return a.type === "number"
        ? chooseNumberOrSpecial(a, b, table)
        : chooseNumberOrSpecial(b, a, table);
}

// Both cards are safe to play here.
function chooseNumberOrSpecial(number, special, table) {
    if (table.multiplier > 1) return number; // make use of the Echo
    if (special.name === "swap" || special.name === "echo") return special;
    if (special.name === "shield")
        return table.previous?.name === "shield" ? number : special;
    return number; // Mirror is kept for when the number would bust
}

function chooseSpecial(a, b, table) {
    const pair = [a, b];
    const find = (name) => pair.find((card) => card.name === name);
    const previous = table.previous?.name;

    if (find("shield") && find("swap")) return find("swap");
    if (find("echo") && !find("shield") && a.name !== b.name) {
        // Echo with Mirror or Swap: don't stack Echoes.
        if (table.multiplier > 1) return a.name === "echo" ? b : a;
        if (find("mirror") && table.lastNumber === null) return find("echo");
    }
    // Don't repeat a Mirror that was just played.
    if (find("mirror") && !find("shield") && previous === "mirror")
        return a.name === "mirror" ? b : a;

    const rank = (card) => SPECIAL_PRIORITY.indexOf(card.name);
    return rank(a) <= rank(b) ? a : b;
}

function sumAfter(card, table) {
    if (card.type === "number") return table.sum + card.value * table.multiplier;
    if (card.name === "hallows") return table.limit;
    if (card.name === "mirror") return table.sum + (table.lastNumber ?? 0);
    return table.sum;
}

function penalty(card, table) {
    return card.name === "mirror" ? (table.lastNumber ?? 0) : card.value;
}
