# Forever First Aid (v0.1.1)

One button for bandages, anti-venoms, tourniquets and poultices. It shows the right one for the moment, for your friendly target or for you. Any class. Type `/faid` for help.

## What changed in 0.1.1
- Fixed: the button didn't start. Same glow animation mistake as Forever Totems 0.1.1.

## What changed in 0.1.0 (first release)
- New addon. Untested in game at release. If something is off, run `/faid debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverFirstAid` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverFirstAid\ForeverFirstAid.toc`.
3. Log in. The button shows near the bottom middle of the screen, to the right.

## The button
- **At rest:** your best bandage (the best one your First Aid skill allows), with how many you carry.
- **Poison:** it turns into the anti-venom that cures it and glows green. Anti-Venom cures up to level 25, Strong 35, Potent 45, Powerful 65; it picks the weakest one you carry that's strong enough.
- **Bleed:** a tourniquet (Woolen up to 30, Leather 45, Surgical 65), glowing red.
- **Disease:** a poultice (Simple up to 25, Clever 35, Superior 45, Powerful 65), glowing yellow.
- Tourniquets and poultices can't be used in combat. In a fight the button shows a red "combat" badge and bandages instead; the cure comes back when the fight ends.
- It looks at your friendly target first, then at you. With no friend targeted it's all about you.
- The Recently Bandaged wait and the cures' 1 minute cooldown sweep over the icon.

## Clicks
- **Left-click:** the best fix: a cure if there's something to cure, else a bandage. On your friendly target, else you.
- **Shift-click:** bandage, even when there's something to cure.
- **Alt-click:** anti-venom. This one works in combat whatever the button shows.
- **Ctrl-click:** on yourself, even with a friend targeted (works with Shift and Alt too).
- **Right-click:** the menu: every bandage and cure you carry, what it fixes and its level cap. Click a row to use it. Shift-click a bandage to make it the one the button uses (`/faid best` goes back to your best).

## In combat
WoW only lets an addon change what a button does out of combat. So if a poison lands mid-fight, the icon turns green and shows an **Alt** badge: Alt-click to cure it. Left-click keeps doing what it did when the fight started.

## Bleeds
Classic doesn't mark bleeds as a debuff type the way it marks poisons and diseases, so the button spots them by name (Rend, Garrote, Rupture, Deep Wound, Lacerate, Rake, Rip and other names with "bleed", "wound", "gash", "gore" and so on). If it misses one, tell us its name.

## Commands
- `/faid` help
- `/faid move` move it (or use Edit Mode), `/faid reset` put it back
- `/faid scale 1.2` size
- `/faid hide` hide the button when you carry nothing for it (again to undo)
- `/faid best` forget your preferred bandage
- `/faid debug` print errors and what the button plans to do. Errors are also saved to `ForeverFirstAidDB.errors`.
