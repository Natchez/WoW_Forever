-- Forever Totems: totem data
-- Spell IDs and levels from Forever's shaman trainer (as Forever Metrics
-- saw it) and Wowhead's Forever data. Every rank is listed so the addon can
-- tell which ones you know; casting uses the totem's name, which casts your
-- highest rank.

local ADDON, ns = ...
local FTO = {}
ns.FTO = FTO

-- slot = GetTotemInfo() slot. angle = where the element sits on the ring
-- (0 = right, 90 = top).
FTO.ELEMENTS = {
  { key = "earth", name = "Earth", slot = 2, color = { 0.79, 0.58, 0.29 }, angle = -90 },
  { key = "fire",  name = "Fire",  slot = 1, color = { 0.93, 0.42, 0.20 }, angle = 0 },
  { key = "water", name = "Water", slot = 3, color = { 0.29, 0.66, 0.93 }, angle = 180 },
  { key = "air",   name = "Air",   slot = 4, color = { 0.73, 0.79, 0.86 }, angle = 90 },
}
FTO.byElement = {}
for i, e in ipairs(FTO.ELEMENTS) do e.index = i; FTO.byElement[e.key] = e end

-- The order here is also the order of the per-totem key bindings in
-- Bindings.xml: add new totems at the end of the list, never in between.
FTO.TOTEMS = {
  { el = "earth", name = "Stoneskin Totem",         lv = 4,  ranks = { 8071, 8154, 8155, 10406, 10407, 10408 } },
  { el = "earth", name = "Earthbind Totem",         lv = 6,  ranks = { 2484 } },
  { el = "earth", name = "Stoneclaw Totem",         lv = 8,  ranks = { 5730, 6390, 6391, 6392, 10427, 10428 } },
  { el = "earth", name = "Strength of Earth Totem", lv = 10, ranks = { 8075, 8160, 8161, 10442, 25361 } },
  { el = "earth", name = "Tremor Totem",            lv = 18, ranks = { 8143 } },
  { el = "fire",  name = "Searing Totem",           lv = 10, ranks = { 3599, 6363, 6364, 6365, 10437, 10438 } },
  { el = "fire",  name = "Frost Resistance Totem",  lv = 24, ranks = { 8181, 10478, 10479 } },
  { el = "fire",  name = "Magma Totem",             lv = 26, ranks = { 8190, 10585, 10586, 10587 } },
  { el = "fire",  name = "Flametongue Totem",       lv = 28, ranks = { 8227, 8249, 10526, 16387 } },
  { el = "water", name = "Healing Stream Totem",    lv = 20, ranks = { 5394, 6375, 6377, 10462, 10463 } },
  { el = "water", name = "Poison Cleansing Totem",  lv = 22, ranks = { 8166 } },
  { el = "water", name = "Mana Spring Totem",       lv = 26, ranks = { 5675, 10495, 10496, 10497 } },
  { el = "water", name = "Fire Resistance Totem",   lv = 28, ranks = { 8184, 10537, 10538 } },
  { el = "water", name = "Disease Cleansing Totem", lv = 38, ranks = { 8170 } },
  { el = "water", name = "Mana Tide Totem",         lv = 40, talent = true, ranks = { 16190, 17354, 17359, 1325256 } },
  { el = "air",   name = "Grounding Totem",         lv = 30, ranks = { 8177 } },
  { el = "air",   name = "Nature Resistance Totem", lv = 30, ranks = { 10595, 10600, 10601 } },
  { el = "air",   name = "Windfury Totem",          lv = 32, ranks = { 8512, 10613, 10614 } },
  { el = "air",   name = "Sentry Totem",            lv = 34, ranks = { 6495 } },
  { el = "air",   name = "Windwall Totem",          lv = 36, ranks = { 15107, 15111, 15112 } },
  { el = "air",   name = "Grace of Air Totem",      lv = 42, ranks = { 8835, 10627, 25359 } },
}
FTO.byName = {}
for i, t in ipairs(FTO.TOTEMS) do
  t.index = i
  t.short = t.name:gsub(" Totem$", "")
  FTO.byName[t.name] = t
end

-- Totem tools that aren't totems (own buttons and key bindings)
FTO.RECALL = { name = "Totemic Recall", lv = 20, ranks = { 36936 } }     -- destroy your totems, 25% mana back
FTO.CALL   = { name = "Totemic Call",   lv = 22, ranks = { 437009 } }    -- move your totems to you

-- What a new set starts with: the first of these you know, per element
FTO.DEFAULT_SET = {
  earth = { "Strength of Earth Totem", "Stoneskin Totem" },
  fire  = { "Searing Totem", "Flametongue Totem", "Magma Totem" },
  water = { "Mana Spring Totem", "Healing Stream Totem" },
  air   = { "Windfury Totem", "Grace of Air Totem", "Grounding Totem" },
}
FTO.SET_NAMES = { "Solo", "Duo", "Dungeon" }
