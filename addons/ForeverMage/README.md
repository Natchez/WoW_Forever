# Forever Mage (v0.2.3)

A mage kit in one spot. `/fmage` shows your conjured water and food with a button that tops them up one cast at a time and another that trades them to your target, plus your reagents with keep amounts and a one-click restock at a reagent vendor. A small mage bar stays on screen: one icon for teleports and portals, one that eats and drinks in a click, and one for your mana gem.

Mages only. On other classes it loads and does nothing.

## What changed in 0.2.3
- Fixed: the Arcane Blast box often didn't show your stacks until the fight ended. In combat Forever hides buff details from addons, so the box now counts your Arcane Blast casts itself (18 sec from the first cast, up to 4) and works out the spell power from your Intellect and the spell power it saw before the fight ("~" in front). Out of combat it lines up with the game's own numbers again.

## What changed in 0.2.2
- **Arcane Blast spell power:** after each Arcane Blast, a small box under the mage bar shows your arcane spell power with the stacks (each adds 12% of your Intellect, up to 4), how much the stacks added, the stack pips and the seconds left. It hides when the stacks drop. Handy for judging your next Arcane Wrath. Turn it off in Options > General. A "~" in front means the game didn't count the stacks in its own number, so the addon worked them out.

## What changed in 0.2.1
- A **mana gem** icon on the mage bar, once you know Conjure Mana Agate (level 28). Left-click uses your best gem, in combat too; with no gem it conjures one. Shows the 2 minute cooldown.

## What changed in 0.2.0
- New **mage bar**: two icons on screen. Travel pops up a row of city icons; food & water eats and drinks in one click (right-click opens the window, shift-click conjures). See "Mage bar" below.
- The minimap button is now off by default, since the bar does the same job. Turn it back on in Options if you want it.
- `/fmage move` moves the bar; `/fmage move travel` moves the old travel popup.

## What changed in 0.1.1
- The Top up and Trade buttons fit inside the window ("All full" and "Trade 10 + 10").
- Reagents you don't restock show as icons with a count only; hover one for its name.
- The travel popup no longer says "10s cast": teleports always take 10 seconds, so it only marks the ones you still need to learn.

