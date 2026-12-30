# Forever Totems (v0.1.10)

A totem bar for shamans: your four quick-cast totems, every totem you know one click away, time left on the totems that are down, and a hotkey for any totem. Three layouts to try: a bar, a ring and a totem pole. Type `/ftotem` in game.

Shamans only. On other classes it loads and does nothing.

## What changed in 0.1.10
- **Minimap button** (on unless you turn it off in Options): left-click opens the options, right-click opens or closes every totem, drag it around the minimap.
- **Shift-click the panel** around the totems (bar or totem pole) to open the options.
- Totem pole: Drop set moved to the bottom (under Totemic Recall and Call of the Elements), even padding on both sides (the side spirit bars are gone; each totem's time bar runs underneath it, like on the bar), and the divider sits centred between the buttons.

## What changed in 0.1.9
- Fixed: a totem's timer kept running after another totem of the same element replaced it. Each button now only shows a timer (and glow) while its own totem is the one down.
- Ring: the outer track's colour now follows the totems on it, so each totem sits on its own element's colour.

## What changed in 0.1.8
- **Totem pole** rebuilt in the bar's style: one dark rounded panel standing up, full-size buttons with even spacing, Drop set on top (your set's four icons), dividers, then Totemic Recall and Call of the Elements at full size. The spirit bars run beside each totem and the whole panel gets a pulsing gold edge when every element you have is down. Open rows get the same rounded panels as the bar's columns.
- **Ring** now looks like a ring: a dotted track in each element's colour, with every other totem spaced evenly around it (each element's totems on its own side) instead of loose fans.

## What changed in 0.1.7
- Bar: less space between the bar and the open columns.

## What changed in 0.1.6
- New look: rounded edges on every button, on the bar and behind each open column, and the same spacing everywhere. Totemic Recall is full size on the bar, with a thin divider before the tools.
- The Drop set button now shows your set's four totems (a 2x2 grid on the bar, a row on the totem pole) instead of "SET".
- A totem that's down gets a coloured rounded halo instead of a square glow.

## What changed in 0.1.5
- New options: **Hide Blizzard's totem bar** and **Hide Blizzard's totem timers by your portrait** (both off unless you tick them).
- Fixed: the empty Air slot still showed while "show totems you haven't learned" was on (the default). An element now only appears once you know one of its totems.

## What changed in 0.1.4
- **Pick totems in combat:** Shift-click a totem in an open list to make it your set totem, also mid-fight. The set slot, its hotkey and Drop set switch right away. (The mouse wheel on the totem pole still only works out of combat.)

## What changed in 0.1.3
- An element you don't have a totem for yet (Air before level 30) no longer leaves an empty slot, in all three layouts.
- Open lists leave out the totem that's already your set totem, so they only show the other choices.
- Ring: cleaner look (the square tiles and the fuzzy middle are gone), more room between totems in the outer ring, and Totemic Recall and Call of the Elements sit above the middle.
- Closing the options window locks the totems if you'd pressed Move.
- Totem pole: lights up when every element you have is down (not only all four).

## What changed in 0.1.2
- Fixed: the totems didn't start ("Layouts.lua:89: attempt to call a nil value"). A glow animation used a function name WoW doesn't have.

## What changed in 0.1.1
- `/ftotem` always answers. On a character that isn't a shaman it says so; if the totems failed to start it prints why (please send that line).

## What changed in 0.1.0 (first release)
- New addon, with three layouts (switch in `/ftotem` or with `/ftotem bar`, `/ftotem ring`, `/ftotem pole`), totem sets, timers and hotkeys.
- Untested in game at release. If something is off, run `/ftotem debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverTotems` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverTotems\ForeverTotems.toc`.
3. Log in on a shaman. The totems show near the bottom middle of the screen.

## Everywhere
- **Your set:** one totem per element (Earth, Fire, Water, Air). It starts with Strength of Earth, Searing, Mana Spring and Windfury, or the closest you know. Shift-click any totem in a list to make it that element's set totem, or pick in `/ftotem`.
- **Three sets:** Solo, Duo and Dungeon, each with its own four totems. Switch in `/ftotem` or with `/ftotem set duo`.
- **Drop set** (the gold SET button): press it once per totem and it drops Earth, Fire, Water, Air in order (each totem uses the global cooldown, so it can't drop all four in one press). It starts over after 10 seconds.
- **Timers:** a totem that's down shows its time left and a bar along the bottom. A totem that dies or runs out in combat flashes red (not when you use Totemic Recall).
- **Totemic Recall** and **Totemic Call** (moves your totems to you) get a button once you know them.
- Unlearned totems show grey with the level you learn them at (turn off in Options).

## Hotkeys
- `/ftotem keys` (or **Set hotkeys** in Options): hover any totem and press a key. Shift, Ctrl and Alt work. Backspace clears the key, Esc finishes. Every list opens while you do this, so every totem can be hovered.
- A key on a **set slot** follows your set: bind Q to the Fire slot and Q casts whatever your Fire totem is, in any set. A key on a totem in a **list** always casts that totem.
- The same keys are under Key Bindings > AddOns > Forever Totems: Drop set, open every totem, your Earth/Fire/Water/Air totem, Totemic Recall and Call, and each totem by name.
- Keys show on the buttons, like the action bars.

## Bar
Earth, Fire, Water and Air in a row, then Drop set, Totemic Recall and an arrow. The arrow opens a column above each slot with every totem of that element. Click one to cast it. Options can keep the columns open all the time.

## Ring
One round button. Click it and a ring opens around it: your set on the inside, every totem on the outside, an element per quarter (Air on top, Fire right, Earth below, Water left). Recall and Call sit between them. Right-click the middle button to drop your set. The ring stays open until you click the middle again, so you can drop several; Options can keep it open all the time.

## Totem pole
A carved pole, top to bottom: Drop set, then Air, Fire, Water and Earth, with Recall and Call at the roots.
- Each totem's **spirit bar**, beside it, drains as the totem runs out.
- **Mouse wheel** on a totem swaps it for the next one of that element (out of combat).
- **Right-click** a totem to open every totem of that element in a row beside it.
- When all four totems are down, the pole glows gold.

## Combat
Everything casts and opens in combat. What's on the buttons (your set, newly learned totems, the layout) only changes out of combat: changes made in a fight apply when it ends. WoW doesn't tell addons whether you're still in range of a totem, so there's no range warning.

## Moving
Edit Mode moves it, or `/ftotem move` (again to lock). `/ftotem reset` puts it back in the middle.

## Commands
- `/ftotem` the options window
- `/ftotem bar`, `/ftotem ring`, `/ftotem pole` switch layout
- `/ftotem set solo` (or duo, dungeon) switch set
- `/ftotem keys` set hotkeys
- `/ftotem move`, `/ftotem reset`
- `/ftotem debug` print errors in chat. Errors are also saved to `ForeverTotemsDB.errors`.
