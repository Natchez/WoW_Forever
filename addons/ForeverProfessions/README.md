# Forever Professions (v0.2.13)

Shows which recipes use an item, and every profession across all your characters. Type `/fp` in game.

## What changed in 0.2.13
- Disenchanting. Weapons and armor (green, blue and purple) show what they disenchant into, with the odds: "Disenchant: 75% Soul Dust · 20% Greater Astral · 5% Large Glimmering". Hold Shift for the amounts, the Enchanting skill it needs, and what the materials are worth at the auction house.
- In `/fp` Recipes, a crafted weapon or armor piece shows the same under its materials, whether disenchanting beats selling it, and which of your characters can disenchant it.
- Price materials at the auction house now also prices the dusts, essences and shards when one of your characters has Enchanting.
- The odds are the standard Classic ones, worked out from the item's quality, item level and type; Forever may differ a little. Turn it off in Options: "Show what an item disenchants into".

## What changed in 0.2.12
- Fixed the "ForeverProfessions has been blocked from an action" popup. Pressing Shift over an item on your action bars (to see the top recipes) re-ran the button's own tooltip code, which tainted Blizzard's action bars; changing forms, stances or bar pages in combat was then blocked. Shift no longer redraws tooltips of action bar buttons or in combat: hover the button again to see the detail there.
- Recipe table updated from the latest saved files.

## What changed in 0.2.11
- **Learned at:** the skill a recipe is learned at shows in front of its name on the Recipes page, in the recipe details ("learned at 75") and in item tooltips ("(75)"), when it's known. See "Skill levels" below.
- **Live counts:** your current character's counts come straight from the game, so the window and tooltips change the moment your bags do, no `/reload`. Other characters still update when you log in on them.

