# Forever Poisons (v0.1.1)

Rogue poisons in one spot. A small bar shows the poison on each weapon and puts it back with one click, and `/fpo` keeps your stock up: set how many of each poison to keep, and one button buys the materials at a vendor and crafts the batches.

Rogues only. On other classes it loads and does nothing.

## What changed in 0.1.1
- Restock targets show one row per poison: the highest rank you know (Instant Poison III, not I, II and III).
- How many you carry now sits on each restock icon, in place of the "In bags" column.
- The right-click menu only lists poisons you have in your bags.
- A gear button next to the close button opens Options (click it again to go back), in place of the character and Options buttons.

## What changed in 0.1.0 (first release)
- New addon. The poison bar, the `/fpo` window with restock targets, step-by-step buying and crafting, alerts, and Options.
- Untested in game at release. If something is off, run `/fpo debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverPoisons` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverPoisons\ForeverPoisons.toc`.
3. Log in on a rogue. The bar shows below the middle of the screen. Use Edit Mode or `/fpo move` to put it somewhere else.

## The poison bar
Two icons: main hand and off hand. The off-hand icon only shows when you hold a weapon there.
- **Icon:** the poison on that weapon. Grey with "off" under it when there's none.
- **Number on the icon:** charges left. Poisons without charges (Crippling) show none.
- **Under the icon:** time left.
- **Orange glow:** under 5 minutes or under 10 charges. Both limits are in Options.
- **Left-click:** puts the same poison on that weapon again. With no poison on, it uses the one you last had there.
- **Right-click:** a small menu of your poisons with icon, name and how many you carry. Only poisons in your bags show, any rank. A tick marks the one on now. Pick one to put it on, and it becomes that hand's left-click poison. The menu can't open in combat (WoW doesn't allow it); it closes with Escape, when the mouse leaves it for a few seconds, or when a fight starts.

WoW asks "Replace existing enchantment?" when a weapon already has a poison. Click Yes.

Changes to what a click does (a new poison, a weapon swap) wait until you leave combat. The countdown, charges and glow keep updating in combat.

## Moving the bar
- **Edit Mode** (Esc > Edit Mode): the bar shows in a blue box labelled "Forever Poisons". Drag it.
- **`/fpo move`** does the same without Edit Mode; run it again to lock.
- The spot is saved for your whole account. `/fpo reset` puts it back, `/fpo scale 1.2` sets the size.

## The /fpo window
The header shows `Poisons · <character>`, your Poisons skill, and a gear button that opens **Options** (click it again to go back).

**Restock targets.** One row for each kind of poison: the highest rank you know (or, for a kind you know no recipe for, the highest rank you carry). The number on its icon is how many of that rank you carry.
- **Keep:** how many you want to carry. `-` and `+` change it in steps of 5; 0 is off.
- **To make:** keep minus bags, or "full".

Recipes you know come from the game, and from your Poisons window the last time you opened it. Open it once if a recipe is missing.

**Materials in bags.** Your poison materials (Dust of Decay, Essence of Pain, Deathweed, Dust of Deterioration, Essence of Agony, Empty, Leaded and Crystal Vials). When a restock needs some, it shows have/need, red when you're short.

**The restock line**, for example: "Makes 8 Instant, 8 Deadly. Materials about 1g 64s. Buys only what you're short." The cost uses the vendor's prices when one is open, else the prices from the last poison vendor you visited, else it's left out.

**The step button** does the whole restock one click at a time:
1. At a vendor: **Buy materials (cost)** buys everything you're short of that the vendor sells, in one click.
2. **Craft 8 Instant Poison** crafts that whole batch. Your Poisons window needs to be open: if it isn't, the button tries to open it (click again once it's open), or tells you to open it from your spellbook.
3. The next poison, then **Done**.

Moving or getting interrupted stops the crafting; the button then shows what's left, and clicking again carries on.

**At a vendor:** when you talk to a vendor who sells poison materials, the window opens beside the vendor window and closes when you walk away (only if it opened itself). Turn this off in Options.

## Alerts
When a poison wears off, or gets low (once per poison), you get one line. If **Send alerts to the Forever Metrics feed** is on and Forever Metrics is installed with its activity feed on, it goes to the feed; otherwise to chat as `Forever Poisons: ...`. Optionally a sound plays when a poison gets low.

## Options
Under the window's gear button (or `/fpo options`):
- Show the poison bar
- Low when less time than (2, 5, 10 or 15 minutes)
- Low when fewer charges than (off, 5, 10, 20 or 30)
- Alert when a poison wears off or gets low
- Send alerts to the Forever Metrics feed
- Play a sound when a poison gets low
- Open this window at a poison vendor

## Commands
- `/fpo` opens or closes the window
- `/fpo move` unlocks the bar for dragging (run it again to lock). Edit Mode works too.
- `/fpo reset` puts the bar back in the default spot and size
- `/fpo scale 1.2` sets the bar size (0.5 to 2)
- `/fpo options` opens Options
- `/fpo debug` prints errors in chat. Turn this on if something looks wrong.

## Saved data
Everything is in `ForeverPoisonsDB`, for your whole account: settings, the bar's spot, the last vendor prices, and for each rogue their keep targets, left-click poisons, known recipes, Poisons skill and bag counts. Nothing is sent anywhere. Errors it catches are saved to `ForeverPoisonsDB.errors` (the last 40), so an uploaded `ForeverPoisons.lua` shows what failed.

## Limits
- Untested in game at release.
- The weapon's poison is found from the game's enchant ID and the weapon tooltip. The tooltip match uses poison names, so it works best in English.
- "To make" assumes one poison per craft, as on Classic.
- Buying doesn't check bag space.
