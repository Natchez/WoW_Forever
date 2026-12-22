-- Forever Poisons: poison facts.
--
-- Every poison a rogue can make, the materials each recipe takes, and the
-- poison materials vendors sell. Names, IDs, levels and materials were checked
-- against Wowhead's Forever data (nether.wowhead.com, dataEnv=16) and match
-- ForeverProfessions' recipe table. English names are fallbacks only: the
-- addon asks the game for each item's name in your language.
--
-- Fields of a poison:
--   item     item ID of the poison
--   en       English name (fallback; the game's name is used when it has it)
--   family   poisons of one family replace each other (Instant I..VI)
--   level    level needed to use it (and learn the recipe)
--   spell    recipe spell ID in the Poisons skill (also the modern recipe ID)
--   enchant  the weapon enchant ID it puts on the weapon (Classic values, from
--            memory: unverified on Forever. The weapon tooltip is read too,
--            so a wrong ID here only costs a fallback.)
--   mats     { itemID, count, itemID, count, ... } for one craft
--   makes    poisons made per craft (1 on Classic)

local ADDON, ns = ...
local FPO = {}
ns.FPO = FPO

-- Materials
FPO.DUST_DECAY   = 2928
FPO.ESSENCE_PAIN = 2930
FPO.DEATHWEED    = 5173
FPO.ESSENCE_AGONY = 8923
FPO.DUST_DETERIORATION = 8924
FPO.EMPTY_VIAL   = 3371
FPO.LEADED_VIAL  = 3372
FPO.CRYSTAL_VIAL = 8925

-- Shown in this order in the Materials row
FPO.MATERIALS = {
  { id = 2928, en = "Dust of Decay" },
  { id = 2930, en = "Essence of Pain" },
  { id = 5173, en = "Deathweed" },
  { id = 8924, en = "Dust of Deterioration" },
  { id = 8923, en = "Essence of Agony" },
  { id = 3371, en = "Empty Vial" },
  { id = 3372, en = "Leaded Vial" },
  { id = 8925, en = "Crystal Vial" },
}

FPO.POISONS = {
  -- Instant: main hand by default
  { item = 6947, en = "Instant Poison",      family = "instant", level = 20, spell = 8681,  enchant = 323, mats = { 2928, 1, 3371, 1 } },
  { item = 6949, en = "Instant Poison II",   family = "instant", level = 28, spell = 8687,  enchant = 324, mats = { 2928, 3, 3372, 1 } },
  { item = 6950, en = "Instant Poison III",  family = "instant", level = 36, spell = 8691,  enchant = 325, mats = { 8924, 1, 3372, 1 } },
  { item = 8926, en = "Instant Poison IV",   family = "instant", level = 44, spell = 11341, enchant = 623, mats = { 8924, 2, 8925, 1 } },
  { item = 8927, en = "Instant Poison V",    family = "instant", level = 52, spell = 11342, enchant = 624, mats = { 8924, 3, 8925, 1 } },
  { item = 8928, en = "Instant Poison VI",   family = "instant", level = 60, spell = 11343, enchant = 625, mats = { 8924, 4, 8925, 1 } },
  -- Deadly: off hand by default
  { item = 2892, en = "Deadly Poison",       family = "deadly",  level = 30, spell = 2835,  enchant = 7,    mats = { 5173, 1, 3372, 1 } },
  { item = 2893, en = "Deadly Poison II",    family = "deadly",  level = 38, spell = 2837,  enchant = 8,    mats = { 5173, 2, 3372, 1 } },
  { item = 8984, en = "Deadly Poison III",   family = "deadly",  level = 46, spell = 11357, enchant = 626,  mats = { 5173, 3, 8925, 1 } },
  { item = 8985, en = "Deadly Poison IV",    family = "deadly",  level = 54, spell = 11358, enchant = 627,  mats = { 5173, 5, 8925, 1 } },
  { item = 20844, en = "Deadly Poison V",    family = "deadly",  level = 60, spell = 25347, enchant = 2630, mats = { 5173, 7, 8925, 1 } },
  -- Crippling
  { item = 3775, en = "Crippling Poison",    family = "crippling", level = 20, spell = 3420, enchant = 22,  mats = { 2930, 1, 3371, 1 } },
  { item = 3776, en = "Crippling Poison II", family = "crippling", level = 50, spell = 3421, enchant = 603, mats = { 8923, 3, 8925, 1 } },
  -- Mind-numbing
  { item = 5237, en = "Mind-numbing Poison",     family = "mind", level = 24, spell = 5763,  enchant = 35,  mats = { 2928, 1, 2930, 1, 3371, 1 } },
  { item = 6951, en = "Mind-numbing Poison II",  family = "mind", level = 38, spell = 8694,  enchant = 23,  mats = { 2928, 4, 2930, 4, 3372, 1 } },
  { item = 9186, en = "Mind-numbing Poison III", family = "mind", level = 52, spell = 11400, enchant = 643, mats = { 8924, 2, 8923, 2, 8925, 1 } },
  -- Wound
  { item = 10918, en = "Wound Poison",       family = "wound", level = 32, spell = 13220, enchant = 703, mats = { 2930, 1, 5173, 1, 3372, 1 } },
  { item = 10920, en = "Wound Poison II",    family = "wound", level = 40, spell = 13228, enchant = 704, mats = { 2930, 1, 5173, 2, 3372, 1 } },
  { item = 10921, en = "Wound Poison III",   family = "wound", level = 48, spell = 13229, enchant = 705, mats = { 8923, 1, 5173, 2, 8925, 1 } },
  { item = 10922, en = "Wound Poison IV",    family = "wound", level = 56, spell = 13230, enchant = 706, mats = { 8923, 2, 5173, 2, 8925, 1 } },
}

-- Which family a hand gets when you haven't picked one yet
FPO.DEFAULT_FAMILY = { [16] = { "instant", "deadly", "crippling" }, [17] = { "deadly", "instant", "crippling" } }

-- The Poisons skill: spell 2842 opens its window; skill line 40 is its ID
-- in the modern profession API.
FPO.POISONS_SPELL = 2842
FPO.POISONS_SKILLLINE = 40
FPO.POISONS_EN = "Poisons"

-- Lookups
FPO.byItem, FPO.bySpell, FPO.byEnchant, FPO.isMaterial = {}, {}, {}, {}
local seenFamily = {}
for i, p in ipairs(FPO.POISONS) do
  p.order = i
  p.base = not seenFamily[p.family] -- rank 1 of its family (no roman numeral)
  seenFamily[p.family] = true
  p.makes = p.makes or 1
  FPO.byItem[p.item] = p
  FPO.bySpell[p.spell] = p
  if p.enchant then FPO.byEnchant[p.enchant] = p end
end
for i, m in ipairs(FPO.MATERIALS) do
  m.order = i
  FPO.isMaterial[m.id] = m
end

---------------------------------------------------------------------------
-- Lockpicking
--
-- Boxes a rogue can pick, with the Lockpicking skill each needs. Names and
-- skills checked against Wowhead's Forever data (nether.wowhead.com,
-- dataEnv=16). The bag tooltip is the source of truth ("Locked",
-- "Requires Lockpicking (N)"); this table is a fallback and lets a box you
-- already picked count as one to open. Boxes you see locked in game that
-- aren't listed here are learned into ForeverPoisonsDB.boxes.
---------------------------------------------------------------------------

