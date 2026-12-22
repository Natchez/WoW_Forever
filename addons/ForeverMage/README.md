# Forever Mage (v0.1.1)

A mage kit in one spot. `/fmage` shows your conjured water and food with a button that tops them up one cast at a time and another that trades them to your target, plus your reagents with keep amounts and a one-click restock at a reagent vendor. A small travel popup (minimap button or a key) holds your teleports and portals.

Mages only. On other classes it loads and does nothing.

## What changed in 0.1.1
- The Top up and Trade buttons fit inside the window ("All full" and "Trade 10 + 10").
- Reagents you don't restock show as icons with a count only; hover one for its name.
- The travel popup no longer says "10s cast": teleports always take 10 seconds, so it only marks the ones you still need to learn.

## What changed in 0.1.0 (first release)
- New addon. The `/fmage` window (conjure, trade, reagents and restock), the travel popup with its minimap button and key binding, low-supply alerts, the duo glow, and Options.
- Untested in game at release. If something is off, run `/fmage debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverMage` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverMage\ForeverMage.toc`.
3. Log in on a mage and type `/fmage`. The travel popup opens from the minimap button.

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

## Travel popup
A small box with **Teleport** (Orgrimmar, Undercity, Thunder Bluff; Stormwind, Ironforge, Darnassus for Alliance) and your rune count, and **Portal** under it. Click a city to cast. Spells you don't know yet are greyed with "learn at 30" (or "at your trainer" once you're the level). The Portal row says "level 40" until then. The box closes when you click a city.

Open it with:
- **The minimap button:** left-click for the travel popup, right-click for `/fmage`. Drag it around the minimap. Hide it in Options.
- **A key:** Esc > Options > Key Bindings > AddOns > Forever Mage > "Open / close the travel popup". There's one for the `/fmage` window too.
- `/fmage travel`.

It can't open or close in combat. Move it with Edit Mode (a blue box labelled "Forever Mage travel") or `/fmage move`.

## Alerts
When your conjured water or food drops below the low limit (5 by default, in Options), or you're down to 1 Rune of Teleportation, you get one line, once until you've restocked. If **Send alerts to the Forever Metrics feed** is on and Forever Metrics is installed with its activity feed on, it goes to the feed; otherwise to chat as `Forever Mage: ...`.

## Duo glow
When someone in your party says a message with "water", "food" or "drink", the top-up button and the conjure rows glow for 30 seconds. "port", "portal", "teleport" or "tele" makes the minimap button and the travel popup glow. It listens to party chat, and to whispers from party members or your Forever Metrics duo partner. English words only. Turn it off in Options.

## Options
Under the window's gear button (or `/fmage options`):
- **Reagents:** Restock Rune of Teleportation, Light Feather, Rune of Portals, Arcane Powder (the last two are greyed out until you reach their level)
- **Conjure:** Top up water to (off, 10, 20, 40, 60 or 80), Top up food to, Alert when water or food is under (off, 3, 5, 10 or 20)
- **General:** Send alerts to the Forever Metrics feed, Open /fmage at a reagent vendor, Glow when your duo partner asks, Show the minimap button

## Commands
- `/fmage` opens or closes the window
- `/fmage travel` opens or closes the travel popup
- `/fmage move` unlocks the travel popup for dragging (run it again to lock). Edit Mode works too.
- `/fmage reset` puts the travel popup and the minimap button back
- `/fmage options` opens Options
- `/fmage debug` prints errors in chat. Turn this on if something looks wrong.

## Saved data
Everything is in `ForeverMageDB`, for your whole account: settings, the window and popup spots, the minimap button's spot, the last vendor prices, and for each mage their keep amounts and level. Nothing is sent anywhere. Errors it catches are saved to `ForeverMageDB.errors` (the last 40), so an uploaded `ForeverMage.lua` shows what failed.

## Limits
- Untested in game at release.
- The trade button uses the game's trade calls from a click; if the items don't land in the trade window, drag them in and say so.
- Keyword matching for the duo glow is English-only.
- Buying doesn't check bag space.
