# WSGForever

## 1.8.0
- Match history counts the battlegrounds you leave before they end. Each one is in the list as "Left", and the totals show how many. They don't change your win rate. Logging out of a match and not getting back in counts as leaving. Counting starts with this version.

## 1.7.0
- Darkspear Islands has its own callout bar: Incoming, Big incoming, Safe and Help for Shipwreck Cove, Abandoned Tower, Camp and Ruins, and a row for the flag in the middle. Change it or add your own on the Callouts tab, and bind any of them to a key.

## 1.6.0
- The game's own flag carrier frames now stay where the game puts them. WSGForever used to move them up beside the flags, but the game could put them back on the right side of the screen during a fight, and they stayed there until you left combat. They could also change places when the second flag was picked up.
- WSGForever's own carrier names, with health, are on by default beside the flags. Click one to target the carrier. If you had the game's frames up there, you get these in their place. You can turn them off under Flag carriers in the settings, and hide the game's frames there too.
- "Dropped - returns in" could stay up after the flag was picked up again.
- A carrier who picked the flag up while you were in combat could not be clicked, and clicking or pinging your own carrier could go to the one before.
- Match history: a battleground you entered straight from another one was not recorded, and a `/reload` on the results screen recorded the match twice.
- The rez timer keeps going through a `/reload`.
- `/fc sync` is gone. It said your rez timer was sent to your group, but the game blocks messages between addons during a match, so it never arrived.

## 1.5.1
- Match history is now separate for each character: the list, the wins and losses, and the other totals only count the character you are on. Matches you already have are sorted by who played them. "Clear history" clears the matches in the list.
- Tick "All characters" on the Match history tab to see every character's matches and totals together. Hover a match to see who played it.

## 1.5.0
- `/fc hide` hides WSGForever's frames in battlegrounds, and `/fc hide` again brings them back. It is also a switch in the Battleground section of the Settings tab. Key bindings still work while it is hidden, and the timers keep counting.

## 1.4.0
- Names on the scoreboard and the results window are in class colours.
- Your own row is highlighted in gold.
- The top of the scoreboard shows how many of each class both teams have: Alliance on the left, Horde on the right.
- Each has its own switch in a new Scoreboard section of the Settings tab. The switch for the match time is there now too.

## 1.3.0
- Three new settings to turn off parts you don't want: the flag spawn countdown, the team name and count above the enemy frames, and the target counts beside each enemy. All are on until you turn them off.
- A tidier Settings tab: four sections down the side, a switch for each setting, and moving, preview and reset always at the bottom. The window is shorter too.
- The target and ping keys for the enemy flag carrier, and clicking the enemy carrier's name, now find the carrier at the moment you press. Before, a pickup while you were in combat could leave them aimed at your own carrier, or at nobody, until the fight ended.
- The enemy carrier's name, health and low warning no longer jump to your own carrier for a moment when the game reports a fresh pickup on the wrong side.