FPO.PICK_LOCK = 1804          -- Pick Lock (spell)
FPO.PICK_LOCK_EN = "Pick Lock"
FPO.LOCKPICKING_EN = "Lockpicking"
FPO.THIEVES_TOOLS = 5060      -- Pick Lock needs these in your bags

FPO.LOCKBOXES = {
  { item = 4632,  en = "Ornate Bronze Lockbox",    skill = 1 },
  { item = 4633,  en = "Heavy Bronze Lockbox",     skill = 25 },
  { item = 4634,  en = "Iron Lockbox",             skill = 70 },
  { item = 4636,  en = "Strong Iron Lockbox",      skill = 125 },
  { item = 4637,  en = "Steel Lockbox",            skill = 175 },
  { item = 4638,  en = "Reinforced Steel Lockbox", skill = 225 },
  { item = 5758,  en = "Mithril Lockbox",          skill = 225 },
  { item = 5759,  en = "Thorium Lockbox",          skill = 225 },
  { item = 5760,  en = "Eternium Lockbox",         skill = 225 },
  { item = 16882, en = "Battered Junkbox",         skill = 1 },
  { item = 16883, en = "Worn Junkbox",             skill = 70 },
  { item = 16884, en = "Sturdy Junkbox",           skill = 175 },
  { item = 16885, en = "Heavy Junkbox",            skill = 250 },
  { item = 6354,  en = "Small Locked Chest",       skill = 1 },
  { item = 6355,  en = "Sturdy Locked Chest",      skill = 70 },
  { item = 13875, en = "Ironbound Locked Chest",   skill = 175 },
  { item = 13918, en = "Reinforced Locked Chest",  skill = 250 },
  { item = 7209,  en = "Tazan's Satchel",          skill = 1 },
  { item = 7869,  en = "Lucius's Lockbox",         skill = 70 },
  { item = 12033, en = "Thaurissan Family Jewels", skill = 275 },
  { item = 6712,  en = "Practice Lock",            skill = 1 },
}
FPO.byBox = {}
for i, b in ipairs(FPO.LOCKBOXES) do
  b.order = i
  FPO.byBox[b.item] = b
end
