# Forever Metrics (v0.17.26)

A RuneMetrics-style tracker for World of Warcraft: Forever. It keeps an activity feed and stats for every character, and you can swap between characters or view totals for your whole account.

## What changed in 0.17.26 (spell power on spell tooltips)
- New: spell tooltips show your typical hit and how much your spell power adds to it, learned from your own casts. See [Spell power on spell tooltips](#spell-power-on-spell-tooltips-new-in-v01726).
- `/fm spells` lists what it has learned, and says if Forever hides the damage numbers it needs.

## What changed in 0.17.25 (talent planner moves to the stats page)
- **The in-game talent planner is gone.** It never managed to read Forever's talent trees. It now lives on the stats page instead: open a character and pick the **Talents** tab. That planner uses Forever's own reworked trees from Wowhead's Forever talent calculator.
- The **Plan** and **Plan lv 60** buttons beside Blizzard's talent window are gone too, so the addon no longer adds anything to that window. `/fm talents` now points you to the stats page. `/fm talents test` still prints what the game's talent functions return.
- Your spent talents are still saved (from v0.17.24), and the page's **Start from my talents** button loads them into a plan.

## What changed in 0.17.24 (gear for the stats page)
- **Your gear is saved for the stats page.** Each character's equipped items (name, quality, item level, enchant, icon) are saved when you log in and whenever you change gear, so the download page can show a **Gear** tab on each character, like an armory.
- **Your spent talents are saved too**, when you log in and when you spend a point, so the Gear tab can list them.
- Read-only: it only asks the game what you're wearing. Blizzard's character window isn't touched.
- Log in on each character once after updating so its gear shows up on the page.

## What changed in 0.17.23 (hide chat fix)
- **Hide chat until used works now.** It checked the mouse with a game function Forever doesn't have, so it failed 20 times a second and the chat never faded. It now asks each chat window directly.
- If it ever keeps failing again, it stops after 20 errors in a row, shows the chat, and notes it in the error log (`/fm errors`). `/reload` tries again.

## What changed in 0.17.22 (hardening and trimming)
One of us kept having to turn the addon off, most likely because of Blizzard's "blocked from an action only available to the Blizzard UI" popups. This release takes out the riskiest parts and makes the rest fail quietly into the error log.

**Removed:**
- **Character stats pane rows** (Options > Character, `/fm stats`): they hooked into Blizzard's character pane, the top suspect for those popups, and the rows never showed up in game anyway.
- **Blizzard combat text options** (the "Blizzard" tab under Combat Text): those game settings did nothing on Forever. The page is now just **Floating Text**.
- **Test probes:** `/fm minimap test`, `/fm threat test` and `/fm threat watch`. `/fm threat move` still works.
- **Decline duels** no longer closes Blizzard's duel popup itself (that tainted it); it declines with the game's own decline, which closes the popup on its own.
- **Unit Frames** options no longer redraw Blizzard's health and mana text; if a change doesn't show, `/reload`.

**Hardened:**
- With "Hide Blizzard's XP bar" off (the default), Blizzard's XP bar is never touched. With it on, nothing changes on Blizzard's frames during combat; it waits for the fight to end.
- The chat tweaks don't touch the chat windows at all unless they're turned on.
- Sell junk checks each slot still holds the same grey item before selling it, and stops at once if the merchant closes or anything goes wrong.
- More entry points (the feed, tooltips, gathering tooltips, mail, talent planner buttons, the window, `/fm` commands and settings) now save their errors to the error log instead of showing Lua errors.

Old settings from removed features stay in your saved file, unused.

## Install
1. Exit WoW.
2. Put the `ForeverMetrics` folder in your AddOns folder:
   - Beta: `World of Warcraft\_classic_beta_\Interface\AddOns\`
   - Live (Nov 4): use whatever folder Forever installs into, under `Interface\AddOns\`
3. Log in on each character once. Each character starts tracking from that point on.

## Commands
- `/fm` opens or closes the window
- `/fm session` prints a recap of the current session in chat
- `/fm debug` shows errors in chat, which is useful if something isn't tracking
- `/fm feed` turns the on-screen feed on or off
- `/fm feed lines 5`, `/fm feed hold 60`, `/fm feed scale 1.2` set how many lines stay on screen together, how many seconds the feed stays after the last new entry before fading out, and its size
- `/fm feed test` shows a sample entry and prints whether the feed is on, visible, and on screen. `/fm feed reset` puts it back in its default spot.
- `/fm move` unlocks the feed for dragging without Edit Mode (run it again to lock)
- `/fm gold` lists every character's gold and the total.
- `/fm errors` lists the last 10 saved errors; `/fm errors clear` empties the log.
- `/fm farm` prints this character's farming stats per mob: kills, coin and vendor value per kill, cloth per kill and value per hour. The full list is under Farming in the `/fm` window.
- `/fm spells` lists your damage spells with their typical hit, crit rate and spell power's share; `/fm spells clear` starts this character's over.
- `/fm threat move` unlocks the threat meter for dragging (run it again to lock).

## The window (redesigned in v0.9.0)
`/fm` opens a larger window with a side menu on the left. Some sections have tabs along the top.

- **Home:**
  - **Dashboard:** six cards, refreshed every few seconds:
    - This session: time, XP and XP/hr, kills, quests, nodes, gold, best loot
    - Next level: progress bar, rested XP, time to level
    - Duo: your partner's character, level, zone, and time together (**Open** jumps to the Duo page)
    - Last level-up (**Replay** shows the pop-up again)
    - Recent finds (hover for the item tooltip)
    - This character: lifetime totals
  - **Details:** the full stats page.
- **Activity:** Feed, Loot log, and Luck tabs.
- **Gathering** and **Combat**
- **Duo:** Partner (scoreboard and highlights) and Options tabs.
- **Options:**
  - **Interface:** tabs for XP Pill, Feed, and Level Up
  - **Floating Text**
  - **Threat Meter**
  - **Minimap**
  - **Unit Frames**
  - **Tooltips**
  - **Chat**
  - **Quality of Life**

The window title shows the installed version, like "Forever Metrics v0.17.26", and so does the "loaded" line in chat at login.

`<` and `>` at the top right switch characters (including "All Characters") on pages that show one character's data. `/fm settings` opens straight to the Options pages.

## XP pill
A small pill shows your level and current XP, with a thin progress bar along the bottom. The bar is gold, and turns blue while you have rested XP (from v0.16.3, on the dashboard's Next level bar too); a fainter blue strip past it shows how far your rested XP reaches. Hover it, or bind "Expand / collapse XP pill" to a key or controller button, to open the details: XP to level, rested XP, xp/hr, estimated time to ding, and session stats. Every XP gain pops a "+245 xp" beside it that grows, then fades away. It dims in combat.

- `/fm pill` turns it on or off. `/fm pill scale 1.2`, `/fm pill reset`, and `/fm pill test` are also available.
- `/fm xpbar` hides or shows Blizzard's XP bar.

## Activity
The Activity section has three tabs:
- **Feed**: everything that's happened, newest first. Blues and epics get a "RARE FIND!" tag.
- **Loot log**: how many drops of each quality you've looted, cloth totals (linen, wool, silk...), and recent green-or-better finds with the mob, zone, and kill number they dropped on.
- **Luck**: your drop rates (like "1 green per 42 kills"), kills since your last green and blue, your longest drought, your luckiest zones, your most-hunted mobs, and a log of every blue you've found.
- **Waylaid Crates (v0.17.9)**: the Luck tab shows how many crates you've looted and how often ("1 per 431 kills"), counting ones looted before this version, plus Craftsman's Writs, the zones that dropped them, and kills since your last crate. Each crate also gets a feed line with the kills since the previous one. From v0.17.15, hovering a crate or writ shows the same numbers on its tooltip: how many you've looted across your characters and how often, how many of that crate, and kills since your last crate.

Loot tracking counts each corpse once and skips gathering nodes. From v0.16.1 it also tallies every item you loot by name, quality and count, so the stats page can list loot of every quality, poor and common included. It started with v0.4.0, so older kills don't count toward your rates.

## Duo mode (new in v0.5.0)
Play with someone else who runs Forever Metrics and the two addons link up.

- **Pairing:** when someone in your guild or group is running Forever Metrics, a popup asks whether to add them as your duo partner. Accept once on each side. After that, every character on their account is recognized automatically, alts included.
- **Staying connected:** if you share a guild, you reconnect on login even when you aren't grouped. Otherwise you connect once you group up.
- **What you see:**
  - A small pink strip under the XP pill with your partner's character, level, and XP progress. Click it to open the Duo tab.
  - Their level-ups, rare finds, deaths, and skill and gathering milestones in your on-screen feed.
  - A **Duo** tab with what they're playing right now, a head-to-head scoreboard (account totals), "together" stats (time, kills, quests, and levels while grouped), and their recent highlights.
- **Commands:**
  - `/fm duo` lists your partners and whether they're online
  - `/fm duo add Name` sends a pairing request to a character
  - `/fm duo name Nickname` renames your partner (use `/fm duo name Partner Nickname` if you have more than one)
  - `/fm duo remove Name` unpairs
  - `/fm duo ping` looks for your partner again right now
- **Notices:** "is online" and "logged off" notices appear in the on-screen feed, not in chat. When your partner logs out, Forever Metrics notices right away and hides the "No player named X is currently playing" errors its own background updates would otherwise cause.
- Both of you should run the same version of Forever Metrics.

## Level-up celebration (new in v0.7.0)
From v0.15.0 the pop-up has two columns: your new level, how long the last one took, stat gains and talent points on the left, and a scrolling list of skills on the right: what's new this level, then everything coming at the next level that brings new skills, with each skill's training cost. From v0.16.5 each section heading shows its training cost on the right: **New this level** totals what you haven't trained up to this level ("incl. skipped" means it counts skills you skipped at earlier levels too), and **Next up** shows the next level's cost and the total of both. On a controller, the D-pad scrolls the list.

When you ding, a pop-up shows your new level, how long the last level took, your stat gains, any new talent point, and the class skills that just unlocked at your trainer, with their costs and your gold.

- **New skills:** the list comes from three places: your class trainer (visit it once and it remembers the full list, including skills you're too low for), your spellbook (every spell it lists with the level it's learned at), and any spell you learn right around the ding. Each skill shows **learned**, its training cost, or **at trainer**. On a level with nothing new, it shows "New skills at level N" with the next level's skills and their icons (v0.11.3). Upcoming skills come from the trainer, so they need a successful trainer read. Before v0.14.1, each spell kept only its highest rank (Forever's trainer reports skills differently from Classic), so visit each class trainer once after updating to fill in every rank. This keeps it accurate to Forever, with no hard-coded spell lists.
- **In combat:** if you level up mid-fight, the pop-up waits until combat ends.
- **No missed levels (v0.11.5):** levels are tracked by comparing your real level with the last one recorded, after every level event and at the end of each fight. So a ding from a kill, where Forever hides the event's values, is still recorded. If you gained levels while the addon wasn't running, they're logged at login (without a pop-up).
- **Blizzard's banner:** the pop-up waits until Blizzard's own "You've Reached Level N" banner has finished (up to 8 seconds), so they don't overlap. Turn on **Hide Blizzard's level-up banner** under Options > Interface > Level Up to skip Blizzard's and show ours right away (v0.11.4).
- **Closing it:** click "Nice!", or press Esc, A, or B. It also fades out on its own after 30 seconds, and you can drag it to move it.
- **Replay:** to see your last level-up again, click **Replay** on the Home dashboard or under Options > Interface > Level Up, or type `/fm levelup last`. Each character remembers its own last ding, even when the pop-up is turned off. If nothing is saved yet, it rebuilds the pop-up for your current level, without stat gains.
- **Skill tooltips (v0.11.0):** each new skill shows its icon, and hovering it shows the spell's tooltip. Skills saved before v0.11.0 show a short summary until you visit your trainer again. The pop-up stays open while your mouse is over it.
- **Checking the skill list:** `/fm levelup check` shows what each source can see and lists the skills for your current level and the next two. Run it with your class trainer open and it also prints the trainer's first few entries, which shows why a trainer read fails. If reading the trainer fails, a chat message says so once.
- `/fm levelup test` previews it, and `/fm levelup` turns it on or off.

## Floating text (new in v0.10.0)
Options > **Floating Text** is our own floating text for gains. It rises above your character, one item at a time so nothing overlaps:
- Money (+1g 20s), items looted with their icon (you choose the quality threshold), reputation (+25 Stormwind), skill-ups (+1 Mining (76)), and optionally XP
- Quick gains, like several coins or kill XP plus quest XP, combine into one total
- New lines come in at the bottom and push older ones up, with a gap between them. "Space between lines" sets the gap (v0.11.0).
- Options for text size and for hiding it during combat
- To move it, use Edit Mode (the "Forever Metrics Floating Text" box) or `/fm fct move`. `/fm fct reset` puts it back.
- `/fm fct test` shows samples, and `/fm fct` turns it on or off.

**No damage text:** Forever blocks addons from reading the combat log, so floating gains don't show damage or spells. (Spell cast and hit text was tried in v0.11 and removed in v0.12.0. The Blizzard combat text options were removed in v0.17.22: they did nothing on Forever.)

## Professions and inventory (new in v0.16.0)
Forever Metrics now remembers, for each character, what the stats page needs to show your crafting:
- **Recipes:** every recipe you know, with its icon, what it makes and its reagents. Saved when you open a profession window (Enchanting's too).
- **Trainer recipes:** when you open a profession trainer, every recipe it teaches and the skill each needs. That's how the page lists what you could learn now and what's coming up.
- **Bags and bank:** what you're carrying, refreshed as your bags change. The bank is saved when you open it.

Nothing new shows in game. To fill the page in: open each profession window once, visit each profession trainer once, open your bank once, then log out and send your saved-variables file.

## Unit frames (new in v0.13.0)
Options > **Unit Frames** has switches for Blizzard's own player, target and party frames:
- **Always show health and mana numbers**, instead of only when you hover the bar
- **Health and mana text:** numbers, percent, both, or only on hover (on clients that have this setting)
- **Show health and mana as a percent** (on clients that have this setting instead)
- **Show target of target** and **Show your target's cast bar**

These are game settings, so WoW saves them itself. Options this client doesn't have are hidden, and they can't be changed in combat. If the health and mana text doesn't change right away, it takes effect on `/reload`.

## Chat (new in v0.8.0)
- **Hide chat buttons (keeps the tabs):** hides the chat menu, channel, voice, and social buttons, each chat window's scroll buttons and bar, and the combat log filter bar. The chat tabs stay visible. The buttons stay hidden even when chat fades in on hover, and turning the option off brings them back.
- **Hide chat until you mouse over it or type (new in v0.16.2):** chat windows, tabs and chat buttons stay fully invisible. They fade in while your mouse is over a chat window or its tabs, or while you're typing (press Enter), and fade out about 1.5 seconds after. New messages don't bring chat back on their own, so check it now and then for whispers. Links in invisible chat can still be clicked.
- **Hide the chat window background:** makes every chat window's background fully transparent, so you see just the text. It uses WoW's own chat opacity setting, and turning it off restores the opacity you had before. Blizzard may still briefly show the background while your mouse is over the chat.

## Threat meter (new in v0.17.0)
A small list of threat on your target, shown in combat with a hostile target and hidden after. It uses the game's own threat numbers, since Forever blocks the combat log.
- **Rows:** you, your pet and your party, highest threat first, in class colours. `[T]` and `[H]` mark the group's tank and healer when roles are set; otherwise it's just names and classes. A gold edge marks whoever the mob is attacking. Your row has a gold outline and turns yellow, orange, then red as you near the warning point.
- **Warning:** when you don't have aggro and reach 90% (or the % you pick), a "PULLING AGGRO" banner shows mid-screen and a `[T]` line goes into the feed, with an optional sound. It shows once per climb and re-arms when you drop back down.
- **Options > Threat Meter:** on/off, everyone or just you, the warning and its %, sound, hide when solo with no pet, and size.
- **Moving it:** Edit Mode (it shows sample rows), or `/fm threat move` to unlock and lock it.

## Talent planner (moved to the stats page in v0.17.25)
The talent planner is on the stats page now: open a character and pick the **Talents** tab. The in-game planner (v0.17.5 to v0.17.24) couldn't read Forever's talent trees. `/fm talents test` still prints what this client's talent functions return.

## Shops on the minimap (new in v0.17.4)
Options > Minimap switches on Blizzard's town tracking, so shop icons show on the minimap: Repair, Food & Drink, Innkeeper, Flight Master, Mailbox, Banker, Auctioneer and the trainers are on by default; Stable Master, Ammunition, Poisons, Reagents and Item Upgrade are there to tick. Types this game doesn't have are hidden.
- **Only in towns:** shop icons show while you're resting (a city or an inn) and clear away outside.
- Gathering tracking (herbs, minerals) isn't touched. For the shop types listed, this page wins over the minimap's own tracking menu.

## Quality of Life (new in v0.7.0)
These Leatrix-style toggles are all off by default, except mail contacts and zone levels.
- **Zone levels on the world map (new in v0.17.1, on by default):** hover a zone on a continent map, or open a zone's map, and its level range shows at the top, under the map's own zone name, like "Levels 10-20". The range is coloured against your level the way quests are: red or orange too high, yellow about right, green easy, grey far below. It uses the game's own zone levels when it has them, otherwise the standard Classic ranges, which Forever may have changed in places. Find them under Options > Quality of Life.
- **Mail contacts (new in v0.16.7, on by default):** a list beside the Send Mail tab with the people you've mailed recently, everyone on your friends list (offline friends too, greyed; the game's own name suggestions only offer online ones), and your other characters on this realm. Click a name to fill in "To:". Right-click a recent name to forget it. Recent names are saved per realm, the last 15.
  - Full names (from v0.16.8): mail needs Forever's first and last name. Your current character's is read at login from your player frame. Any mail that goes through teaches the full name of that alt or friend. A name whose surname isn't known yet has a "…" after it; clicking fills in "First " so you can type the surname, and it's remembered from then on.
- **Sell grey items at vendors:** sells your junk when you open a merchant and tells you what it earned. It stops if you close the merchant or move your bags while it sells.
- **Repair gear at vendors:** repairs everything with your own gold whenever the merchant can repair.
- **Faster auto loot:** grabs all the loot at once. It follows your Auto Loot game setting and the key that flips it.
- **Decline duel requests:** automatically declines duels, using the game's own decline (from v0.17.22 it no longer closes Blizzard's popup itself; the game does).

## AP to stat tooltips (new in v0.6.0, formerly APtoStat)
Item tooltips with Attack Power get an extra blue line showing what that AP is worth in Strength or Agility for your class, like "40 AP = 20 Strength". Items with Strength or Agility also get a "Total melee AP from item" line, which makes comparing gear easier.

- Uses base ratios, before talents and buffs. Conditional AP (vs Undead/Demons, feral forms only) is skipped so it doesn't overstate an item.
- Hunters also see ranged AP converted to Agility.
- `/fm ap` turns it on or off, and `/fm ap total` toggles the total line. The old `/ap2s` command still works. Both toggles are also under Options > Tooltips.

## Gold on all characters (new in v0.17.16)
Each character's gold is saved when you log in and whenever it changes. Hover your backpack (or the gold in your bags) to see every character's gold and the total, or type `/fm gold`. Home > Details shows it per character and in the totals, and the stats page shows "gold on hand". A character appears once you've logged in on it with v0.17.16. Turn the bag tooltip off under Options > Tooltips.

## Gathering skill on tooltips (new in v0.17.9)
Hover a beast (alive or dead), a corpse marked "Skinnable", a mining node or an herb and the tooltip adds your skill against what it needs (yours/needed): **S(112/120)** for Skinning, **M(40/65)** for Mining, **H(50/70)** for Herbalism. Green means you can gather it, red means you can't yet. On a character without that skill it shows just what's needed, in gold: **S(120)**. Skinning uses Classic's rule (up to level 10 needs 1, levels 11-20 need (level - 10) x 10, above that level x 5) and nodes use Classic's skill table, which Forever is assumed to share. Turn it off under Options > Tooltips.

## Spell power on spell tooltips (new in v0.17.26)
Hover a damage spell (spellbook or action bar) and its tooltip adds:
- **Your hits:** your typical normal hit with it at your current spell power, how many hits it has seen, and your crit rate.
- **Spell power:** how much your spell power adds per hit, and what share of it the spell gets.

The share is learned from your own hits, so it follows Forever's real numbers, talents included. Forever blocks the combat log, so it uses the smaller hit event the game sends for your target: a Frost hit on your target within a few seconds of your Frostbolt is that Frostbolt's. Each hit is saved with the spell power you had for that school, per character and per spell rank. Once a spell has 4 or more hits at two spell power levels at least 10 apart, the line through them gives the measured share. Until then it shows an estimate from Classic's rule (cast time / 3.5), marked as an estimate. To get it measured sooner, cast a spell for a while with a spell power item on, then with it off.

Crits count toward the crit rate but not the typical hit. Misses, resists and partial resists are left out. Spells that only do damage over time (Corruption) aren't tracked, since their ticks can't be told apart; ones that hit and then burn (Immolate, Fireball) are tracked by their first hit. If Forever hides these numbers from addons too, `/fm spells` says so and nothing is shown. Turn either part off under Options > Tooltips.

## Settings
Every toggle lives under **Options** in the side menu, and `/fm settings` jumps straight there. Each page has a short note at the bottom. Any new settings group added in Core.lua gets its own page automatically.

## On-screen feed + Edit Mode
New activity (level-ups, quests, green+ loot, skill milestones, deaths, new zones, duo notices) appears in a small feed. From v0.14.0 it also shows the same gains as the floating text: XP, money, loot, reputation and skill-ups (turn off with "Also show gains" under Options > Interface > Feed). These lines are only shown, not saved to your history, and they follow the floating text's "Items to show" quality setting. With gains on, `/fm feed lines 8` shows more at once. The last 5 lines stay on screen together, and the feed fades out 60 seconds after the last new entry.

To place it, open **Edit Mode** (Esc > Edit Mode). The feed shows up as a blue box labeled "Forever Metrics Feed" with sample lines. Drag it where you want, then close Edit Mode. The position is saved for all your characters.

## Controller (gamepad) support
- **Bind a button to open it:** go to Options > Keybindings > AddOns > Forever Metrics and bind "Open / close Forever Metrics" to any controller button or combo. There's also a "Print session recap" binding.
- **While the window is open:**
  - D-pad up/down: move through the side menu
  - A (Cross): enter the page. On an options page, D-pad up/down then picks a toggle and A switches it. On other pages, D-pad up/down scrolls.
  - B (Circle): go back to the side menu, or close the window if you're already there
  - LB / RB (L1 / R1) or Y: switch tabs
  - D-pad left/right: switch character on pages that show one
  - Right stick: scroll
  - The hint line at the bottom always shows what each button does
- Any other buttons pass through to the game, and closing the window hands every button back. It won't block your controls in combat.
- If a client ever lacks the gamepad API, the window works normally with mouse and keyboard.

## What it tracks
- **Overview:** time tracked, XP, levels, quests, gold looted/earned/spent, time per level, favorite zones, and the current session
- **Activity:** level-ups, quests, green-or-better loot, skill milestones (every 25 points), deaths, and first-time zone visits
- **Gathering:** mining, herb, skinning, and fishing node counts, plus what came out of them; also skill levels
- **Combat:** kills, deaths, and the mobs you've defeated most

Use the `<` and `>` buttons to cycle through your characters and "All Characters."

## Known limits (v1)
- Kills are counted from "X dies, you gain Y experience" messages, so mobs that give no XP aren't counted.
- Gold-looted parsing is English-only for now.
- Skill levels appear after the first skill-up on each character.
- Forever's controller mode is labeled alpha, so button names may change. If a button stops responding, `/fm debug` will show it.
- Forever beta bug: some addons report that SavedVariables aren't reloaded on login, which would reset your data each session. That's a Blizzard bug and should be fixed by launch.

## Farming (v0.17.19, own section from v0.17.20)
The Farming section of the `/fm` window has two tabs.

**By mob** compares farming spots, one entry per mob type (all characters, or the one picked in the window):
- **Per kill:** coin looted, vendor value of the items (what a merchant pays), and cloth by type.
- **Per hour:** coin + vendor value, cloth and kills. Time is the gap between your kills, counted when it's under 5 minutes, and goes to the mob you just killed.
- **Green+:** how often the mob has dropped a green or better, over every kill on record.
- **Chests opened:** chests and other lootable objects, per zone, with coin and vendor value per chest.
- **Picked:** pickpocket value per kill (v0.17.20), added into the per-kill and per-hour totals.

**Pickpocket** (v0.17.20, rogues) lists each mob type you've picked: tries (Pick Pocket casts), picks (casts that opened a loot window), coin and vendor value per pick, and the items found. Picking a mob doesn't stop its corpse loot from counting later.

It starts counting from v0.17.19. To compare two spots, farm each for about an hour. Coin in a group counts your share. Loot goes to the last mob you killed, so a mixed camp's loot can land on the wrong one of its mobs; compare camps rather than single mob types when they're mixed.

## Error log (v0.17.21)
Errors are saved to the saved file (`ForeverMetricsDB.errors`, the last 60; a repeat adds to a count instead of a new line), so uploading `ForeverMetrics.lua` shows what failed without anyone having to catch it in chat. It saves:
- errors the addon catches itself (each feature's event handlers, tooltips, mail, threat, the window, `/fm` commands and so on);
- uncaught Lua errors from any Forever addon's files (Forever Metrics, Forever Professions, Forever Buffs);
- Blizzard's "blocked from an action only available to the Blizzard UI" popups for any Forever addon, with what was blocked.

`/fm errors` lists the last 10 in chat, `/fm errors clear` empties the log. `/fm debug` still prints errors as they happen.
