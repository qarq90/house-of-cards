# How House of Cards was made

This story is put together from the [project log](../project-logs.md), the git
history and the notes from building the Godot version.

## A name and some card art

House of Cards got its name on 10 January 2026. Two days later the first cards were
designed, and the special cards came one after another: Mirror, Echo and Hallows on
the 13th, Shield and Swap on the 14th. On the 15th the cards were redrawn, and that
second design is the one you still play with.

The idea hasn't changed since. Everyone adds to one sum, everyone wants to hit the
limit, and nobody wants to go over it.

The first code followed on the 16th. It was a website, made with Flask, HTML and
JavaScript. A rules page came first, then the game pages, then the bots: Hedwig,
Crookshanks and Dobby, all borrowed from Hogwarts. On 25 January it was online,
before you could play a single match.

A day later, a small fix that says a lot about card games: the 6 and the 9 got a
line underneath. Upside down, they were the same card.

## The long fight with the logic

Then came the hard part. The fourth bot had started out as Scabbers the rat, but in
February Trevor the toad got the seat. The plan was to let all
four play each other. The log shows how that went:

| Date | From the log |
| --- | --- |
| 20 February | Logic 0.5 |
| 2 March | No Special Cards Logic 1.0 |
| 6 March | Special Cards Logic 1.5 |
| 14 March | Testing Simulation Logic Fixed |
| 17 March | Simulation Logic Completed Final |
| 24 March | Logic Bugged again |
| 28 March | Trying to fix Logic |
| 1 April | Final Logic with Turns |

"Final" lasted a week. Anyone who has written a card game will recognise this.

In between, three more special cards were drawn: Broomstick, Reverse and Hat. They
never got any rules, and their art is still in `static/cards`, waiting. More useful
were the decision tables of 15 March, which list what a bot should play in every
situation. They come back later in this story.

PvE was finished in April, version 1.0 followed on the 24th and 1.1 on the 28th.
On the list of plans, PvP got the status "Cancelled". The project went quiet.

## Starting over, from the rules

At the end of December the game came back with a new goal: turn it into a proper
game, made with a game engine. From here on it was built together with Claude Code,
an AI coding assistant.

The advice was to use Godot, but the first step had nothing to do with graphics.
In the web version, the rules, the animations and the page were tangled up in one
script of about 1,500 lines, with a copy for each number of bots. That goes a long
way to explaining March.

So the rules came out first, into a module of their own with no screen attached.
That meant answering questions the paper rules never did. What if you play an Echo
on an Echo? Which special is the strongest? Does the game stop at the first winner?
Each answer became a test.

It also turned up bugs that had been there all along. After every hit or bust, the
rest of the leftover pile silently disappeared. And going bust with a Mirror cost
nothing.

## Letting the bots decide

The decision tables from March now became a real bot, and that bot became a
measuring tool. It played hundreds of matches in seconds and showed something
the paper rules could not: with four players and a limit of 27, a match took about 150
turns. A limit of 31 brought that down to 111, so 31 became the usual one. A limit
of 19 with four players took more than a thousand, so the game doesn't offer it.

Swap was saved in the same stage. For a moment the plan was to put the old card on
*top* of your deck. Then you would draw it straight back, and the card would do
nothing at all. It goes to the bottom now.

## One long day in Godot

On 31 December, the rules were ported to Godot and the table was built: a ring that
fills up as the sum grows, and players in corners that light up when it's their turn.
To be sure the port was right, it had to replay recorded games from the JavaScript
version, step by step, without a single difference.

After that, things moved quickly:

- **Sound.** All of it comes from a script. The notes climb as the sum gets closer to
  the limit, so you can hear trouble coming.
- **A click that did nothing.** The first Windows build needed a double-click to play
  a card. Nobody expects that, so one click became enough.
- **The game that closed itself.** It seemed to crash while dragging a card. It
  turned out to be a test script, politely closing its own windows after twenty
  seconds, including the one somebody was playing in.
- **Bots with a character.** Hedwig goes by the book, Crookshanks pounces, Dobby
  hoards and Trevor takes his time. They played 2,400 matches to check that none of
  them was much better than the rest.
- **A new look.** The menus took their style from the cards: dark, square, with two
  coloured corners.

## PvP, no longer cancelled

First, PvP meant passing one computer around. That worked, but it wasn't what
anyone wanted. The better idea came from Counter-Strike: a list of games, a lobby,
and everyone on their own screen. Within a day it was replaced by real network play,
with a 10-second clock for people who think too long.

Then it had to fit on a phone. The first try had black bars and tiny text. The second
filled the screen, and led to a zoom setting for everyone. After a test on a real
phone, the verdict was short: it all works.

## Mirror, once more

The last big change went back to one of the first cards. A guided first match had just
been added, with a Mirror that did what the paper rules said: add the last number
again.

But that wasn't what the card was meant to be. A mirror should change what the *next*
player sees. Play it on a 5, and their proud 9 is a 5 too. So Mirror was rewritten in
the rules, the bots, the tutorial and the rules page.

In March, a change like that would have meant weeks of "Logic Bugged again". This time
it took part of an afternoon, because the tests pointed at everything that no longer
matched.

## What could come next

None of this is promised:

- Bots that use the new Mirror as an attack, instead of only as a way out
- Statistics, and card backs to unlock
- Quick reactions in PvP
- Playing online, beyond your own network
- Rules, at last, for Broomstick, Reverse and Hat
