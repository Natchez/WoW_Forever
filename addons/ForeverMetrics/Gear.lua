-- Forever Metrics: gear and talents snapshot (for the download page's armory)
-- Saves what each character has equipped, and the talents they've spent,
-- so the stats page can show a character sheet for every character.
-- Read-only: only GetInventoryItemLink / GetItemInfo / GetTalentInfo and
-- friends. Blizzard's character frame is never touched (that caused taint
-- popups in earlier versions).
--
-- Saved per character (ForeverMetricsDB.chars[key]):
--   gear = { seen = time of the last scan,
--            slots = { [slot] = { id, name, q, ilvl, icon, ench, suffix, link, t } } }
--     slot 1-19 (inventory slot IDs); t = when that item was first seen there
--   talentBuild = { seen, level, trees = { { name, spent, talents = {
--                   { name, rank, max, tier, column, icon } } } } }  (spent talents only)

local ADDON, ns = ...
local FM = ns.FM

local FIRST_SLOT, LAST_SLOT = 1, 19
local DEBOUNCE, RETRY = 1, 5

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local function itemInfo(link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if type(f) ~= "function" then return end
  local ok, name, _, q, ilvl, _, _, _, _, _, icon = pcall(f, link)
  if ok then return safe(name), tonumber(safe(q)), tonumber(safe(ilvl)), safe(icon) end
end

local function effectiveLevel(link)
  local f = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
  if type(f) ~= "function" then return end
  local ok, lvl = pcall(f, link)
  if ok then return tonumber(safe(lvl)) end
end

local function iconFor(id, slot)
  local f = C_Item and C_Item.GetItemInfoInstant or GetItemInfoInstant
  if type(f) == "function" then
    local ok, _, _, _, _, icon = pcall(f, id)
    icon = ok and safe(icon) or nil
    if icon then return icon end
  end
  if GetInventoryItemTexture then
    local ok, tex = pcall(GetInventoryItemTexture, "player", slot)
    if ok then return safe(tex) end
  end
end

-- Quality from the link's colour: Forever writes |cnIQ3: ; older clients |cff0070dd
local HEX_Q = { ["9d9d9d"] = 0, ["ffffff"] = 1, ["1eff00"] = 2, ["0070dd"] = 3, ["a335ee"] = 4, ["ff8000"] = 5, ["e6cc80"] = 6 }
local function linkQuality(link)
  local q = link:match("|cnIQ(%d+):")
  if q then return tonumber(q) end
  local hex = link:match("|c%x%x(%x%x%x%x%x%x)")
  return hex and HEX_Q[hex:lower()] or nil
end

-- item:id:enchant:gem1:gem2:gem3:gem4:suffix:unique:linkLevel:...
local function parseLink(link)
  local body = link:match("|Hitem:([%-%d:]*)")
  if not body then return end
  local f = {}
  for part in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = part end
  local id = tonumber(f[1])
  if not id then return end
  local ench, suffix = tonumber(f[2]), tonumber(f[7])
  return {
    id = id,
    ench = ench and ench ~= 0 and ench or nil,
    suffix = suffix and suffix ~= 0 and suffix or nil,
    name = link:match("|h%[(.-)%]|h"),
    q = linkQuality(link),
  }
end

-- One slot's record; incomplete = name or item level not known yet
local function readSlot(slot, old)
  local link = safe(GetInventoryItemLink("player", slot)) -- an error here is logged by scanGear
  if type(link) ~= "string" then return nil end
  local e = parseLink(link)
  if not e then return nil end
  local name, q, ilvl, icon = itemInfo(link)
  e.name = name or e.name
  e.q = q or e.q
  e.ilvl = effectiveLevel(link) or ilvl
  e.icon = icon or iconFor(e.id, slot)
  e.link = link:match("|H(item:[^|]*)|h") or nil -- the part that names the item, without colour codes
  -- keep when it was first seen in this slot while it's the same item
  e.t = (old and old.link == e.link and old.t) or time()
  return e, not (e.name and e.ilvl)
end

local pending, retried = false, false

local function scanGear(fromChange)
  local c = FM:Char()
  if not c or type(GetInventoryItemLink) ~= "function" then return end
  local old = c.gear and c.gear.slots or {}
  local slots, count, incomplete, failed = {}, 0, false, false
  for slot = FIRST_SLOT, LAST_SLOT do
    local ok, e, missing = pcall(readSlot, slot, old[slot])
    if not ok then FM:Err("gear slot " .. slot, e); failed = true
    elseif e then
      slots[slot] = e
      count = count + 1
      if missing then incomplete = true end
    end
  end
  -- at login the inventory can read as empty for a moment, and a slot that
  -- failed to read isn't known to be empty: keep the saved gear for those
  if failed or (count == 0 and next(old) and not fromChange) then
    incomplete = true
  else
    c.gear = { seen = time(), slots = slots }
  end
  -- item info is often uncached at login: try once more a little later
  if incomplete and not retried then
    retried = true
    C_Timer.After(RETRY, FM:Wrap("gear retry", function() scanGear(fromChange) end))
  end
end

local function scanTalents()
  local c = FM:Char()
  if not c or type(FM.ReadTalentTrees) ~= "function" then return end
  local trees, found = FM.ReadTalentTrees()
  if not found or found == 0 then return end
  local out, total = {}, 0
  for tab, T in ipairs(trees) do
    local list, spent = {}, 0
    for _, t in pairs(T.talents or {}) do
      local r = tonumber(t.real) or 0
      if r > 0 then
        spent = spent + r
        list[#list + 1] = { name = safe(t.name), rank = r, max = t.max, tier = t.tier, column = t.column, icon = safe(t.icon) }
      end
    end
    table.sort(list, function(a, b)
      if a.tier ~= b.tier then return (a.tier or 0) < (b.tier or 0) end
      return (a.column or 0) < (b.column or 0)
    end)
    total = total + spent
    out[tab] = { name = safe(T.name) or ("Tree " .. tab), spent = spent, talents = list }
  end
  local lvl = UnitLevel and tonumber(safe(UnitLevel("player"))) or nil
  c.talentBuild = { seen = time(), level = lvl, spent = total, trees = out }
end

local function schedule(fromChange)
  if pending then return end
  pending = true
  C_Timer.After(DEBOUNCE, FM:Wrap("gear scan", function()
    pending = false
    scanGear(fromChange)
  end))
end

local talentPending = false
local function scheduleTalents()
  if talentPending then return end
  talentPending = true
  C_Timer.After(DEBOUNCE + 1, FM:Wrap("talent snapshot", function()
    talentPending = false
    scanTalents()
  end))
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", function(_, event, ...)
  local ok, err = pcall(function()
    if not FM:Char() then return end
    if event == "PLAYER_ENTERING_WORLD" then
      schedule(false); scheduleTalents()
    elseif event == "PLAYER_EQUIPMENT_CHANGED" then
      retried = false -- a new item may need its own retry
      schedule(true)
    else
      scheduleTalents()
    end
  end)
  if not ok then FM:Err("gear", event, err) end
end)
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_EQUIPMENT_CHANGED", "CHARACTER_POINTS_CHANGED", "PLAYER_LEVEL_UP" }) do
  pcall(ev.RegisterEvent, ev, e)
end

FM.ScanGear, FM.ScanTalents = scanGear, scanTalents -- for the stand-in test
