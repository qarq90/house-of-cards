# How it fits together

The rules decide everything, and know nothing about screens, sound or networks.
The rest of the game shows what the rules say happened.

```mermaid
flowchart LR
    Input["Click, bot or network"] -- action --> Rules
    Rules["Rules.apply_action"] -- events --> Match["match.gd"]
    Match --> Screen["Cards, ring and sound"]
```

## Rules, actions and events

The state of a match is one plain Dictionary with every card in it.
`Rules.legal_actions(state)` lists what the current player may do, and
`Rules.apply_action(state, action)` does it. That returns a list of events in
order, such as `played`, `sum`, `bust`, `penalty` and `round_started`.

`match.gd` animates the events one by one. It never works out a result itself, so
the table can't disagree with the rules. The bots choose from the same state, but
only look at what a player could see: their own hand, the sum and the cards on the
table.

All chance comes from a seed in the state. The same seed and the same moves always
give the same match. Three things rely on this: the tests, the network, and the
guided first match with its stacked cards.

## The rules exist twice

They were first written in JavaScript in [`rules/`](../rules/README.md), then
ported to `godot/rules/`. The JavaScript version is the reference and has the
detailed tests. To compare the two, it records 70 games, and stores a fingerprint
of the whole state after each step. `test_rules.gd` replays them in Godot and stops
at the first difference.

So a rule always has to change in both places. [Development](development.md#changing-a-rule)
has the steps.

## PvP on the network

```mermaid
sequenceDiagram
    participant G as Guest
    participant H as Host
    G->>H: Any games here? (UDP broadcast, and each address in turn)
    H-->>G: Name, players, limit and version
    G->>H: Join
    H-->>G: Seed and seats
    G->>H: My move
    Note over H: Checks it with the rules
    H-->>G: The move, for everyone
```

- One player's computer is the host. There is no server.
- Only moves are sent. Everyone starts from the same seed and applies them in the
  same order.
- Each player's own game plays a random card when their time is up. If nothing arrives,
  the host does it for them four seconds later. A bot plays on for a guest who leaves. When the host leaves, the match ends.
- `VERSION` in `room.gd` keeps games with different rules apart.

Because every device knows the seed, a changed copy of the game could look at the
other players' cards. That is fine between friends in one room, but online play
against strangers would need a server that keeps the cards to itself.

## Screens

Every scene is drawn for 1920 × 1080. `screen_layout.gd` fits that to the real
screen: it moves the corners and side buttons out to the edges on a long phone, and
makes text and buttons larger or the whole picture smaller for the zoom setting.
Scenes say how they want to be treated with groups and metadata, which are listed at
the top of that file.

The look comes from the cards: dark, square, with two diagonal corners in a house
colour. `menu_card.gd`, `house_corners.gd` and `rule_band.gd` draw those corners in
the menus and on the rules page.

## How to Play and the guided match

The pictures on the How to Play page are built from the real cards and ring, and
their sums come from the real rules. A picture therefore can't show a wrong
sum, but the words around it are ordinary text and have to be kept up to date.

The guided match in `tutorial.gd` has fixed cards and fixed moves for its first 15
turns, played by the real rules. Its texts name sums, and `test_tutorial.gd` checks
the main ones.

[`godot/README.md`](../godot/README.md) lists what is in every folder.