## Install
1. Exit WoW.
2. Put the `ForeverProfessions` folder in your `Interface\AddOns\` folder, so you end up with `AddOns\ForeverProfessions\ForeverProfessions.toc`.
3. Log in. If Forever Metrics is installed too, Forever Professions copies the professions, bags and trainer lists it already saw, so your other characters show up straight away. It only reads Forever Metrics' data and never changes it.

## Item tooltips, a step at a time
Items no recipe uses get nothing. For the rest:

- **Hover:** who has it: an `On hand` line with the total, then one line per character with their count (bags and bank together; this character first, then most first), then `Crafting: 2 skill-ups · 17 recipes`. "On hand" shows on crafting materials and anything a recipe uses, not on gear.
- **Hold Shift:** the same counts, then the top 3 recipes, each with its icon. Skill-ups you can make right now come first, then skill-ups you're short of materials for, then anything else you can make. Each row says which character knows it and either how many you can make, which other character has the material, or what's missing. Then a line like `+ 14 more · 1 to learn at trainer`.
- **Alt-click the item** (in your bags, the bank, or a chat link): a panel with every recipe that uses it, grouped into Skill-ups, Can make, Other recipes and Learn at trainer. Click a recipe to open it in the Recipes page.

- **Herbs and ore (new in v0.2.10):** a `Gather: Herbalism 160` line with the skill it takes to pick or mine, and your rank on the right, coloured like a recipe: orange, yellow, green or grey for how likely a skill-up is, red if you can't gather it yet. On a character without that profession it shows your best other character who has it. Covers every Classic herb, ore and stone; the skills come from Forever's node data on Wowhead. Things gathered from more than one kind of node (Thorium Ore, stones, Swiftthistle) show the lowest.

Options > Tooltips turns each step on or off, and can leave out your other characters or grey recipes.

## The /fp window
- **Overview:** a card for each character's professions: skill, how many recipes you can craft now, what a trainer would teach you now and what it costs, and the best skill-up recipe. Tabs switch between all characters and one.
- **Recipes:** one profession at a time (`<` and `>` switch), grouped by colour. Filters: Skill-ups, Can make, Learnable, All. Search by recipe or material name. Pick a recipe to see its materials, how many you have, and which other character has what you're missing. **Link in chat** posts it.
- `/fp copper bar` opens Recipes searching for "copper bar".
- A **/fp** button sits just outside the right edge of your profession window and opens Recipes on that profession (turn it off under Options > Tooltips).
- Controller: LB/RB switch character (Overview) or profession (Recipes), D-pad up/down moves, A enters, B backs out, X changes the filter. You can also bind a key or button to "Open / close Forever Professions".

## Auction house prices (new in v0.1.6)
- **Getting prices:** at the auction house, click **Price materials** (just outside the right edge of the AH window). It looks up, one at a time, every material your characters' recipes use and every item they make. Click it again to stop. Anything you browse or search at the AH is also recorded as you go.
- **What's kept:** the lowest buyout per item, saved per realm and faction and shared by all your characters. Prices are only as fresh as your last look, and tooltips say how old they are.
- **Tooltips:** `AH: 12s 50c each · 2h ago` on hover; Shift adds what a stack is worth.
- **Recipes page:** each material's cost, then `Materials 12s · Sells for 20s · Profit 8s` (or Loss). Materials with no listings are counted as "not priced", so the total can be low. Vendor-bought materials (Weak Flux, thread) only show an AH price if someone lists them.
- Options > Tooltips > "Show auction house prices" turns the tooltip line off.

## Camp features (new in v0.2.1)
Hover a campfire or a camp feature on the ground, or the item that places it, and the tooltip says what it gives at your level, so you can tell what's on the ground before sitting there for a minute:

- **Sharpening Wheel** Strength, **Lodestone** melee Attack Power, **Enchanted Lute** Armor (plus stats and resistances), **Faction Banner** Spirit, **First Aid Kit** Stamina, **Incense Candle** Intellect, **Mana Well** mana per 5 sec, **Fish Bowl** 8% stats, **Camp Chair** 2% crit, **Camp Tent** rested XP.
- Upgrades (Master Forge, Loom, Greenhouse, Repair Bot...) show their base's buff plus what they add.
- Each line notes the class buff it doesn't stack with (for example, the Lute and Mark of the Wild).
- Campfires show how many features they hold (Basic 3, Journeyman 5, Expert 10).

Values come from Forever's spell data and step up with your level. Turn it off under Options > Tooltips.

## Waylaid Crates (new in v0.2.3)
A Waylaid Crate's tooltip lists the bundles that fill it ("- 20 Copper Ore"). Under that list, Forever Professions adds which of your characters hold each material, from their bags and bank as of their last login:

    Who has it:
      Copper Ore (20): Ollie 29 · Gene 13
      Tin Ore (20): Gene 24 · Ollie 10
      Silk Cloth (20): nobody

A material turns green when one character has enough for the bundle on their own. Turn it off under Options > Tooltips.

## Where the data comes from
- **Recipes and their colours:** read when you open a profession window. Colours are as of that moment, so open the window again after skilling up.
- **Training (from v0.1.3):** recipes you buy at a trainer count as known right away, and Journeyman, Expert and Artisan raise your skill cap right away, no reload or window needed. A just-learned recipe is listed in white under "Just learned" until you open the profession window, which gives its colour. Skill-ups update from the chat message.
- **Bags** (including the reagent bag): live for the character you're on, read straight from the game. Saved for your other characters whenever your bags change. **Bank:** the game's count once you've opened your bank this session, else what was saved at your last visit.
- **Skill levels** ("learned at 75"): from trainer lists (each trainer visit fills in that profession) and the recipe table. Recipes no trainer list has shown yet have no number. About two thirds of your recipes have one now; visiting each profession trainer once fills in most of the rest.
- **Trainers:** whatever a profession trainer lists when you talk to it. Forever Metrics reads the full list (every filter); Forever Professions adds what it found while you're still at the trainer, and again when you close it.
- **Other characters** update when you log in on them.
- **Every recipe in a profession (from v0.2.0):** opening a profession window also saves every recipe the game lists there, learned or not, with its materials, shared by all your characters. Recipes nobody has learned show as **Not learned yet** (grey) in tooltips, the Alt-click panel and the Recipes page, so a material like Pristine Leather shows what it's for even before you can make any of it. `/fp debug` prints how many learned and unlearned recipes each window listed.
- **Materials of recipes you don't know** also come from a recipe table built from Wowhead's Classic data (`Data.lua`, made by `tools/recipes.py`). Some Forever-only recipes aren't on Wowhead. Their materials fill in once any of your characters learns them.

## Commands
- `/fp`: open or close the window
- `/fp options`: tooltip options
- `/fp <text>`: search recipes and materials
- `/fp debug`: print errors in chat if something isn't working

## Error log (v0.2.8)
Errors Forever Professions catches are saved to `ForeverProfessionsDB.errors` (the last 40), so an uploaded `ForeverProfessions.lua` shows what failed. `/fp debug` still prints them as they happen.
