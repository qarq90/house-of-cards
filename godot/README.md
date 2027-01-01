# House of Cards in Godot

Matches for two to four players (up to eight in PvP), made with Godot 4.8: PvE against bots, PvP
against others on the same network, or a simulation where you watch bots play.
Open this folder in Godot and press F5.

This page is about the folders, tests and builds. [How it fits together](../docs/architecture.md)
and [working on the game](../docs/development.md) are in `docs/`.

**Controls:** click a card, drag it onto the ring, or press 1 or 2. Hover
over a card and the ring shows where the sum would land. M turns the sound on or off,
F11 switches to fullscreen and back, and Esc pauses. Settings in the menu has
the volumes, the window size and the zoom.

| Folder | Contents |
| --- | --- |
| `rules/` | The rules and the four bots, ported from `../rules`. They know nothing about the scene. |
| `match/` | The scene. `match.gd` shows the events the rules return and collects your moves. Each player has a seat; move things around in `match.tscn`. Up to four players each have a corner. With more, the others are in a row at the top (`row_seat.gd`). `tutorial.gd` has the cards, moves and texts of the guided first match. |
| `menu/` | The start screen, where you pick a mode and who plays. `pvp_menu.gd` has the PvP pages: your name, the games on the network, setting one up and the lobby. `limit_picker.gd` is the row of limits in the other modes. `settings_page.gd` has the sound and display settings, with a `volume_row.gd` for each volume. `display_settings.gd` applies and saves the display ones. `menu_card.gd` draws the buttons and `house_corners.gd` the corners of the screen. |
| `network/` | PvP. `game_finder.gd` finds the games on the network, and `room.gd` connects the players and passes on their moves. |
| `how_to_play/` | The rules page, opened from the start screen and the pause menu. `rule_pictures.gd` builds its pictures, and works out their sums with the real rules. `rule_band.gd` draws the slanted sections. |
| `sound/` | Playing sounds, their volumes, and the mute button. A new sound goes in one of the groups in `sounds.gd`. |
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
the menu. Give it a mode (`pve` or `simulation`), the number of players
and a seed. With an even seed it uses Skip to results.

`test_tutorial.gd` plays the guided first match and checks the sums its texts
mention. Give it a seed: even starts from PvE, odd from How to Play.

`test_pvp.gd` is one player in a PvP game. Start it once for the host and once for
each guest, at the same time and with the same number of players and seed:

```
godot --headless --script res://tests/test_pvp.gd -- host 2 7
godot --headless --script res://tests/test_pvp.gd -- guest1 2 7
```

## PvP on a network

A turn takes at most 10 seconds (`TURN_TIME` in `match.gd`), then a random card is
played. The player who sets up a game is the host: their computer checks every
move, and plays on for anyone who leaves. When the host leaves, the match ends.
It uses UDP ports 47600 to 47603 to find games and 47610 to 47613 to play, and
Windows Firewall has to let the game through on the host's computer. Raise
`VERSION` in `room.gd` when the rules change, so that old copies can't join.

## Builds

```
godot --headless --export-release Windows
```

This creates `build/House of Cards.exe`, one file that runs without Godot. It
needs Godot's export templates (Editor > Manage Export Templates).

```
export GODOT_ANDROID_KEYSTORE_RELEASE_PATH=<keystore> GODOT_ANDROID_KEYSTORE_RELEASE_USER=<alias> GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD=<password>
godot --headless --export-release Android "build/House of Cards.apk"
```

This creates the Android app. It also needs the Android SDK and Java, set under
Editor Settings > Export > Android. An update only installs over the old app if
it is signed with the same keystore, and has a higher `version/code` in
`export_presets.cfg`. `DisplaySettings.on_phone` is where the game differs, and
text and buttons always have their largest size, which `screen_layout.gd` applies.

```
mkdir -p build/web
godot --headless --export-release Web build/web/index.html
```

This creates the browser version. Put everything in `build/web` on a
website with HTTPS: it doesn't start from a file on your disk. To try it on your own
computer, run `python -m http.server --directory build/web` and open
<http://localhost:8000>. `web/shell.html` is the page around the game, and
`DisplaySettings.in_browser` is where the game differs. There is no PvP, because
browsers can't use UDP.

The iPhone app needs a Mac. Pushing the `ios` branch builds it on one of GitHub's
(`.github/workflows/ios.yml`) and puts an unsigned `.ipa` on the releases page.
[How to install it](../docs/iphone.md)
