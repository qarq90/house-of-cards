// Four bots, each with its own style. They only use what a real player can see:
// their own hand, the sum and the cards on the table.
//
// hedwig       follows the decision tables in misc/bot_choices_*.md
// crookshanks  plays Hallows and other specials at once, and jumps to just
//              below the limit so that the next player is likely to bust
// dobby        plays numbers and saves special cards, and always reshuffles
// trevor       plays the card held longest, and never reshuffles
//
// All of them hit the limit when they can, and avoid busting when they can.
// scripts/balance.js measures how often each one wins.

import { SPECIAL_PRIORITY } from "./cards.js";
import { legalActions } from "./game.js";

export const BOTS = ["hedwig", "crookshanks", "dobby", "trevor"];

export function chooseAction(state, bot = "hedwig") {
    const actions = legalActions(state);
    if (actions.length === 0) return null;
    const { hand } = state.players[state.current];
    if (state.phase === "reshuffle") {
        const reshuffle = wantsReshuffle(hand, bot);
        return actions.find((action) => action.reshuffle === reshuffle);
    }
    const card = chooseCard(hand, visibleTable(state), bot);
    return actions.find((action) => action.cardId === card.id);
}

function wantsReshuffle(hand, bot) {
    if (bot === "dobby") return true;
    if (bot === "trevor") return false;
    // The tables don't cover this: swap a hand of plain numbers for a new one.
    return hand.every((card) => card.type === "number");
}

function visibleTable(state) {
    const { sum, limit, multiplier, lastNumber, mirrored, discard } = state;
    // The first discard is the starting card, which nobody played.
    const previous = discard.length > 1 ? discard.at(-1) : null;
    return { sum, limit, multiplier, lastNumber, mirrored, previous };
}

// The first card in the hand is the one held longest.
export function chooseCard(hand, table, bot = "hedwig") {
    if (hand.length < 2) return hand[0];
    const [a, b] = hand;
    const sumA = sumAfter(a, table);
    const sumB = sumAfter(b, table);

    // Hallows beats any other special, but is kept while a number is safe.
    const hallows = hand.find((card) => card.name === "hallows");
    if (hallows) {
        if (bot === "crookshanks") return hallows;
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
        return countsAs(a, table) <= countsAs(b, table) ? a : b;
    if (bustA) return b;
    if (bustB) return a;

    if (bot === "crookshanks") return pounce(a, b, table);
    if (bot === "dobby") return saveSpecials(a, b, table);
    if (bot === "trevor") return takeItSlow(a, b, table);
    return followTables(a, b, table);
}

// In all of these, both cards are safe to play.

function pounce(a, b, table) {
    // Within 8 of the limit, the next player is likely to bust.
    const sumA = sumAfter(a, table);
    const sumB = sumAfter(b, table);
    if (Math.max(sumA, sumB) > table.limit - 9) return sumA >= sumB ? a : b;
    if (a.type === b.type) return followTables(a, b, table);
    return a.type === "special" ? a : b;
}

function saveSpecials(a, b, table) {
    if (a.type === b.type) return followTables(a, b, table);
    return a.type === "number" ? a : b;
}

function takeItSlow(a, b, table) {
    // Except that a much higher number is worth the hurry.
    const numbers = a.type === "number" && b.type === "number";
    if (numbers && Math.abs(a.value - b.value) > 3) return followTables(a, b, table);
    return a;
}

function followTables(a, b, table) {
    if (a.type === "number" && b.type === "number")
        return a.value >= b.value ? a : b;
    if (a.type === "special" && b.type === "special")
        return chooseSpecial(a, b, table);
    return a.type === "number"
        ? chooseNumberOrSpecial(a, b, table)
        : chooseNumberOrSpecial(b, a, table);
}

function chooseNumberOrSpecial(number, special, table) {
    if (table.multiplier > 1) return number; // make use of the Echo
    if (table.mirrored !== null) return number; // don't waste a special on a Mirror
    if (special.name === "swap" || special.name === "echo") return special;
    if (special.name === "shield")
        return table.previous?.name === "shield" ? number : special;
    return number; // Mirror is kept for when the number would bust
}

function chooseSpecial(a, b, table) {
    const pair = [a, b];
    const find = (name) => pair.find((card) => card.name === name);

    if (find("shield") && find("swap")) return find("swap");
    if (find("echo") && !find("shield") && a.name !== b.name) {
        // Echo with Mirror or Swap: don't stack Echoes.
        if (table.multiplier > 1) return a.name === "echo" ? b : a;
        if (find("mirror") && table.lastNumber === null) return find("echo");
    }
    // A second Mirror would cancel the one that is waiting.
    if (find("mirror") && !find("shield") && table.mirrored !== null)
        return a.name === "mirror" ? b : a;

    const rank = (card) => SPECIAL_PRIORITY.indexOf(card.name);
    return rank(a) <= rank(b) ? a : b;
}

function sumAfter(card, table) {
    if (card.name === "hallows") return table.limit;
    if (card.name === "shield" || card.name === "mirror") return table.sum;
    return table.sum + countsAs(card, table) * table.multiplier;
}

// A waiting Mirror decides what the next card counts as.
function countsAs(card, table) {
    return table.mirrored ?? card.value;
}
