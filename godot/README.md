# House of Cards in Godot

Matches for two to four players, made with Godot 4.8: PvE against bots, PvP with
people taking turns on one computer, or a simulation where you watch bots play.
Open this folder in Godot and press F5.

**Controls:** click a card, drag it onto the ring, or press 1 or 2. Hover
over a card to see what it would do. M turns the sound on or off,
and Esc pauses.

| Folder | Contents |
| --- | --- |
| `rules/` | The rules and the four bots, ported from `../rules`. They know nothing about the scene. |
| `match/` | The scene. `match.gd` shows the events the rules return and collects your moves. Each player has a seat; move things around in `match.tscn`. |
| `menu/` | The start screen, where you pick a mode and who plays. `names_setup.gd` asks for names in PvP, and `limit_picker.gd` is the row of limits, shared by every mode. |
| `how_to_play/` | The rules page, opened from the start screen and the pause menu. `rule_pictures.gd` builds its pictures, and works out their sums with the real rules. |
| `sound/` | Playing sounds, and the mute button. |
| `tools/` | `make-sounds.js` creates every sound in `assets/sounds`. `make-table-picture.gd` takes the picture of the table for the rules page. |
| `assets/` | Copies of the card art, icons and font from `../static`, and the sounds. |
| `tests/` | Checks to run from this folder, see below. |

```
godot --headless --script res://tests/test_rules.gd
godot --headless --script res://tests/test_match.gd -- pve 4 7
```

`test_rules.gd` replays games recorded from the JavaScript rules and compares
every step. After changing a rule, change it in both places and record again with
`node ../rules/scripts/record-games.js > tests/recorded_games.json`.

`test_match.gd` plays a whole match with mouse and keyboard input, starting from
the menu. Give it a mode (`pve`, `pvp` or `simulation`), the number of players
and a seed. With an even seed it uses Skip to results.

## Windows build

```
godot --headless --export-release Windows
```

This creates `build/House of Cards.exe`, one file that runs without Godot. It
needs Godot's export templates (Editor > Manage Export Templates).