![The Settings tab, open on the enemy frames](https://raw.githubusercontent.com/lichuu/WSGForever/main/media/gallery/settings.jpg)

## 1.2.1
- Names in Chinese, Korean, Russian and other alphabets no longer show as boxes: the addon's text now uses the game's own font for your language.
- A Text font setting (Settings, under Layout) to pick another font for the addon's text, including fonts from your other addons. The enemy frames can still have a font of their own.
- Long names are shortened by whole letters, which broke names in other alphabets.
- Carrier health and the drop countdown should now sit beside the flags on game clients that are not in English. If they don't on yours, please send a screenshot.
- The settings window no longer has help texts running into each other or cut-off headings in languages with a wider font.

## 1.2.0
- Callouts can be dragged where you want them. The Callouts tab of the settings window now shows each bar as a board of squares: drag a callout to any square, onto another callout to swap the two, or up beside the built-in ones. A bar you have not arranged lays itself out as before, and Reset this bar hands an arranged one back.
- Callouts that are off the bar wait in a tray beside the board. Click or drag one to put it back, or drag a callout to the tray to take it off.
- The AD button is in that tray too, so putting it on a bar no longer needs a chat command. `/fc ad` still works.

![The Callouts tab, with a callout being dragged](https://raw.githubusercontent.com/lichuu/WSGForever/main/media/gallery/callouts-tab.jpg)

## 1.1.2
- Arathi Basin bar: the Blacksmith is now the middle column, as it is on the map (Stables, Lumber Mill, Blacksmith, Gold Mine, Farm). Key bindings are unchanged.

## 1.1.1
- A setting to hide the game's own carrier frames (Settings, under Flag carriers, or `/fc hidefc`). Carrier health then shows by the flags, and the key bindings still target and ping the carriers.

## 1.1.0
- A Callouts tab in the settings window (`/fc bar`) to choose what is on each callout bar. Click a callout to take it off and the bar closes up around it, so an Arathi Basin bar with only INC and SAFE is two rows. A callout that is off the bar still works from its key binding.
- Your own callouts: up to ten for each bar, each with a short label, the line it sends and an icon you choose from the game's own icon picker, the one the macro window uses. They sit in a row at the bottom of the bar and can be bound to keys under Key Bindings > WSGForever.
- Ending the preview now also locks the frames. Before, if the frames were unlocked for moving as well, turning the preview off left everything on screen.

## 1.0.1
- `/fc ad` now adds a small AD button to the callout bars (and `/fc ad` again removes it). One click tells your team about WSGForever, like any other callout, at any point in a match. The 1.0.0 version typed the line into your chat box, which the game only sent before the gates opened. It can also be bound to a key under Key Bindings > WSGForever.
- The enemy frames are no longer shown in Alterac Valley, where the list could only hold fifteen of the forty enemies.

## 1.0.0
- `/fc ad` types a line about WSGForever into chat for your battleground (or raid or party), saying it is on CurseForge. Nothing is sent until you press Enter; Escape drops it.
- A line at the foot of the settings tab: made with love, by <bad girls club>.

## 0.8.4
- Time Elapsed is back on the scoreboard: the match time, counted from the gates opening, shows as one more tab at the bottom-right of the game's scoreboard, and on the results window at the end of a match. It reads in minutes, and to the second while your mouse is over it, without the tab changing size. It stops when the match ends, so it reads how long the match took.
- The small match clock beside the score is gone, now that the time is on the scoreboard. The setting is called Scoreboard time; `/fc timer` still turns it on and off.

![Time Elapsed on the scoreboard](https://raw.githubusercontent.com/lichuu/WSGForever/main/media/gallery/scoreboard-time.jpg)

## 0.8.2
- Queue pop countdown: when a battleground queue pops, a line showing how long is left to enter, red for the last five seconds, just under the game's own "ready" window. Nothing shows while you are only queued. An optional ding on the pop (off by default) is heard even with sound effects muted.
- The match timer also starts when your Preparation buff comes off, as one more way of knowing the gates have opened.

## 0.8.1
- The match timer now starts when the gates open, not when the battleground is created. It keeps its time through a reload, and works out the start when you join a match already under way.

## 0.8.0
- Match timer: a small clock beside the score showing how long the battleground has been running, in every battleground. Drag it anywhere with `/fc unlock`.
- Fixed the enemy frames emptying after you clicked the Alliance or Horde tab on the game's scoreboard. That tab also limits what addons can see; the addon now waits for the scoreboard to close and switches it back to All.
- Arathi Basin callouts: a second callout bar appears in Arathi Basin with Incoming, Big incoming, Safe and Help for each of the five nodes, each with its own icon. Each can be bound to a key, and the bar moves and resizes separately (`/fc scale abcallouts`).
- Match history: hover a match to see its final scoreboard: both teams in class colours with each player's kills, deaths, honorable kills and honor. Matches imported from Nova Instance Tracker show your own team's names only; click the import button again to add them to matches you already imported.

## 0.7.0
- Enemy frame styles: eleven looks to choose from in a dropdown on the settings tab (Flat, Classic, Raid frames, Dark, Compact, Dark compact, Slim, Large, Minimal with no class icons, ElvUI and EllesmereUI), or with `/fc style <name>`.
- Bar texture and font: two more dropdowns pick these separately, including any that your other addons share. The font also applies to the team name and count above the list.
- Enemy names can be turned off on the settings tab, for bars and class icons only.
- ElvUI and EllesmereUI styles. When that UI is running, the enemy frames follow its settings: ElvUI's unit frame bar texture, font, size, outline and health colour; EllesmereUI's font, outline and class colours. Without it, they use a look in its manner.

## 0.6.1
- Fixed pinging or focusing an enemy who is too far away to target: it used to ping or focus whoever you already had targeted. Now it does nothing.

## 0.6.0
- Match history: every battleground you finish is recorded with the result, flag score, length and your scoreboard line (kills, deaths, honor, captures, returns). It is on the new Match history tab of the settings window, or `/fc history`. `/fc record` turns recording off.
- If you use Nova Instance Tracker, the history tab can import the battlegrounds it already recorded.
- Key bindings: every callout, plus "target enemy flag carrier", "ping enemy flag carrier", "ping our flag carrier", "open settings" and "open match history", can be bound in the game's Key Bindings menu under WSGForever.
- `/fc who` lists who else in your group has WSGForever and their version, and you are told once when someone has a newer one.
- `/fc` now opens the settings window, and `/fc help` lists the chat commands. The per-feature commands such as `/fc enemies` still work but are no longer listed, since each is a checkbox.
- The settings window shows which version you have.
- A launcher for info bars and minimap-button collectors, when one is installed.

## 0.5.0
- Battlefield map: teammates show as larger dots in their class colours. `/fc scale map` and `/fc scale mapdots` change the map and dot sizes; `/fc bgmap` turns it off.
- Shorter descriptions on the settings page so none are cut off.

## 0.4.0
- Minimap button: left click opens settings, right click unlocks the frames for moving, drag to move the button.
- Settings page with every feature toggle and the layout tools. It is also listed under Options > AddOns. All `/fc` commands still work.
- Fixed "Dropped - returns in" showing while the flag was still being carried.
- The drop countdown no longer covers the flag icon or the carrier frames.
- The drop countdown now runs for 12 seconds.
- Removed the flag spawn time setting; it is always 12 seconds.

## 0.3.2
- Releases are now built and published automatically.
- The download now includes the MIT license.

## 0.3.1
- Callout bar labels are centred on their buttons.

## 0.3.0
- Middle click pings with the game's own ping system: Attack on an enemy row or the enemy flag carrier, Assist on your own carrier.
- The addon list icon is now the Warsong Gulch mark.

## 0.2.0
- FlagCarriers is now WSGForever.
- Flag spawn timer after a capture.
- `/fc scale` to size every element.
- The rez timer runs in every battleground.
- Fixed false "Dropped" countdowns, missed rez waves, and frames drawing over bags.
