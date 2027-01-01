# House of Cards rules

The game rules on their own: no graphics, timers or input, and no dependencies.
Any front end can use them, and the tests double as a spec for a port to
another language.

Run the tests with `npm test` (needs Node 22 or newer).

```js
import { createGame, legalActions, applyAction } from "./src/index.js";

let state = createGame({ players: ["me", "hedwig"], limit: 21, seed: 7 });
const { state: next, events } = applyAction(state, legalActions(state)[0]);
```

`state` is plain JSON and holds every card, so a front end must hide the other
players' hands and decks itself. `events` lists what happened, in order, for
animations. The same seed and moves always replay the same game.

## Specials

Highest priority first. All are worth 0 themselves.

| Special | Effect |
| --- | --- |
| Hallows | Hits the limit at once. Nothing cancels it. |
| Shield | Cancels every active Echo, or a waiting Mirror. Otherwise does nothing. |
| Mirror | Adds nothing itself. Whatever is played next counts as the last number: after a 5 and a Mirror, a 9 counts as 5. An Echo or Swap also turns into that number and loses its own effect. A second Mirror cancels both. The starting card counts as the last number if none has been played yet; if it is a special, there is nothing to copy. Uses up any active Echo, so the next card is not doubled. |
| Echo | Doubles the next number. Echoes stack: x2, x4, x8. |
| Swap | Trades your other hand card for the top of your deck. The old card goes under the deck, so you end up holding two new cards. |

Echo stays active through a Swap. A card changed by a Mirror is that number for the next Mirror too.
Both end with the round.

## Rounds

- A special starting card counts as 0 and does nothing.
- Exact limit or Hallows: the others draw 2, and that player may reshuffle.
- Bust: draw the printed number of the card (on a Mirror, the number it counted
  as), then you may reshuffle.
- Whoever hit the limit, busted or played Hallows starts the next round. If that
  was their last card, the next player clockwise starts.
- The house effect is left out.
- Play goes on for 2nd and 3rd place until one player is left.
- Default limits are 21, 23 and 31 for 2, 3 and 4 players, with 10 cards each. For 5
  to 8 players they are 47, 53, 53 and 53, with 9, 8, 7 and 6 cards.
- Nobody can hold more than twice the cards they were dealt, hand and deck together
  (`maxCards`): 20 with up to four players, then 18, 16, 14 and 12. Penalty cards past
  that stay in the leftover deck, and the `penalty` event says `full`.

## Filled-in gaps

The written rules don't cover these, so they are open to change:

- After playing, you draw back up to two cards. This matters when you were down
  to one card and then received penalty cards.
- Penalty cards go to the bottom of your deck.
- With more cards each than the default, the leftover deck can run out. Draws then
  continue into the finished round's discards. If those run out too, the round
  starts at 0.

## Differences from the web game

- The web game replaces the leftover deck with the round's discards after every
  exact hit or bust, so the rest of the leftover deck disappears. Here all 100
  cards stay in play.
- In the web game a Mirror adds the last number itself, Shield blocks the next
  Mirror, and Echoes don't stack.
- In the web game Hallows passes the start to the next player and gives no
  reshuffle.

## Bots

`chooseAction(state, bot)` plays a turn for one of four bots. They only look at
their own hand, the sum and the cards on the table. All of them hit the limit
when they can, and don't bust when they can avoid it. Otherwise:

| Bot | Style | Wins with all four playing |
| --- | --- | --- |
| `hedwig` | Follows `misc/bot_choices_*.md`. The default. | 24.0% |
| `crookshanks` | Plays Hallows and other specials at once, and jumps to within 8 of the limit when it can. | 25.3% |
| `dobby` | Plays numbers and saves specials. Always reshuffles. | 27.5% |
| `trevor` | Plays the card held longest, unless two numbers differ by more than 3: then the higher. Never reshuffles. | 23.3% |

The wins are from 2,400 games. Head to head, the biggest gap is Dobby
beating Trevor 55% of the time. Measure it again with
`node scripts/balance.js [games]`.

Where Hedwig's tables are silent, it uses the priority order above, with these
additions:

- If both cards bust, it takes the smaller penalty.
- On a waiting Mirror it plays a number if that is safe, and keeps its specials.
- It keeps Hallows and Mirror while a number is safe to play.
- When allowed to reshuffle, it does so only if its hand is all numbers.

Measure game length with
`node scripts/measure.js <players> <limit> <cards each> [games] [random seats]`.
Median turns over 300 games between Hedwigs, 10 cards each:

| Players | Limit | Until someone wins | Until one player is left |
| --- | --- | --- | --- |
| 2 | 19 | 34 | 34 |
| 2 | 21 | 29 | 29 |
| 3 | 21 | 58 | 102 |
| 3 | 23 | 52 | 78 |
| 4 | 27 | 78 | 138 |
| 4 | 31 | 66 | 107 |

With five or more players, 300 games each. These limits were measured before the
highest one became 53. Lower limits take longer:

| Players | Limit | Cards | Until someone wins | Until one player is left |
| --- | --- | --- | --- | --- |
| 5 | 45 | 9 | 59 | 99 |
| 6 | 59 | 8 | 57 | 106 |
| 7 | 75 | 7 | 52 | 103 |
| 8 | 89 | 6 | 42 | 103 |

Eight players with 10 cards and a limit of 31 would need more than 700 turns.
