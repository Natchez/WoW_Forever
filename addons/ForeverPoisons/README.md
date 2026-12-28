# Forever Poisons (v0.3.3)

Rogue poisons in one spot. A small bar shows the poison on each weapon and puts it back with one click, a lockpicking button picks and opens the lockboxes in your bags, a macro helper shows which spell your Shift/Ctrl macros will cast, and `/fpo` keeps your stock up: set how many of each poison to keep, and one button buys the materials at a vendor and crafts the batches.

Rogues only. On other classes it loads and does nothing.

## What changed in 0.3.3
- **The lockpicking button skips rogue diaries.** They say Locked but can't be picked from your bags, so the button got stuck on them.
- **Skip any box:** Shift-click it in the box menu (right-click the button). `/fpo unignore` brings skipped boxes back.

## What changed in 0.3.2
- **Lockpicking below the listed skill.** Forever lets you pick some boxes under what their tooltip says (a Sturdy Junkbox lists 175 and picks at 171). When no box is within your skill, the button now shows **try** and still picks the easiest one; the game says no if you really can't. Each pick that works below the listed skill is remembered, so that box counts as pickable from then on.

## What changed in 0.3.1
- **Shift/Ctrl presses now reach your macro.** WoW binds Shift+1-6 to switching action bars (and Ctrl+S to sound and so on), so those presses never got to the macro. The helper now warns on each macro whose Shift/Ctrl/Alt key is taken ("Shift+3 is bound to Action Page 3"), and **Fix Shift/Ctrl keys** in Options (or `/fpo fixkeys`) binds those keys to the macro instead.
- Pick which macros show in **Options > Macros in the helper**: a tick box for each macro with [conditions]. `#fpo` still works.
- **Macro helper size** in Options (Small, Normal, Large, Larger).
- Each row reads "Macro name: spell".

## What changed in 0.3.0
- New **macro helper**: for each macro with a `#fpo` line, a row shows which spell pressing it would cast right now, and changes as you hold Shift, Ctrl or Alt, or enter stealth. It can also show that spell's tooltip while you hold the key. See [Macro helper](#macro-helper).
- Two new options under **Macro**, and `/fpo macro` lists the macros it follows.

## What changed in 0.2.1
- The lockpicking button now picks every box it can first, then opens them all, instead of picking and opening one at a time.
- Crafting is confirmed in game: the Poisons window needs to be open. The step button opens it for you, then crafts each batch in a row.

