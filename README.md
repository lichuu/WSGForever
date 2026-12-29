<p align="center"><img src="media/banner.jpg" alt="WSGForever: Warsong Gulch tools for WoW Forever"></p>

A battleground addon for **World of Warcraft: Forever**, made for Warsong Gulch, with one-click callouts for Arathi Basin and Darkspear Islands too. See who carries each flag and how hurt they are, know when the next graveyard wave lands, watch the whole enemy team, and tell your team where the enemy carrier is in one click. Every part can be turned off, moved and resized, and the enemy frames come in eleven styles, including two that follow your ElvUI or EllesmereUI settings.

Get it on [CurseForge](https://www.curseforge.com/wow/addons/wsgforever) or from the [releases page](https://github.com/lichuu/WSGForever/releases).

## Features

### Flag carriers and timers
![A flag carrier's name and health beside the score, and the rez timer](media/gallery/timers.jpg)

Both flag carriers' names and health beside the score, a countdown when a flag is dropped, and one when the flags spawn again after a capture. A red banner warns when the enemy carrier is under half health. Click a carrier's name to target them, in combat too. The rez timer counts down to the next graveyard wave with how many enemies are waiting to come back.

### Scoreboard
![The scoreboard with a Time Elapsed tab at its bottom-right corner](media/gallery/scoreboard-time.jpg)

The scoreboard gets its Time Elapsed back, as one more tab at the bottom right that matches the game's own. It counts from the moment the gates open, reads to the second while your mouse is over it, and stops when the match ends.

Names are in class colours, your own row is highlighted in gold, and the top of the board shows how many of each class both teams have. The results window at the end has all of it too, and each part has its own switch in the settings.

### Enemy frames
![The enemy team list](media/gallery/enemy-frames.jpg)

The whole enemy team with class, health, mana, range, who is dead and how many of your team are on each player; the flag carrier is highlighted. Left click targets, right click sets focus, middle click pings. They show in every battleground except Alterac Valley.

### Callout bar
![The callout bar](media/gallery/callout-bar.jpg)

One click tells your team where the enemy carrier is, from flag room to midfield, with buttons for pick up, cap and enemy carrier low.

### Arathi Basin callouts
![The Arathi Basin callout bar](media/gallery/ab-callouts.jpg)

In Arathi Basin the bar switches to Incoming, Big incoming, Safe and Help for each of the five nodes, each with its own icon.

### Darkspear Islands callouts
![The Darkspear Islands callout bar](media/gallery/ds-callouts.jpg)

The same four calls for Shipwreck Cove, Abandoned Tower, Camp and Ruins, and a row for the flag: get it, we have it, the enemy has it, and enemy carrier low.

### Your own bar
![A short Arathi Basin bar with two custom callouts](media/gallery/custom-callouts.jpg)

Take off the callouts you never press and the bar closes up around them: an Arathi Basin bar with only Incoming and Safe is two rows. You can also write up to ten callouts of your own for each bar, each with a short label, the line it sends and an icon from the same picker the macro window uses.

![The Callouts tab of the settings window](media/gallery/callouts-tab.jpg)

It is all on the Callouts tab of the settings window, or `/fc bar`. Drag a callout to any square of the board to move it, so the bar is laid out the way you want. A callout you take off the bar still works from its key binding. The tray beside the board also holds an AD button, off until you put it on a bar: one click tells your team about WSGForever.

### Match history
Every battleground you finish is recorded: result, flag score, length, and your kills, deaths, honor, captures and returns. Battlegrounds you leave before they end are listed and counted too. Each character has its own list and win rate, or tick "All characters" to see them together. Hover a match to see its final scoreboard, both teams in class colours. Already using Nova Instance Tracker? Import the battlegrounds it recorded.

### Battlefield map
![Teammates as class-coloured dots on the battlefield map](media/gallery/battlefield-map.jpg)

Teammates show as larger dots in their class colours.

### Queue pop countdown
![Countdown under the battleground ready window](media/gallery/queue-pop.jpg)

When your queue pops, a countdown under the ready window shows how long is left to enter. An optional ding plays even with sound effects muted.

### Settings
![The Settings tab, open on the flag carriers](media/gallery/settings.jpg)

A minimap button opens a settings window with every option, a Callouts tab and a tab for match history. The settings are also under Options > AddOns.

### Key bindings
Every callout can be bound to a key in the game's Key Bindings menu, under WSGForever, including your own and any you have taken off the bar. So can targeting or pinging the enemy flag carrier and pinging your own.

### Also
- A flag icon on your team's carrier in the raid frames.
- The game's own carrier frames can be hidden if you would rather not see them.
- Raid assist for everyone when you lead a battleground.
- `/fc who` shows who else in your group runs WSGForever.

## Install
Copy the `WSGForever` folder into `World of Warcraft/_forever_/Interface/AddOns/`.

## Commands
Everything is in the settings window; these are the chat commands that remain.

- `/fc`: open the settings window (also on the minimap button and under Options > AddOns).
- `/fc hide`: hide WSGForever in battlegrounds, or show it again.
- `/fc history`: open the match history.
- `/fc who`: who else in your group has WSGForever, and their version.
- `/fc bar`: choose which callouts are on your bars and where, and write your own.
- `/fc unlock` / `/fc lock`: move frames by dragging; scroll over a frame to resize it.
- `/fc test`: preview everything outside a battleground.
- `/fc reset`: reset positions and sizes.
- `/fc scale`: list sizes; `/fc scale <name> <percent>` sets one (also covers the map, map dots, carrier text and raid flag icon, which have no box to scroll on).
- `/fc minimap`: show or hide the minimap button.
- `/fc help`: list these in chat.

## Tests
`lua5.1 tests/run.lua .` loads the addon into a small stand-in for the game and replays flag scenarios (drops, hand-offs, captures, returns) plus every command. It checks what the addon decides to show, not how it looks.

[wowlua-ls](https://github.com/TradeSkillMaster/wowlua-ls) checks the code itself, knowing Forever's API: `wowlua_ls check .` finds misspelled functions and settings, calls Forever does not have, and hidden values used where the game would raise an error. It has to come back with no warnings. Data shared between files is described in `types.lua`, which the game never loads, and the settings where they are listed in `Core.lua`.

## Releasing
Work happens on a branch. Pushing it runs the tests and the check; `main` only accepts commits the tests have passed on, so it is always releasable. A release is an annotated tag on `main`:

1. Merge the branch into `main` (fast-forward) and push.
2. Move the notes under "Unreleased" in `CHANGELOG.md` to a new version heading, run `lua5.1 tests/release_notes.lua` (it writes that version's notes to `RELEASE_NOTES.md`, which is what the release page shows; the tests fail if it is stale), and push both to `main` the same way.
3. `git tag -a v1.2.3 -m v1.2.3 && git push origin v1.2.3`

The tag builds the zip, creates the GitHub release and triggers the CurseForge package. A tag that is not on `main` is refused.

## Credits
WSGForever stands on the shoulders of these, thank you:
- **vrjones1**: the [wsg rez timer and fc/efc hp](https://wago.io/cNXgQKDMd) WeakAura, which the rez timer and carrier HP are based on.
- **Bullsei**: [BattleGroundEnemies](https://github.com/BullseiWoWAddons/BattleGroundEnemies), the original enemy frames that inspired ours.
- **RBGDEV**: [BattleGroundEnemiesFixed](https://www.curseforge.com/projects/1444858), whose approach to targeting carriers and range checks on the modern client showed us the way.
- The **WeakAuras** team, for the addon the original auras were built in.

## License
[MIT](LICENSE)
