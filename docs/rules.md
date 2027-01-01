# The rules

These are the rules of version 1.5. The game explains them too, with pictures,
under **How to**.

## The goal

Get rid of all your cards. The first player without any wins, and the others play
on for 2nd and 3rd place until one player is left.

## The cards

There are 100 cards in four houses: Gryffindor, Hufflepuff, Ravenclaw and
Slytherin. The house doesn't matter for the rules.

- **80 numbers:** every house has two of each number from 0 to 9.
- **20 specials:** every house has one Hallows, Shield, Mirror, Echo and Swap.
  A special is worth 0.

## Setting up

Everyone gets the same number of cards: two in the hand, and the others face down as
their own deck.
The other cards are the leftover pile. The first player is random, and turns go
clockwise.

| Players | Cards each | Most you can hold | Usual limit |
| --- | --- | --- | --- |
| 2 | 10 | 20 | 21 |
| 3 | 10 | 20 | 23 |
| 4 | 10 | 20 | 31 |
| 5 | 9 | 18 | 47 |
| 6 | 8 | 16 | 53 |
| 7 | 7 | 14 | 53 |
| 8 | 6 | 12 | 53 |

Any number of players can play to any of these limits: 21, 23, 27, 29, 31, 37, 41, 43,
47 or 53. In PvP, the host picks. A lower limit makes the match longer, most of all with
many players.

Five players or more is only for PvP. They share the same 100 cards, so everyone gets
fewer.

## A round

1. A random card from the leftover pile starts the round. A number is the first
   sum. A special does nothing here, and the sum starts at 0.
2. On your turn, play one of your two cards. A number is added to the sum.
3. Draw from your deck until you have two cards again.

You have 10 seconds for a turn. After that, one of your cards is played at
random. The guided first match has no clock until its last three cards.

A round ends in one of two ways:

| | What happens |
| --- | --- |
| **The sum is exactly the limit** | Everyone else who is still in picks up 2 cards. |
| **The sum is over the limit** (a bust) | You pick up as many cards as the number you played. An Echo doesn't make that more: a doubled 7 costs 7 cards. |

Either way you may then shuffle your hand into your deck and draw two new cards,
or keep what you have. You also start the next round. Cards you pick up go to the
bottom of your deck.

Nobody can hold more than twice the cards they started with, hand and deck
together. With four players that is 20: two in your hand and 18 in your deck. You
only pick up cards until you have that many, and the rest stay in the leftover pile.

If that was your last card, you are out unless you bust, and the next player
starts instead.

## The special cards

- **Hallows** takes the sum straight to the limit. Nothing stops it.
- **Shield** cancels every waiting Echo, or a waiting Mirror. With nothing to
  cancel, it does nothing.
- **Mirror** adds nothing itself, but makes the next card count as the last
  number. After a 5 and a Mirror, a 9 counts as 5.
- **Echo** doubles the next number. Echoes stack: two make it ×4, three ×8.
- **Swap** puts your other card at the bottom of your deck and gives you the top
  card. You draw as usual too, so you end up with two new cards.

## Special on special

What the second card does when it's played on the first one, if the last number
was a 5:

| Played | On an Echo | On a Mirror |
| --- | --- | --- |
| **Hallows** | Goes to the limit | Goes to the limit |
| **Shield** | Cancels the Echo | Cancels the Mirror |
| **Mirror** | Uses up the Echo. The next card counts as 5, not doubled. | Both Mirrors are cancelled |
| **Echo** | Stacks: the next number counts ×4 | Turns into a 5, and doubles nothing |
| **Swap** | Swaps, and the Echo keeps waiting | Turns into a 5, and swaps nothing |

A Shield or Swap leaves nothing behind, so a card played on one works as usual. A
Hallows always ends the round.

## Small print

- A Mirror can copy the card that started the round. If that was a special and no
  number has been played yet, there is nothing to copy. It still uses up an Echo.
- A card that a Mirror changed really is that number: a bust costs that many cards,
  and the next Mirror copies it.
- Echo and Mirror end with the round.
- With an empty deck there is nothing to shuffle or swap, so you keep your hand.
- When a round ends, its cards go under the leftover pile. It never runs out, because
  of the most cards everyone can hold.
- The card you just played doesn't count. With 20 cards, a bust with a 7 leaves you
  with 19, and you pick up one.

[`game-rules.md`](../game-rules.md) has the original rules on paper. The biggest
differences are Mirror, stacking Echoes, and the house effect, which is not in the
game.