## What changed in 0.2.0
- New lockpicking button on the bar, after the poison icons. It shows when you know Pick Lock and carry a locked box. Left-click picks the box, the next click opens it, then on to the next one (from 0.2.1: it picks them all first, then opens them). Right-click to choose which kind of box. See [Lockpicking](#lockpicking).
- New option: **Show the lockpicking button** (on by default).
- With **Show the poison bar** off, the lockpicking button can still show on its own.
- Untested in game. If something is off, run `/fpo debug` and say what it prints.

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
Two icons: main hand and off hand. The off-hand icon only shows when you hold a weapon there. A third icon, for lockboxes, is described under [Lockpicking](#lockpicking).
- **Icon:** the poison on that weapon. Grey with "off" under it when there's none.
- **Number on the icon:** charges left. Poisons without charges (Crippling) show none.
- **Under the icon:** time left.
- **Orange glow:** under 5 minutes or under 10 charges. Both limits are in Options.
- **Left-click:** puts the same poison on that weapon again. With no poison on, it uses the one you last had there.
- **Right-click:** a small menu of your poisons with icon, name and how many you carry. Only poisons in your bags show, any rank. A tick marks the one on now. Pick one to put it on, and it becomes that hand's left-click poison. The menu can't open in combat (WoW doesn't allow it); it closes with Escape, when the mouse leaves it for a few seconds, or when a fight starts.

WoW asks "Replace existing enchantment?" when a weapon already has a poison. Click Yes.

Changes to what a click does (a new poison, a weapon swap) wait until you leave combat. The countdown, charges and glow keep updating in combat.

## Lockpicking
A third icon on the bar, after the poison icons. It only shows when you know Pick Lock and have a locked box in your bags (or a picked one you haven't opened yet). Edit Mode and `/fpo move` always show it, so you can place the bar.
- **Icon:** the box the next click works on. The number is how many of that kind you carry.
- **Under the icon:** what the next click does. "locked" (gold) means it picks the lock, "open" (green) means it opens a box you already picked. "needs 175" (red, icon greyed) means you can't pick any box you carry yet.
- **Left-click:** casts Pick Lock on that box, or opens it if it's already picked. Keep clicking: it picks every box you can (your chosen kind first, then the rest), then opens them one by one (loot each).  If the box you chose needs more Lockpicking than you have, it picks another kind you can do instead (the tooltip says which it skipped); if there's none, clicking prints once what it needs.
- **Right-click:** a menu of the boxes in your bags with icon, name and count. A red "needs 175" marks boxes above your Lockpicking skill. A tick marks the current one. Pick one to make it the left-click box (saved per character). Not in combat.

Pick Lock needs Thieves' Tools in your bags; the tooltip warns when you have none.

The button's click names a bag slot, so it follows your bags after every change. When a fight starts the click is switched off (bags can't be followed in combat) and comes back when it ends.

Boxes are found from the bag tooltip ("Locked", "Requires Lockpicking (N)"), so any locked box counts. Known lockboxes, junkboxes and locked chests are also listed in the addon, which lets a picked one count as "open". A box it hasn't seen before counts as picked only once it has seen it locked.

## Macro helper
Tick a macro in **Options > Macros in the helper** (it lists every macro with [conditions]), or put a line `#fpo` in it, and the helper gives it a row. For example:
```
#showtooltip
#fpo
/cast [stealth] Ambush; [mod:ctrl] Death Mark; [mod:shift] Eviscerate; Backstab
```
Each row shows "Macro name: spell that would fire now", then one icon per spell in the macro with what picks it under each: "Stealth", "Shift", "Ctrl", "Alt" or "No key". The one that would fire is lit gold. Hold Shift and Eviscerate lights up; go into stealth and it's Ambush. While you hold Shift, Ctrl or Alt, the spell's full tooltip shows above the helper (turn this off in Options). Hover an icon for its tooltip any time.

- **Nothing ticked?** It follows the first macro with `/cast [` in it, so a single macro works with no setup.
- **Shift or Ctrl does something else?** WoW binds Shift+1 to 6 to switching action bars, Ctrl+S to sound, and more, and those win over your macro. The row shows a red line like "Shift+3 is bound to Action Page 3". Click **Fix Shift/Ctrl keys** in Options (or type `/fpo fixkeys`) and those keys press your macro instead. This works for macros on Blizzard's own action bars. To undo it, rebind the key in Esc > Options > Key Bindings.
- **Size:** Options > Macro helper size.
- **Two-line macros** work too: if the first line's spell is on cooldown, the helper shows the next line's spell, like WoW does. That covers "Death Mark, else Eviscerate" on Shift.
- **It follows the macro, not WoW's usual rules.** Forever's Shank lets Ambush work out of stealth, so `[mod:alt] Ambush` shows Ambush on Alt.
- **It can't see combo points or energy**, and neither can the macro.
- It only shows things, so it updates and moves in combat too. It moves with the bar in Edit Mode (a blue box labelled "Forever Poisons macro") or `/fpo move`. Up to 6 macros and 6 spells each.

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
- Show the lockpicking button
- Low when less time than (2, 5, 10 or 15 minutes)
- Low when fewer charges than (off, 5, 10, 20 or 30)
- Alert when a poison wears off or gets low
- Send alerts to the Forever Metrics feed
- Play a sound when a poison gets low
- Open this window at a poison vendor
- Show the macro helper
- Show the spell's tooltip while Shift, Ctrl or Alt is held
- Macro helper size (Small, Normal, Large, Larger)
- Macros in the helper: a tick box for each macro with [conditions], and the Fix Shift/Ctrl keys button

## Commands
- `/fpo` opens or closes the window
- `/fpo move` unlocks the bar and the macro helper for dragging (run it again to lock). Edit Mode works too.
- `/fpo macro` lists the macros the helper follows
- `/fpo fixkeys` binds Shift/Ctrl/Alt + your macro's key to the macro, in place of whatever WoW had there
- `/fpo reset` puts the bar and the macro helper back in the default spot and size
- `/fpo scale 1.2` sets the bar size (0.5 to 2)
- `/fpo options` opens Options
- `/fpo debug` prints errors in chat. Turn this on if something looks wrong.

## Saved data
Everything is in `ForeverPoisonsDB`, for your whole account: settings, the bar's and macro helper's spots, the last vendor prices, locked boxes seen that the addon didn't list, and for each rogue their keep targets, left-click poisons, chosen box, known recipes, Poisons and Lockpicking skill and bag counts. Nothing is sent anywhere. Errors it catches are saved to `ForeverPoisonsDB.errors` (the last 40), so an uploaded `ForeverPoisons.lua` shows what failed.

## Limits
- Untested in game at release.
- The weapon's poison is found from the game's enchant ID and the weapon tooltip. The tooltip match uses poison names, so it works best in English.
- "To make" assumes one poison per craft, as on Classic.
- Buying doesn't check bag space.
- The lockpicking button reads the Lockpicking skill from your skill list; boxes match by tooltip text from the game's own strings, with English fallbacks.