## What changed in 0.1.0 (first release)
- New addon. The `/fmage` window (conjure, trade, reagents and restock), the travel popup with its minimap button and key binding, low-supply alerts, the duo glow, and Options.
- Untested in game at release (the bar is new in 0.2.0). If something is off, run `/fmage debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverMage` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverMage\ForeverMage.toc`.
3. Log in on a mage. The mage bar shows near the bottom middle of the screen; type `/fmage` for the window.

## The /fmage window
The header shows `Mage Kit · <character>`, your level, and a gear button that opens **Options** (click it again to go back).

**Conjure.** One row for water and one for food: the item your highest known rank of Conjure Water / Conjure Food makes, its rank, when the next rank comes ("next rank at 30", or "rank 4 at your trainer" once you're the level), and how many you carry (orange when under the target). Only that rank's item is counted.
- **Top up to 20 / 20:** each click casts Conjure Water or Conjure Food, whichever is further below its target (water on a tie). When both are at their targets it says "Water and food are full" and does nothing. The targets are in Options.
- **Trade 10 + 10:** target a friendly player standing next to you and click. It opens a trade and puts up to 10 water and 10 food in it (splitting a stack if needed). You still click Trade yourself.

**Reagents.** Rune of Teleportation, Light Feather, Rune of Portals (from level 40) and Arcane Powder (from level 56).
- Reagents with **Restock** turned on in Options show a row: icon, name, how many you have (orange when under your keep amount) and **Keep** with `-` / `+` in steps of 5 (0 is off). Rune of Teleportation is on by default with Keep 10.
- The rest show as a row of icons with how many you have; hover one for its name. Reagents you don't need yet are faded.
- **The restock line**, for example: "At a reagent vendor it buys 7 Rune of Teleportation · 70s". The cost uses the vendor's prices when one is open, else the last reagent vendor you visited, else it's left out.
- **Restock** buys the whole shortfall in one click, when a vendor selling those reagents is open.

**At a vendor:** when you talk to a vendor who sells a reagent you restock, the window opens beside the vendor window and closes when you walk away (only if it opened itself). Turn this off in Options.

**In combat** the window can't open, close or move, and the top-up button keeps casting what it was set to until the fight ends. Counts keep updating. WoW doesn't allow addon buttons that cast spells to change in combat.

## Mage bar
Two icons in a small box. Move it with Edit Mode (a blue box labelled "Forever Mage") or `/fmage move`. Hide it in Options.

**Travel (left).** Your capital's teleport icon with your Rune of Teleportation count. Click it and a row of city icons pops up: teleports on top and, from level 40, portals under them. Click a city to cast; hover one for its name. Cities you haven't learned are grey. The row closes after a cast, with Escape, or when the mouse has been away for a few seconds. It glows blue when your duo partner asks for a port.

**Food & water (right).** The water icon with how many you carry, and bread with its count in the top corner.
- **Left-click: eat and drink.** It uses your best conjured water and food at the same time (the highest rank in your bags, even water someone traded you). Full mana means it only eats; full health means it only drinks. With no conjured water or food in your bags, left-click conjures instead.
- **Shift-click:** conjures one, whichever is further below its top-up target.
- **Right-click:** opens or closes the Mage Kit window.
- It glows orange when your duo partner asks for water, or when you're under the low limit (the count turns orange too).

**Mana gem (third icon).** Shows once you know Conjure Mana Agate (level 28). Gems are single use, you can carry one of each kind, and they share a 2 minute cooldown, which the icon shows as a sweep.
- **Left-click:** uses your best gem. This works in combat. When you carry more than one, the click tries them best first, so after the cooldown the next click uses the next gem. With no gem it conjures one (out of combat).
- **Shift-click:** conjures the best gem you know and aren't carrying, so you can keep one of each.
- The number on it is how many gems you carry; it's faded when you have none.

In combat the counts keep updating, but what a click does only changes after the fight (WoW doesn't allow it sooner). You can't eat, drink or teleport in combat anyway, and the travel row can't open in a fight.

## Travel popup
A small box with **Teleport** (Orgrimmar, Undercity, Thunder Bluff; Stormwind, Ironforge, Darnassus for Alliance) and your rune count, and **Portal** under it. Click a city to cast. Spells you don't know yet are greyed with "learn at 30" (or "at your trainer" once you're the level). The Portal row says "level 40" until then. The box closes when you click a city.

Open it with:
- **The minimap button** (off by default; turn it on in Options): left-click for the travel popup, right-click for `/fmage`. Drag it around the minimap.
- **A key:** Esc > Options > Key Bindings > AddOns > Forever Mage > "Open / close the travel popup". There's one for the `/fmage` window too.
- `/fmage travel`.

It can't open or close in combat. Move it with Edit Mode (a blue box labelled "Forever Mage travel") or `/fmage move travel`.

## Alerts
When your conjured water or food drops below the low limit (5 by default, in Options), or you're down to 1 Rune of Teleportation, you get one line, once until you've restocked. If **Send alerts to the Forever Metrics feed** is on and Forever Metrics is installed with its activity feed on, it goes to the feed; otherwise to chat as `Forever Mage: ...`.

## Duo glow
When someone in your party says a message with "water", "food" or "drink", the bar's food & water icon, the top-up button and the conjure rows glow for 30 seconds. "port", "portal", "teleport" or "tele" makes the bar's travel icon, the minimap button and the travel popup glow. It listens to party chat, and to whispers from party members or your Forever Metrics duo partner. English words only. Turn it off in Options.

## Options
Under the window's gear button (or `/fmage options`):
- **Reagents:** Restock Rune of Teleportation, Light Feather, Rune of Portals, Arcane Powder (the last two are greyed out until you reach their level)
- **Conjure:** Top up water to (off, 10, 20, 40, 60 or 80), Top up food to, Alert when water or food is under (off, 3, 5, 10 or 20)
- **General:** Send alerts to the Forever Metrics feed, Open /fmage at a reagent vendor, Glow when your duo partner asks, Show the mage bar, Show the minimap button (off by default)

## Commands
- `/fmage` opens or closes the window
- `/fmage travel` opens or closes the travel popup
- `/fmage move` unlocks the mage bar for dragging (run it again to lock). Edit Mode works too.
- `/fmage move travel` does the same for the travel popup
- `/fmage reset` puts the bar, the travel popup and the minimap button back
- `/fmage options` opens Options
- `/fmage debug` prints errors in chat. Turn this on if something looks wrong.

## Saved data
Everything is in `ForeverMageDB`, for your whole account: settings, the bar, window and popup spots, the minimap button's spot, the last vendor prices, and for each mage their keep amounts and level. Nothing is sent anywhere. Errors it catches are saved to `ForeverMageDB.errors` (the last 40), so an uploaded `ForeverMage.lua` shows what failed.

## Limits
- Untested in game at release (the bar is new in 0.2.0).
- The trade button uses the game's trade calls from a click; if the items don't land in the trade window, drag them in and say so.
- Keyword matching for the duo glow is English-only.
- Buying doesn't check bag space.
