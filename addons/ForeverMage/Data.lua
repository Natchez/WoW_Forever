-- Forever Mage: mage facts.
--
-- Conjure Water and Conjure Food ranks with the item each one makes, the
-- reagents a mage carries, and the teleport and portal spells. Every spell ID,
-- item ID and level was checked against Wowhead's Forever data
-- (nether.wowhead.com/tooltip/spell|item/<id>?dataEnv=16). English names are
-- fallbacks only: the addon asks the game for names in your language.
--
-- Fields of a conjure rank:
--   spell   spell ID of that rank      item   item ID it conjures
--   level   level the rank is learned  rank   rank number
--   en      English name of the item (fallback)
--
-- Fields of a reagent:
--   id      item ID                     en     English name (fallback)
--   use     what it's for (shown under the name)
--   level   level you first need it (below it the reagent is "locked")
--   keep    keep amount when Restock is turned on and you never set one
--
-- Fields of a teleport or portal:
--   spell   spell ID   city  English city name (fallback)   level  level learned
--   faction "Horde" or "Alliance"

local ADDON, ns = ...
local FMG = {}
ns.FMG = FMG

FMG.WATER = {
  { rank = 1, spell = 5504,  item = 5350, level = 4,  en = "Conjured Water" },
  { rank = 2, spell = 5505,  item = 2288, level = 10, en = "Conjured Fresh Water" },
  { rank = 3, spell = 5506,  item = 2136, level = 20, en = "Conjured Purified Water" },
  { rank = 4, spell = 6127,  item = 3772, level = 30, en = "Conjured Spring Water" },
  { rank = 5, spell = 10138, item = 8077, level = 40, en = "Conjured Mineral Water" },
  { rank = 6, spell = 10139, item = 8078, level = 50, en = "Conjured Sparkling Water" },
  { rank = 7, spell = 10140, item = 8079, level = 60, en = "Conjured Crystal Water" },
}

FMG.FOOD = {
  { rank = 1, spell = 587,   item = 5349,  level = 6,  en = "Conjured Muffin" },
  { rank = 2, spell = 597,   item = 1113,  level = 12, en = "Conjured Bread" },
  { rank = 3, spell = 990,   item = 1114,  level = 22, en = "Conjured Rye" },
  { rank = 4, spell = 6129,  item = 1487,  level = 32, en = "Conjured Pumpernickel" },
  { rank = 5, spell = 10144, item = 8075,  level = 42, en = "Conjured Sourdough" },
  { rank = 6, spell = 10145, item = 8076,  level = 52, en = "Conjured Sweet Roll" },
  { rank = 7, spell = 28612, item = 22895, level = 60, en = "Conjured Cinnamon Roll" },
}

-- Mana gems: unique (one of each kind), single use, 2 min shared cooldown
FMG.GEMS = {
  { rank = 1, spell = 759,   item = 5514, level = 28, en = "Mana Agate" },
  { rank = 2, spell = 3552,  item = 5513, level = 38, en = "Mana Jade" },
  { rank = 3, spell = 10053, item = 8007, level = 48, en = "Mana Citrine" },
  { rank = 4, spell = 10054, item = 8008, level = 58, en = "Mana Ruby" },
}

FMG.CONJURE_EN = { water = "Conjure Water", food = "Conjure Food" }

FMG.RUNE_TELEPORT = 17031
FMG.RUNE_PORTALS  = 17032

-- Shown in this order in the window and in Options
FMG.REAGENTS = {
  { id = 17031, en = "Rune of Teleportation", use = "Teleports",                 level = 20, keep = 10 },
  { id = 17056, en = "Light Feather",         use = "Slow Fall",                 level = 12, keep = 20 },
  { id = 17032, en = "Rune of Portals",       use = "Portals, level 40",         level = 40, keep = 10 },
  { id = 17020, en = "Arcane Powder",         use = "Arcane Brilliance, level 56", level = 56, keep = 20 },
}

FMG.TELEPORTS = {
  { spell = 3567, city = "Orgrimmar",     level = 20, faction = "Horde" },
  { spell = 3563, city = "Undercity",     level = 20, faction = "Horde" },
  { spell = 3566, city = "Thunder Bluff", level = 30, faction = "Horde" },
  { spell = 3561, city = "Stormwind",     level = 20, faction = "Alliance" },
  { spell = 3562, city = "Ironforge",     level = 20, faction = "Alliance" },
  { spell = 3565, city = "Darnassus",     level = 30, faction = "Alliance" },
}

FMG.PORTALS = {
  { spell = 11417, city = "Orgrimmar",     level = 40, faction = "Horde" },
  { spell = 11418, city = "Undercity",     level = 40, faction = "Horde" },
  { spell = 11420, city = "Thunder Bluff", level = 50, faction = "Horde" },
  { spell = 10059, city = "Stormwind",     level = 40, faction = "Alliance" },
  { spell = 11416, city = "Ironforge",     level = 40, faction = "Alliance" },
  { spell = 11419, city = "Darnassus",     level = 50, faction = "Alliance" },
}

FMG.PORTAL_LEVEL = 40

-- Lookups
FMG.byReagent = {}
for _, r in ipairs(FMG.REAGENTS) do FMG.byReagent[r.id] = r end
FMG.byConjured = {}
for _, r in ipairs(FMG.WATER) do FMG.byConjured[r.item] = r; r.kind = "water" end
for _, r in ipairs(FMG.FOOD) do FMG.byConjured[r.item] = r; r.kind = "food" end
for _, r in ipairs(FMG.GEMS) do FMG.byConjured[r.item] = r; r.kind = "gem" end
