# Working on the game

## What you need

| For | Install |
| --- | --- |
| The game | [Godot 4.8](https://godotengine.org/download), the standard version |
| The rules in JavaScript | [Node](https://nodejs.org) 22 or newer |
| Builds | Godot's export templates (Editor > Manage Export Templates) |
| Android builds | The Android SDK, Java and a signing key too |

Open the `godot` folder in Godot and press F5 to play. The commands below assume
that `godot` starts Godot from your terminal.

## Tests

The first one runs in `rules/`, the others in `godot/`:

```
npm test
godot --headless --script res://tests/test_rules.gd
godot --headless --script res://tests/test_match.gd -- pve 4 7
godot --headless --script res://tests/test_tutorial.gd -- 0
```

| Test | Checks |
| --- | --- |
| `npm test` | Every card combination, the bots' choices, and random games in which no card may go missing |
| `test_rules.gd` | That the Godot rules do exactly the same as the JavaScript ones |
| `test_match.gd` | Menus, settings and a whole match, played with a simulated mouse and keyboard |
| `test_tutorial.gd` | The guided first match, and the sums its texts mention |
| `test_pvp.gd` | A network match, with one copy of the game for each player |

After cloning, open the project in Godot once (or run `godot --headless --import`),
so that it can import the pictures and sounds. [`godot/README.md`](../godot/README.md)
explains the options of each test.

## Changing a rule

1. Change `rules/src/game.js`, and add the case to `rules/test/rules.test.js`.
2. Run `npm test` in `rules/`.
3. Make the same change in `godot/rules/rules.gd`.
4. Record the games again, from `godot/`:
   `node ../rules/scripts/record-games.js > tests/recorded_games.json`
5. Run `test_rules.gd`. It has to report 0 failures.
6. Raise `VERSION` in `godot/network/room.gd`, so that old copies can't join.
7. Update the words: `how_to_play.gd`, `tutorial.gd`, [the rules](rules.md) and
   [`rules/README.md`](../rules/README.md).
8. See if the bots still make sense and are still even:
   `node scripts/balance.js` in `rules/`.

## Changing a bot

The bots are in `rules/src/bot.js` and `godot/rules/bot.gd`, and also have to match.
Follow steps 2 to 5 above, with the cases in `bot.test.js`. `balance.js` plays 2,400
games between all four and shows how often each one wins. 25% is perfectly even.
`measure.js` shows how many turns a match takes.

## Changing a sound or picture

- **Sounds:** edit `godot/tools/make-sounds.js` and run it with Node.
- **The table on the rules page:** run `godot/tools/make-table-picture.gd` when the
  table looks different.
- **The app icon:** run `godot/tools/make-app-icon.gd`.

## Making a release

1. Raise `version/code` and `version/name` in `godot/export_presets.cfg`. Android only
   installs an update over the old app if the code went up.
2. Build all versions as described in [`godot/README.md`](../godot/README.md#builds).
3. Copy the APK to `downloads/`, and the `.exe` in a zip, because GitHub refuses files
   over 100 MB.
4. Copy `godot/build/web` to `public/game/`, without any `.import` files. Vercel puts it online at
   [houseofcards.vercel.app](https://houseofcards.vercel.app/) when `master` is pushed,
   and makes a preview of other branches. `vercel.json` sends visitors to the new game,
   except from the first web version, which is at `/?classic`.
5. Add the version to the [changelog](changelog.md) and to the main README.

Good to know:

- **Signing key:** the APK has so far been signed with a debug key. Switching to
  another key means that everyone has to uninstall the old app first.
- **Size:** each build in `downloads/` makes the repository about 97 MB larger for
  good. GitHub's Releases page would avoid that.
