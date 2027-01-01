-- Forever Professions: what an item disenchants into
-- The game doesn't tell addons disenchant results, so this is the standard
-- Classic table, worked out from the item's quality, item level and type
-- (weapons lean to essences, armor to dust). Rates are the usual Classic
-- odds; Forever may differ a little.

local ADDON, ns = ...
local FP = _G.ForeverProfessions
local safe = FP.safe

local DUST = { [10940] = "Strange Dust", [11083] = "Soul Dust", [11137] = "Vision Dust", [11176] = "Dream Dust", [16204] = "Illusion Dust" }

-- uncommon (green): { top item level, dust, dust min-max, essence, essence min-max, shard, shard % }
local GREEN = {
  { 15, 10940, 1, 2, 10938, 1, 2, nil, 0 },
  { 20, 10940, 2, 3, 10939, 1, 2, 10978, 5 },
  { 25, 10940, 4, 6, 10998, 1, 2, 10978, 10 },
  { 30, 11083, 1, 2, 11082, 1, 2, 11084, 5 },
  { 35, 11083, 2, 5, 11134, 1, 2, 11138, 5 },
  { 40, 11137, 1, 2, 11135, 1, 2, 11139, 5 },
  { 45, 11137, 2, 5, 11174, 1, 2, 11177, 5 },
  { 50, 11176, 1, 2, 11175, 1, 2, 11178, 5 },
  { 55, 11176, 2, 5, 16202, 1, 2, 14343, 5 },
  { 60, 16204, 1, 2, 16203, 1, 2, 14344, 5 },
  { 999, 16204, 2, 5, 16203, 2, 3, 14344, 5 },
}
-- rare (blue): { top item level, shard }
local BLUE = {
  { 25, 10978 }, { 30, 11084 }, { 35, 11138 }, { 40, 11139 },
  { 45, 11177 }, { 50, 11178 }, { 55, 14343 }, { 999, 14344 },
}
-- epic (purple): { top item level, item, min, max }
local PURPLE = {
  { 45, 11177, 2, 4 }, { 50, 11178, 2, 4 }, { 55, 14343, 2, 4 }, { 60, 20725, 1, 1 }, { 999, 20725, 1, 2 },
}
local NO_DE = { INVTYPE_BODY = true, INVTYPE_TABARD = true, INVTYPE_BAG = true, INVTYPE_QUIVER = true, INVTYPE_AMMO = true }

FP.DE_MATS = {}
for _, r in ipairs(GREEN) do FP.DE_MATS[r[2]] = true; FP.DE_MATS[r[5]] = true; if r[8] then FP.DE_MATS[r[8]] = true end end
FP.DE_MATS[20725] = true

local function skillFor(ilvl)
  if ilvl <= 20 then return 1 end
  return math.min(225, (math.floor((ilvl - 21) / 5) + 1) * 25)
end
FP.DisenchantSkill = skillFor

local function pick(t, ilvl) for _, r in ipairs(t) do if ilvl <= r[1] then return r end end end

-- Pure part, for the stand-in test: { {id, pct, min, max}, ... } and the skill
function FP.DisenchantTable(quality, ilvl, isWeapon)
  if not quality or not ilvl or ilvl < 5 then return nil end
  local list = {}
  if quality == 2 then
    local r = pick(GREEN, ilvl)
    local shard = r[8] and r[9] or 0
    local dust, ess
    if isWeapon then ess = ilvl <= 15 and 80 or (75 - (shard - 5)); dust = 100 - ess - shard
    else dust = ilvl <= 15 and 80 or 75; ess = 100 - dust - shard end
    list[#list + 1] = { r[2], dust, r[3], r[4] }
    list[#list + 1] = { r[5], ess, r[6], r[7] }
    if shard > 0 then list[#list + 1] = { r[8], shard, 1, 1 } end
    table.sort(list, function(a, b) return a[2] > b[2] end)
  elseif quality == 3 then
    if ilvl < 11 then return nil end
    local r = pick(BLUE, ilvl)
    if r[2] == 14344 then
      list[1] = { 14344, 99.5, 1, 1 }; list[2] = { 20725, 0.5, 1, 1 }
    else list[1] = { r[2], 100, 1, 1 } end
  elseif quality == 4 then
    if ilvl < 40 then return nil end
    local r = pick(PURPLE, ilvl)
    list[1] = { r[2], 100, r[3], r[4] }
  else
    return nil
  end
  return list, skillFor(ilvl)
end

-- { list, skill, ilvl, quality, value (copper, or nil), unpriced }
function FP:Disenchant(item)
  if not item then return nil end
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  local ok, _, _, quality, ilvl, _, _, _, _, equip, _, _, classID = pcall(f, item)
  if not ok then return nil end
  quality, ilvl, classID, equip = tonumber(safe(quality)), tonumber(safe(ilvl)), tonumber(safe(classID)), safe(equip)
  if classID ~= 2 and classID ~= 4 then return nil end
  if type(equip) ~= "string" or equip == "" or NO_DE[equip] then return nil end
  local list, skill = FP.DisenchantTable(quality, ilvl, classID == 2)
  if not list then return nil end
  local value, unpriced = 0, 0
  for _, g in ipairs(list) do
    local p = FP:Price(g[1])
    if p then value = value + p * (g[2] / 100) * ((g[3] + g[4]) / 2) else unpriced = unpriced + 1 end
  end
  return { list = list, skill = skill, ilvl = ilvl, quality = quality,
           value = unpriced < #list and math.floor(value + 0.5) or nil, unpriced = unpriced }
end

local function short(id)
  local n = FP:ItemName(id) or ("item " .. id)
  return (n:gsub(" Essence$", ""):gsub(" Shard$", ""))
end

local function range(g) return g[3] == g[4] and tostring(g[3]) or (g[3] .. "-" .. g[4]) end
local function pct(g) return g[2] .. "%" end

-- one line: "75% Soul Dust · 20% Greater Astral · 5% Large Glimmering"
function FP:DisenchantLine(de)
  local parts = {}
  for _, g in ipairs(de.list) do parts[#parts + 1] = pct(g) .. " " .. short(g[1]) end
  return table.concat(parts, "  ·  ")
end

-- full lines: { left, right } per material, with counts and prices
function FP:DisenchantRows(de)
  local rows = {}
  for _, g in ipairs(de.list) do
    local p = FP:Price(g[1])
    rows[#rows + 1] = { pct(g) .. "  " .. (FP:ItemName(g[1]) or "?") .. "  ×" .. range(g), p and FP:Money(p) .. " each" or "" }
  end
  return rows
end

-- Who of yours could disenchant it: best Enchanting skill across characters
function FP:BestEnchanter()
  local best, who = 0, nil
  for key, c in pairs(FP:DB().chars or {}) do
    local P = c.prof and c.prof.Enchanting
    local r = P and tonumber(P.rank) or 0
    if r > best then best, who = r, key end
  end
  return best, who
end
