-- Forever First Aid: items
-- From Wowhead's Forever data. Bandages: skill = First Aid needed, heals =
-- total healing. Cures: cap = the highest level of poison, bleed or disease
-- they cure. Tourniquets and poultices can't be used in combat.

local ADDON, ns = ...
local FAID = {}
ns.FAID = FAID

FAID.BANDAGES = { -- weakest first
  { item = 1251,   en = "Linen Bandage",           skill = 1,   heals = 84 },
  { item = 2581,   en = "Heavy Linen Bandage",     skill = 20,  heals = 144 },
  { item = 3530,   en = "Wool Bandage",            skill = 50,  heals = 203 },
  { item = 3531,   en = "Heavy Wool Bandage",      skill = 75,  heals = 378 },
  { item = 6450,   en = "Silk Bandage",            skill = 100, heals = 504 },
  { item = 6451,   en = "Heavy Silk Bandage",      skill = 125, heals = 800 },
  { item = 8544,   en = "Mageweave Bandage",       skill = 150, heals = 1000 },
  { item = 8545,   en = "Heavy Mageweave Bandage", skill = 175, heals = 1384 },
  { item = 14529,  en = "Runecloth Bandage",       skill = 200, heals = 1704 },
  { item = 14530,  en = "Heavy Runecloth Bandage", skill = 225, heals = 2504 },
  { item = 232433, en = "Dense Runecloth Bandage", skill = 300, heals = 3400 },
}

FAID.CURES = {
  poison = {
    { item = 6452,   en = "Anti-Venom",          cap = 25 },
    { item = 6453,   en = "Strong Anti-Venom",   cap = 35 },
    { item = 255715, en = "Potent Anti-Venom",   cap = 45 },
    { item = 19440,  en = "Powerful Anti-Venom", cap = 65 },
  },
  bleed = {
    { item = 255720, en = "Woolen Tourniquet",   cap = 30, noCombat = true },
    { item = 255721, en = "Leather Tourniquet",  cap = 45, noCombat = true },
    { item = 255722, en = "Surgical Tourniquet", cap = 65, noCombat = true },
  },
  disease = {
    { item = 255716, en = "Simple Poultice",     cap = 25, noCombat = true },
    { item = 255717, en = "Clever Poultice",     cap = 35, noCombat = true },
    { item = 255718, en = "Superior Poultice",   cap = 45, noCombat = true },
    { item = 255719, en = "Powerful Poultice",   cap = 65, noCombat = true },
  },
}
FAID.KINDS = { "poison", "bleed", "disease" } -- checked in this order
FAID.KIND_NAME = { poison = "Poison", bleed = "Bleed", disease = "Disease" }
FAID.KIND_COLOR = { poison = { 0.5, 0.83, 0.42 }, bleed = { 1, 0.42, 0.36 }, disease = { 0.85, 0.71, 0.29 } }

FAID.RECENTLY_BANDAGED = 11196

-- Classic doesn't mark bleeds as a debuff type, so they're spotted by name.
-- Each matches the start of a word in the debuff's name (lowercase).
FAID.BLEED_WORDS = { "rend", "bleed", "wound", "lacerat", "garrote", "rupture", "rake", "rip",
  "gash", "gore", "hemorrhage", "serrated", "puncture", "pierce" }
