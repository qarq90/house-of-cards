# House of Cards in Godot

Matches against one to three bots, made with Godot 4.8. Open this folder in Godot and
press F5.

**Controls:** click a card, drag it onto the ring, or press 1 or 2. Hover
over a card to see what it would do. M turns the sound on or off.

| Folder | Contents |
| --- | --- |
| `rules/` | The rules and the bot, ported from `../rules`. They know nothing about the scene. |
| `match/` | The scene. `match.gd` shows the events the rules return and collects your moves. Each player has a seat; move things around in `match.tscn`. |
| `menu/` | The start screen, where you pick your opponents. |
| `sound/` | Playing sounds, and the mute button. |
| `tools/` | `make-sounds.js` creates every sound in `assets/sounds`. |
| `assets/` | Copies of the card art, icons and font from `../static`, and the sounds. |
| `tests/` | Checks to run from this folder, see below. |

```
godot --headless --script res://tests/test_rules.gd
godot --headless --script res://tests/test_match.gd -- 3 7
```

`test_rules.gd` replays games recorded from the JavaScript rules and compares
every step. After changing a rule, change it in both places and record again with
`node ../rules/scripts/record-games.js > tests/recorded_games.json`.

`test_match.gd` plays a whole match with mouse and keyboard input, starting from
the menu. The numbers are how many bots to play against and the seed. With an
even seed it skips to the results once you are out.

## Windows build

```
godot --headless --export-release Windows
```

This creates `build/House of Cards.exe`, one file that runs without Godot. It
needs Godot's export templates (Editor > Manage Export Templates).
