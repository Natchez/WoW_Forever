# Forever Auctions (v0.1.1)

Search the auction house by what the tooltip says, not just the name: "elemental", "chance on hit", "resistance", "+fire damage". A drawer opens on the right edge of the auction house. Type `/fauc` for help.

## What changed in 0.1.1
- The text search now keeps all of Blizzard's filters (Usable, rarity, level range, name, category). It presses Blizzard's Search first and pages through exactly that search, so the text only narrows it. The drawer says "+ your Blizzard filters" when they're in use.

## What changed in 0.1.0 (first release)
- New addon. Untested in game at release. If something is off, run `/fauc debug` and say what it prints.

## Install
1. Exit WoW.
2. Put the `ForeverAuctions` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverAuctions\ForeverAuctions.toc`.
3. Log in and open the auction house.

## Using it
1. Set Blizzard's search the way you like it: category, name, level range, Usable, rarity. The text search presses Blizzard's Search for you and keeps every one of those filters, then checks the tooltip on top. A smaller category is faster.
2. In the drawer, type what the tooltip should say and press Enter (or Search). Every word must appear somewhere in the tooltip; put "a phrase in quotes" to keep words together.
3. It pages through the results and reads each tooltip (WoW allows about one page of 50 a second). A bar shows how far it is; **Stop** ends it early.
4. Matches list the cheapest buyout each, how many are up, and the line that matched. **Click** a match and Blizzard's list looks it up, so you buy it there as usual. **Shift-click** links it in chat.

Presets: vs Elementals, vs Undead, vs Demons, vs Beasts, Chance on hit, Resistance. **+ Save** keeps what's in the Text box as your own preset; right-click one of yours to remove it.

The tab on the drawer's edge opens and closes it.

## Commands
- `/fauc <text>` search now (auction house open)
- `/fauc stop` stop a search
- `/fauc debug` print errors and which auction house Forever uses. Errors are also saved to `ForeverAuctionsDB.errors`.
