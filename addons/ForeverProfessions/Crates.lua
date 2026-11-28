-- Forever Professions: who has the materials for a Waylaid Crate
-- A crate's tooltip lists the bundles that fill it ("- 20 Copper Ore").
-- This adds, under the list, which of your characters hold each material:
--   Who has it:
--     Copper Ore (20): Gene 41 · Ollie 12
--     Tin Ore (20): nobody
-- Green when one character has enough for a bundle on their own.

local ADDON, ns = ...
local FP = ns.FP
local safe = FP.safe

local GOLD, GREEN, MUTED, WHITE = "|cffe8c27a", "|cff7fd36b", "|cffa8977a", "|cffffffff"

-- item name -> ID, from everything your characters carry and the recipe data
local function findID(name)
  local lower = name:lower()
  local seen = {}
  local function check(id)
    if seen[id] then return false end
    seen[id] = true
    return FP:ItemName(id):lower() == lower
  end
  for _, c in pairs(FP:DB().chars) do
    for _, where in ipairs({ c.bags, c.bank }) do
      for id in pairs(where and where.items or {}) do
        if check(id) then return id end
      end
    end
  end
  for id, n in pairs(ForeverProfessions_Items or {}) do
    if type(n) == "string" and n:lower() == lower then return id end
  end
end

local function bundles(tip)
  local tname = tip:GetName()
  local out = {}
  for i = 2, tip:NumLines() do
    local fs = _G[tname .. "TextLeft" .. i]
    local t = fs and safe(fs:GetText())
    if type(t) == "string" then
      t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
      local n, item = t:match("^%s*%-%s*(%d+)%s+(.-)%s*$")
      if n then out[#out + 1] = { need = tonumber(n), name = item } end
    end
  end
  return out
end

local function line(b)
  local id = findID(b.name)
  local holders = id and FP:Holders(id) or {}
  local label = ("%s (%d)"):format(b.name, b.need)
  if #holders == 0 then return "  " .. MUTED .. label .. ": nobody|r" end
  local parts, enough = {}, false
  for i, h in ipairs(holders) do
    if h.total >= b.need then enough = true end
    if i <= 4 then parts[#parts + 1] = FP:CharName(h.key, true) .. " " .. h.total end
  end
  if #holders > 4 then parts[#parts + 1] = MUTED .. "+" .. (#holders - 4) .. "|r" end
  return "  " .. (enough and GREEN or WHITE) .. label .. ":|r " .. table.concat(parts, MUTED .. "  ·  |r")
end

local function annotate(tip)
  if tip.__fpCrate or not FP:GetSetting("crateMats") or not tip.GetItem then return end
  local name = safe((tip:GetItem()))
  if type(name) ~= "string" or not name:find("^Waylaid Crate") then return end
  local list = bundles(tip)
  if #list == 0 then return end
  tip.__fpCrate = true
  tip:AddLine(GOLD .. "Who has it:|r")
  for _, b in ipairs(list) do tip:AddLine(line(b)) end
  tip:Show()
end

local function onItem(tip)
  if tip and tip.AddLine then FP:Try("crate tooltip", annotate, tip) end
end

if TooltipDataProcessor and Enum and Enum.TooltipDataType then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, onItem)
elseif GameTooltip:HasScript("OnTooltipSetItem") then
  GameTooltip:HookScript("OnTooltipSetItem", onItem)
end
for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do
  if tt and tt.HookScript then tt:HookScript("OnTooltipCleared", function(t) t.__fpCrate = nil end) end
end

FP.CrateBundles, FP.CrateLine = bundles, line -- for the stand-in test
