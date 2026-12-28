-- Forever Poisons: core
-- Settings, saved data, reading your weapons and bags, the restock plan
-- (what to make, what to buy, what it costs), buying and crafting, the boxes
-- the lockpicking button picks and opens, alerts, events and /fpo. Bar.lua draws the poison bar, Panel.lua the /fpo window.
--
-- Only runs for rogues. Other characters load the files and stop at login,
-- leaving the saved data alone.
--
-- Forever notes (see ForeverMetrics for the history):
--   * Some API returns are "secret values" that can't be compared or used.
--     Everything read from the game goes through safe() first.
--   * Never register COMBAT_LOG_EVENT_UNFILTERED (blocked-action popup).
--   * Events are registered with pcall and handlers run inside pcall; errors
--     are saved to ForeverPoisonsDB.errors and print only with /fpo debug.
--   * Nothing is ever sent anywhere: no addon messages, no chat.

local ADDON, ns = ...
local FPO = ns.FPO

FPO.PREFIX = "|cffe8c27aForever Poisons:|r"
FPO.debug = false
_G.ForeverPoisons = FPO

---------------------------------------------------------------------------
-- Settings: one row each. Panel.lua builds the Options tab from this table.
-- `choices` rows are cycled with a button; the rest are checkboxes.
---------------------------------------------------------------------------

FPO.SETTINGS = {
  { group = "Bar",    key = "showBar",    label = "Show the poison bar", default = true },
  { group = "Bar",    key = "showLock",   label = "Show the lockpicking button", default = true },
  { group = "Bar",    key = "lowMinutes", label = "Low when less time than", default = 5,
    choices = { { 2, "2 min" }, { 5, "5 min" }, { 10, "10 min" }, { 15, "15 min" } } },
  { group = "Bar",    key = "lowCharges", label = "Low when fewer charges than", default = 10,
    choices = { { 0, "Off" }, { 5, "5" }, { 10, "10" }, { 20, "20" }, { 30, "30" } } },
  { group = "Alerts", key = "alerts",     label = "Alert when a poison wears off or gets low", default = true },
  { group = "Alerts", key = "feedAlerts", label = "Send alerts to the Forever Metrics feed", default = true },
  { group = "Alerts", key = "lowSound",   label = "Play a sound when a poison gets low", default = false },
  { group = "Macro",  key = "macroHelper", label = "Show the macro helper", default = true,
    hint = "Shows which spell each macro casts right now. Pick the macros below." },
  { group = "Macro",  key = "macroTip",   label = "Show the spell's tooltip while Shift, Ctrl or Alt is held", default = true },
  { group = "Macro",  key = "macroScale", label = "Macro helper size", default = 1,
    choices = { { 0.75, "Small" }, { 1, "Normal" }, { 1.25, "Large" }, { 1.5, "Larger" } } },
  { group = "Vendor", key = "autoOpen",   label = "Open this window at a poison vendor", default = true },
}

FPO.DEFAULTS = {
  point = { "CENTER", "UIParent", "CENTER", 0, -220 },
  macroPoint = { "CENTER", "UIParent", "CENTER", 0, -290 }, -- macro helper
  scale = 1,
}

local KEEP_STEP, KEEP_MAX = 5, 200

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
FPO.safe = safe

function FPO:Print(...)
  print(FPO.PREFIX, ...)
end

function FPO:Debug(...)
  if FPO.debug then print("|cff888888Forever Poisons:|r", ...) end
end

-- Error log: saved to ForeverPoisonsDB.errors (newest last, up to 40; a
-- repeat bumps a count) so an uploaded saved file shows what failed.
local function saveError(where, ...)
  pcall(function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if issecretvalue and issecretvalue(v) then v = "<secret>" end
      parts[#parts + 1] = tostring(v)
    end
    local err = table.concat(parts, " "):sub(1, 400)
    local db = ForeverPoisonsDB
    if type(db) ~= "table" then return end
    db.errors = db.errors or {}
    local list = db.errors
    for i = #list, math.max(1, #list - 20), -1 do
      local o = list[i]
      if o.where == where and o.err == err then o.n, o.last = (o.n or 1) + 1, time(); return end
    end
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    list[#list + 1] = { t = time(), where = tostring(where), err = err, v = meta and meta("ForeverPoisons", "Version"), n = 1 }
    while #list > 40 do table.remove(list, 1) end
  end, ...)
end

function FPO:Err(where, ...)
  saveError(where, ...)
  if FPO.debug then print("|cffff5555Forever Poisons error|r", where, ...) end
end

function FPO:Try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then FPO:Err(label, err) end
  return ok
end

---------------------------------------------------------------------------
-- Saved data: ForeverPoisonsDB (account-wide)
--   settings  {key = value}     prices {itemID = copper each, last vendor seen}
--   point     bar position      panelPoint  /fpo window position
--   boxes     {itemID = Lockpicking skill} boxes seen locked that Data.lua lacks
--   chars["Name-Realm"] = { name, class, level, skill, skillMax, keep = {itemID = n},
--     slot = {[16] = itemID, [17] = itemID}, known = {spellID = true},
--     bags = {itemID = count}, seen = time(), lockSkill, lockSkillMax,
--     box = itemID (the lockpicking button's chosen box) }
---------------------------------------------------------------------------

function FPO:DB()
  ForeverPoisonsDB = ForeverPoisonsDB or {}
  local db = ForeverPoisonsDB
  for k, v in pairs(FPO.DEFAULTS) do
    if db[k] == nil then
      if type(v) == "table" then
        local copy = {}
        for i, x in ipairs(v) do copy[i] = x end
        db[k] = copy
      else
        db[k] = v
      end
    end
  end
  db.settings = db.settings or {}
  db.prices = db.prices or {}
  db.chars = db.chars or {}
  db.boxes = db.boxes or {}
  db.lockOk = db.lockOk or {}
  db.ignoreBoxes = db.ignoreBoxes or {} -- itemID -> true: the lockpicking button skips it   -- itemID -> lowest Lockpicking a pick worked at
  return db
end

function FPO:CharKey()
  local db = FPO:DB()
  local name = safe(UnitName("player")) or "?"
  -- Forever's GetRealmName() can return "": fall back to the last realm seen
  local realm = safe(GetRealmName and GetRealmName())
  if type(realm) == "string" and realm ~= "" then db.realm = realm
  else realm = db.realm or (ForeverMetricsDB and ForeverMetricsDB.realm) or "?" end
  return name .. "-" .. realm, name
end

function FPO:Char(key)
  local db = FPO:DB()
  local name
  if not key then key, name = FPO:CharKey() end
  local c = db.chars[key] or {}
  db.chars[key] = c
  c.name = c.name or name or key:match("^[^-]+")
  c.keep = c.keep or {}
  c.slot = c.slot or {}
  c.known = c.known or {}
  c.bags = c.bags or {}
  return c
end

-- Rogues saved on this account, this character first
function FPO:Rogues()
  local db, me = FPO:DB(), FPO.me
  local list = {}
  for key, c in pairs(db.chars) do
    if c.class == "ROGUE" then list[#list + 1] = key end
  end
  table.sort(list, function(a, b)
    if a == me then return true elseif b == me then return false end
    return a < b
  end)
  return list
end

function FPO:GetSetting(key)
  local s = FPO:DB().settings
  if s[key] ~= nil then return s[key] end
  for _, d in ipairs(FPO.SETTINGS) do
    if d.key == key then return d.default end
  end
end

local hooks = {}
function FPO:OnSetting(key, fn)
  hooks[key] = hooks[key] or {}
  table.insert(hooks[key], fn)
end

function FPO:SetSetting(key, value)
  FPO:DB().settings[key] = value
  for _, fn in ipairs(hooks[key] or {}) do
    local ok, err = pcall(fn, value)
    if not ok then FPO:Err("setting " .. tostring(key), err) end
  end
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

function FPO:ItemName(id, fallback)
  local ok, n = pcall(function()
    if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(id) end
    if GetItemInfo then return (GetItemInfo(id)) end
  end)
  n = ok and safe(n) or nil
  if type(n) == "string" and n ~= "" then return n end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  if fallback then return fallback end
  local p = FPO.byItem[id] or FPO.isMaterial[id] or FPO.byBox[id]
  return p and p.en or ("item " .. tostring(id))
end

function FPO:ItemIcon(id)
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if f and id then
    local ok, _, _, _, _, icon = pcall(f, id)
    icon = ok and safe(icon)
    if icon then return icon end
  end
  if C_Item and C_Item.GetItemIconByID then
    local ok, icon = pcall(C_Item.GetItemIconByID, id)
    icon = ok and safe(icon)
    if icon then return icon end
  end
  return "Interface\\Icons\\Ability_Poisons"
end

-- Count in your bags (not the bank)
function FPO:BagCount(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, id, false)
  return (ok and tonumber(safe(n))) or 0
end

-- A poison's name in your language, cached
function FPO:PoisonName(p)
  if not p then return "?" end
  if not p.name or p.name == p.en then p.name = FPO:ItemName(p.item, p.en) end
  return p.name
end

-- "Instant Poison II" -> "Instant II", for the restock line
function FPO:ShortName(p)
  local n = FPO:PoisonName(p):gsub(" Poison", "")
  return n
end

-- Gold text: "1g 64s", "35s 20c"
function FPO:Money(copper)
  copper = math.floor((copper or 0) + 0.5)
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local parts = {}
  if g > 0 then parts[#parts + 1] = g .. "g" end
  if s > 0 then parts[#parts + 1] = s .. "s" end
  if c > 0 and g == 0 then parts[#parts + 1] = c .. "c" end
  if #parts == 0 then return "0c" end
  return table.concat(parts, " ")
end

---------------------------------------------------------------------------
-- What you know: Poisons rank and recipes
---------------------------------------------------------------------------

local function poisonsSkillName()
  local id = FPO.POISONS_SPELL
  local ok, n = pcall(function()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
  end)
  n = ok and safe(n)
  if type(n) == "string" and n ~= "" then return n end
  return FPO.POISONS_EN
end
FPO.PoisonsSkillName = poisonsSkillName

-- Poisons and Lockpicking ranks from the skill list. Lockpicking's name in
-- your language is learned from a box tooltip ("Requires Lockpicking (25)").
function FPO:ScanSkill()
  local c = FPO:Char()
  local want = poisonsSkillName()
  if GetNumSkillLines and GetSkillLineInfo then
    for i = 1, (safe(GetNumSkillLines()) or 0) do
      local name, isHeader, _, rank, _, _, max = GetSkillLineInfo(i)
      name = safe(name)
      if name and not safe(isHeader) then
        if name == want or name == FPO.POISONS_EN then
          c.skill, c.skillMax = tonumber(safe(rank)), tonumber(safe(max))
        elseif name == FPO.LOCKPICKING_EN or name == FPO.lockSkillName then
          c.lockSkill, c.lockSkillMax = tonumber(safe(rank)), tonumber(safe(max))
        end
      end
    end
  end
end

local function isKnownSpell(id)
  for _, f in ipairs({ IsPlayerSpell, IsSpellKnown }) do
    if f then
      local ok, r = pcall(f, id)
      if ok and safe(r) then return true end
    end
  end
  return false
end

-- Recipes: IsPlayerSpell where it works, plus whatever the Poisons window
-- listed last time it was open (ScanTradeSkill).
function FPO:ScanRecipes()
  local c = FPO:Char()
  for _, p in ipairs(FPO.POISONS) do
    if isKnownSpell(p.spell) then c.known[p.spell] = true end
  end
end

-- Is the Poisons window open? Returns "modern" or "classic" (and the index
-- lookup for classic), or nil.
function FPO:TradeSkillOpen()
  local want = poisonsSkillName()
  local T = C_TradeSkillUI
  if T and T.GetBaseProfessionInfo then
    local ok, info = pcall(T.GetBaseProfessionInfo)
    local n = ok and type(info) == "table" and safe(info.professionName)
    if n and (n == want or n == FPO.POISONS_EN) then
      if not T.IsTradeSkillReady or safe(T.IsTradeSkillReady()) ~= false then return "modern" end
    end
  end
  if GetTradeSkillLine then
    local ok, n = pcall(GetTradeSkillLine)
    n = ok and safe(n)
    if n and (n == want or n == FPO.POISONS_EN) then return "classic" end
  end
end

function FPO:ScanTradeSkill()
  local kind = FPO:TradeSkillOpen()
  if not kind then return end
  local c = FPO:Char()
  if kind == "modern" then
    local T = C_TradeSkillUI
    local ok, info = pcall(T.GetBaseProfessionInfo)
    if ok and type(info) == "table" then
      c.skill = tonumber(safe(info.skillLevel)) or c.skill
      c.skillMax = tonumber(safe(info.maxSkillLevel)) or c.skillMax
    end
    if T.GetAllRecipeIDs and T.GetRecipeInfo then
      for _, id in ipairs(T.GetAllRecipeIDs() or {}) do
        id = safe(id)
        local ok2, r = pcall(T.GetRecipeInfo, id)
        if id and ok2 and type(r) == "table" and safe(r.learned) and FPO.bySpell[id] then c.known[id] = true end
      end
    end
  else
    local _, rank, max = GetTradeSkillLine()
    c.skill, c.skillMax = tonumber(safe(rank)) or c.skill, tonumber(safe(max)) or c.skillMax
    for i = 1, (safe(GetNumTradeSkills()) or 0) do
      local link = GetTradeSkillItemLink and safe(GetTradeSkillItemLink(i))
      local item = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
      local p = item and FPO.byItem[item]
      if p then c.known[p.spell] = true end
    end
  end
end

---------------------------------------------------------------------------
-- Weapons: which poison is on, how long, how many charges
---------------------------------------------------------------------------

FPO.SLOTS = { 16, 17 }
FPO.HAND = { [16] = "main hand", [17] = "off hand" }

-- Is there a weapon in that hand? (A shield or off-hand frill doesn't count.)
function FPO:WeaponIn(slot)
  local id = safe(GetInventoryItemID("player", slot))
  if not id then return nil end
  if slot == 16 then return id end
  local f = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if not f then return id end
  local ok, _, _, _, _, _, classID = pcall(f, id)
  local WEAPON = (Enum and Enum.ItemClass and Enum.ItemClass.Weapon) or 2
  if ok and safe(classID) == WEAPON then return id end
  return nil
end

local scanTip
local function tooltipLines(slot)
  local out = {}
  -- Modern: structured tooltip data, no frame needed
  if C_TooltipInfo and C_TooltipInfo.GetInventoryItem then
    local ok, data = pcall(C_TooltipInfo.GetInventoryItem, "player", slot)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      for _, line in ipairs(data.lines) do
        local t = safe(line.leftText)
        if type(t) == "string" then out[#out + 1] = t end
      end
      if #out > 0 then return out end
    end
  end
  -- Older: a hidden tooltip we read line by line
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "ForeverPoisonsScanTip", nil, "GameTooltipTemplate")
  end
  scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
  scanTip:ClearLines()
  pcall(scanTip.SetInventoryItem, scanTip, "player", slot)
  for i = 1, (scanTip:NumLines() or 0) do
    local fs = _G["ForeverPoisonsScanTipTextLeft" .. i]
    local t = fs and safe(fs:GetText())
    if type(t) == "string" then out[#out + 1] = t end
  end
  scanTip:Hide()
  return out
end

-- Poison names longest first, so "Instant Poison III" wins over "Instant Poison II"
local byLength
local function namesByLength()
  if byLength then return byLength end
  byLength = {}
  for _, p in ipairs(FPO.POISONS) do
    local n = FPO:PoisonName(p)
    byLength[#byLength + 1] = { n, p }
    if n ~= p.en then byLength[#byLength + 1] = { p.en, p } end
  end
  table.sort(byLength, function(a, b) return #a[1] > #b[1] end)
  return byLength
end
function FPO:ResetNames() byLength = nil end

-- text contains name, and the name isn't the start of a longer word
-- ("Instant Poison II" inside "Instant Poison III" doesn't count)
local function containsName(text, name)
  local s, e = text:find(name, 1, true)
  while s do
    local after = text:sub(e + 1, e + 1)
    if after == "" or not after:match("[%w]") then return true end
    s, e = text:find(name, e + 1, true)
  end
  return false
end
FPO.ContainsName = containsName

function FPO:MatchPoison(slot, enchantID)
  local p = enchantID and FPO.byEnchant[enchantID]
  if p then return p end
  local lines = tooltipLines(slot)
  for _, text in ipairs(lines) do
    text = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for _, pair in ipairs(namesByLength()) do
      if containsName(text, pair[1]) then
        local hit = pair[2]
        -- A tooltip that shows the family name without a rank: trust what
        -- you last put on this hand if it's the same family
        local last = FPO.byItem[FPO:Char().slot[slot] or 0]
        if last and last ~= hit and last.family == hit.family and hit.base then
          return last
        end
        return hit
      end
    end
  end
end

-- slot -> { weapon = itemID or nil, has, left (seconds), charges, poison }
function FPO:WeaponState(slot)
  local st = { slot = slot, weapon = FPO:WeaponIn(slot) }
  if not st.weapon or not GetWeaponEnchantInfo then return st end
  local ok, mh, mhExp, mhCh, mhID, oh, ohExp, ohCh, ohID = pcall(GetWeaponEnchantInfo)
  if not ok then return st end
  local has, ms, ch, id
  if slot == 16 then has, ms, ch, id = mh, mhExp, mhCh, mhID
  else has, ms, ch, id = oh, ohExp, ohCh, ohID end
  st.has = safe(has) and true or false
  if st.has then
    ms = tonumber(safe(ms))
    st.left = ms and ms / 1000 or nil
    st.charges = tonumber(safe(ch)) or 0
    st.enchant = tonumber(safe(id))
    st.poison = FPO:MatchPoison(slot, st.enchant)
  end
  return st
end

-- Low: under the time or charge threshold. Charges of 0 mean the poison has
-- no charges (Crippling), not that it's out.
function FPO:IsLow(st)
  if not st or not st.has then return false end
  local mins = FPO:GetSetting("lowMinutes") or 5
  local charges = FPO:GetSetting("lowCharges") or 10
  if st.left and st.left > 0 and st.left < mins * 60 then return true end
  if charges > 0 and st.charges and st.charges > 0 and st.charges < charges then return true end
  return false
end

---------------------------------------------------------------------------
-- Poisons in your bags, and which one a click applies
---------------------------------------------------------------------------

-- Every poison in your bags: { p, count } in table order
function FPO:BagPoisons()
  local out = {}
  for _, p in ipairs(FPO.POISONS) do
    local n = FPO:BagCount(p.item)
    if n > 0 then out[#out + 1] = { p = p, count = n } end
  end
  return out
end

-- Best rank of a family in your bags
local function bestOfFamily(family)
  local best
  for _, p in ipairs(FPO.POISONS) do
    if p.family == family and FPO:BagCount(p.item) > 0 and (not best or p.level > best.level) then best = p end
  end
  return best
end

-- What left-click puts on this hand: the poison on it now, else the one you
-- picked from the menu (or its best rank in your bags), else a default.
function FPO:ClickPoison(slot, st)
  local c = FPO:Char()
  if st and st.poison then return st.poison end
  local chosen = FPO.byItem[c.slot[slot] or 0]
  if chosen then
    if FPO:BagCount(chosen.item) > 0 then return chosen end
    return bestOfFamily(chosen.family) or chosen
  end
  for _, fam in ipairs(FPO.DEFAULT_FAMILY[slot]) do
    local p = bestOfFamily(fam)
    if p then return p end
  end
end

function FPO:Remember(slot, p)
  if p then FPO:Char().slot[slot] = p.item end
end

-- Secure macro text: use the poison, then the weapon slot it should go on.
-- "/use <slot>" while the poison is waiting for a target applies it to that
-- weapon; this is the macro rogues have always used, and it only needs
-- secure attributes (no protected calls from our code).
function FPO:ApplyMacro(p, slot)
  return ("/use %s\n/use %d"):format(FPO:PoisonName(p), slot)
end

---------------------------------------------------------------------------
-- Lockpicking: boxes in your bags, and what the lockpicking button does
---------------------------------------------------------------------------

local function pickLockName()
  local id = FPO.PICK_LOCK
  local ok, n = pcall(function()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
  end)
  n = ok and safe(n)
  if type(n) == "string" and n ~= "" then return n end
  return FPO.PICK_LOCK_EN
end
FPO.PickLockName = pickLockName

function FPO:KnowsPickLock() return isKnownSpell(FPO.PICK_LOCK) end

-- A Lua pattern from one of Blizzard's format strings:
-- "Requires %s (%d)" -> "^Requires (.+) %((%d+)%)$"
local function patternFrom(fmt)
  fmt = fmt:gsub("%%%d%$", "%%")                      -- "%1$s" -> "%s"
  fmt = fmt:gsub("([%(%)%.%[%]%*%+%-%?%^%$])", "%%%1") -- escape magic characters
  fmt = fmt:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
  return "^" .. fmt .. "$"
end
FPO.PatternFrom = patternFrom

local function cleanLine(t)
  t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  return (t:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Reads a bag item's tooltip lines.
-- Returns { locked, openable, skill (N from "Requires Lockpicking (N)"), skillName }
function FPO.ParseBoxLines(lines)
  local out = {}
  local LOCKED = _G.LOCKED or "Locked"
  local OPEN = _G.ITEM_OPENABLE or "<Right Click to Open>"
  local req = patternFrom(_G.ITEM_MIN_SKILL or "Requires %s (%d)")
  for _, raw in ipairs(lines or {}) do
    -- One tooltip line can hold several ("Locked\nRequires Lockpicking (1)")
    for t in (raw .. "\n"):gmatch("(.-)\n") do
      t = cleanLine(t)
      if t == LOCKED or t == "Locked" then
        out.locked = true
      elseif t == OPEN or t == "<Right Click to Open>" then
        out.openable = true
      else
        local name, n = t:match(req)
        if not name then name, n = t:match("^Requires (.+) %((%d+)%)$") end
        if name and not tonumber(n) and tonumber(name) then name, n = n, name end
        if name and tonumber(n) then out.skill, out.skillName = tonumber(n), name end
      end
    end
  end
  return out
end

local function bagLines(bag, slot)
  local out = {}
  if C_TooltipInfo and C_TooltipInfo.GetBagItem then
    local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
    if ok and type(data) == "table" and type(data.lines) == "table" then
      for _, line in ipairs(data.lines) do
        local t = safe(line.leftText)
        if type(t) == "string" then out[#out + 1] = t end
      end
      if #out > 0 then return out end
    end
  end
  if not scanTip then
    scanTip = CreateFrame("GameTooltip", "ForeverPoisonsScanTip", nil, "GameTooltipTemplate")
  end
  scanTip:SetOwner(WorldFrame, "ANCHOR_NONE")
  scanTip:ClearLines()
  pcall(scanTip.SetBagItem, scanTip, bag, slot)
  for i = 1, (scanTip:NumLines() or 0) do
    local fs = _G["ForeverPoisonsScanTipTextLeft" .. i]
    local t = fs and safe(fs:GetText())
    if type(t) == "string" then out[#out + 1] = t end
  end
  scanTip:Hide()
  return out
end

local function numSlots(bag)
  local f = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not f then return 0 end
  local ok, n = pcall(f, bag)
  return (ok and tonumber(safe(n))) or 0
end

-- { id, count, icon, name, hasLoot } or nil for an empty slot
local function slotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" then return nil end
    local id = tonumber(safe(info.itemID))
    if not id then return nil end
    return { id = id, count = tonumber(safe(info.stackCount)) or 1, icon = safe(info.iconFileID),
             name = safe(info.itemName), hasLoot = safe(info.hasLoot) and true or false }
  end
  if GetContainerItemInfo then
    local ok, icon, count, _, _, _, lootable, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
    if not ok then return nil end
    id = tonumber(safe(id))
    link = safe(link)
    if not id and type(link) == "string" then id = tonumber(link:match("|Hitem:(%d+)")) end
    if not id then return nil end
    return { id = id, count = tonumber(safe(count)) or 1, icon = safe(icon), hasLoot = safe(lootable) and true or false }
  end
end

-- Locked things the button should leave alone: rogue diaries (a quest item
-- that says Locked but isn't picked from your bags) and anything you
-- Shift-clicked in the box menu.
FPO.IGNORE_BOX_NAMES = { "diary" }
function FPO:IsIgnoredBox(id, name)
  if FPO:DB().ignoreBoxes[id] then return true end
  name = name or FPO:ItemName(id)
  if type(name) == "string" then
    local low = name:lower()
    for _, w in ipairs(FPO.IGNORE_BOX_NAMES) do
      if low:find(w, 1, true) then return true end
    end
  end
  return false
end

function FPO:IgnoreBox(id)
  FPO:DB().ignoreBoxes[id] = true
  if FPO:Char().box == id then FPO:Char().box = nil end
end

-- Items whose tooltip showed they aren't boxes (an item never becomes Locked)
local notBox = {}

-- Every box in your bags, one entry per kind, in bag order:
--   { item, name, icon, count, skill, locked = n, open = n,
--     slots = { {bag, slot, locked}, ... } }
-- A box counts when its tooltip says Locked, or when it's a known box (Data.lua
-- or seen locked before) that has been picked and waits to be opened.
function FPO:ScanBoxes()
  local db = FPO:DB()
  local out, byId = {}, {}
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, numSlots(bag) do
      local it = slotInfo(bag, slot)
      if it and not notBox[it.id] and not FPO:IsIgnoredBox(it.id, it.name) then
        local lines = bagLines(bag, slot)
        local t = FPO.ParseBoxLines(lines)
        local known, learned = FPO.byBox[it.id], db.boxes[it.id]
        if t.locked and t.skillName and FPO.lockSkillName ~= t.skillName then
          FPO.lockSkillName = t.skillName
          if not FPO:Char().lockSkill then FPO:ScanSkill() end
        end
        if t.locked and not known then db.boxes[it.id] = t.skill or learned or 1 end
        if t.locked or known or learned then
          -- No tooltip at all: guess from the bag's loot flag
          local locked = t.locked and true or false
          if #lines == 0 then locked = not it.hasLoot end
          local e = byId[it.id]
          if not e then
            e = { item = it.id, name = it.name or FPO:ItemName(it.id), icon = it.icon or FPO:ItemIcon(it.id),
                  count = 0, locked = 0, open = 0, slots = {} }
            byId[it.id] = e
            out[#out + 1] = e
          end
          e.skill = e.skill or t.skill or (known and known.skill) or (type(learned) == "number" and learned) or nil
          e.count = e.count + it.count
          if locked then e.locked = e.locked + it.count else e.open = e.open + it.count end
          e.slots[#e.slots + 1] = { bag = bag, slot = slot, locked = locked }
        elseif #lines > 1 then
          -- (one line can be "Retrieving item information": ask again later)
          notBox[it.id] = true
        end
      end
    end
  end
  return out
end

-- Can you pick this box? (Unknown skill on either side: assume yes.)
-- The skill a box really needs. Forever lets you pick some boxes below what
-- the tooltip says (a Sturdy Junkbox lists 175 and picks at 171), so a pick
-- that worked lowers it for next time.
function FPO:PickNeed(e)
  local ok = FPO:DB().lockOk[e.item]
  if ok and ok < (e.skill or 0) then return ok end
  return e.skill or 0
end

function FPO:CanPick(e, skill)
  if skill == nil then skill = FPO:Char().lockSkill end
  return not skill or FPO:PickNeed(e) <= skill
end

-- A pick was cast (the button saw the click): remember the skill it worked at
function FPO:PickWorked(item)
  local skill = FPO:Char().lockSkill
  if not item or not skill then return end
  local db = FPO:DB()
  local listed = (FPO.byBox[item] and FPO.byBox[item].skill) or (type(db.boxes[item]) == "number" and db.boxes[item]) or 0
  if skill < listed and skill < (db.lockOk[item] or math.huge) then db.lockOk[item] = skill end
end

-- What the lockpicking button's left-click does next:
--   { box, action = "open" | "pick", bag, slot, skipped = chosen box that needs more skill }
--   { box, blocked = skill needed }  nothing you can pick or open
--   nil                              no boxes in your bags
-- Opens a picked box before picking another, so clicks go pick, open, pick...
-- Stays on the box kind you chose; when none are left (or it needs more
-- skill), moves on to the next kind in your bags.
function FPO:LockTarget(boxes, skill)
  boxes = boxes or FPO:ScanBoxes()
  if #boxes == 0 then return nil end
  local c = FPO:Char()
  if skill == nil then skill = c.lockSkill end
  -- Pick every box you can first (the chosen kind, then the rest), then
  -- open them all.
  local function pick(e)
    if not FPO:CanPick(e, skill) then return nil end
    for _, s in ipairs(e.slots) do
      if s.locked then return { box = e, action = "pick", bag = s.bag, slot = s.slot } end
    end
  end
  local function open(e)
    for _, s in ipairs(e.slots) do
      if not s.locked then return { box = e, action = "open", bag = s.bag, slot = s.slot } end
    end
  end
  local chosen
  for _, e in ipairs(boxes) do if e.item == c.box then chosen = e end end
  for _, step in ipairs({ pick, open }) do
    local t = chosen and step(chosen)
    if t then return t end
    for _, e in ipairs(boxes) do
      if e ~= chosen then
        t = step(e)
        if t then
          if chosen and step == pick then t.skipped = chosen end
          return t
        end
      end
    end
  end
  -- Nothing the numbers say you can pick: try the easiest locked box anyway,
  -- since Forever's real requirement is often lower. The game says no if not.
  local best
  for _, e in ipairs(boxes) do
    if e.locked > 0 and (not best or (e == chosen and FPO:PickNeed(e) <= FPO:PickNeed(best))
        or FPO:PickNeed(e) < FPO:PickNeed(best)) then best = e end
  end
  if best then
    local t = pick(best) or nil
    if not t then
      for _, sl in ipairs(best.slots) do
        if sl.locked then t = { box = best, action = "pick", bag = sl.bag, slot = sl.slot }; break end
      end
    end
    t.try = FPO:PickNeed(best)
    return t
  end
  local e = chosen or boxes[1]
  return { box = e, blocked = FPO:PickNeed(e) }
end

-- Secure macro text for a LockTarget: Pick Lock and then the box's bag slot
-- (while Pick Lock waits for a target, "/use bag slot" picks that item), or
-- just "/use bag slot" to open a picked box.
function FPO:LockMacro(t)
  if not t or not t.action then return nil end
  if t.action == "pick" then
    return ("/cast %s\n/use %d %d"):format(pickLockName(), t.bag, t.slot)
  end
  return ("/use %d %d"):format(t.bag, t.slot)
end

function FPO:ChooseBox(item)
  FPO:Char().box = item
end

---------------------------------------------------------------------------
-- Alerts: Forever Metrics feed when it's there and on, else one chat line
---------------------------------------------------------------------------

-- Returns "feed" or "chat" (handy for testing)
function FPO:Notify(text)
  if FPO:GetSetting("feedAlerts") then
    local FM = _G.ForeverMetrics
    if type(FM) == "table" and type(FM.OnNewEntry) == "function" and type(FM.GetSetting) == "function" then
      local ok, on = pcall(FM.GetSetting, FM, "feed")
      if ok and on then
        local ok2 = pcall(FM.OnNewEntry, FM, { t = time(), k = "poison", x = text })
        if ok2 then return "feed" end
      end
    end
  end
  print(FPO.PREFIX .. " " .. text)
  return "chat"
end

local function lowSound()
  if not FPO:GetSetting("lowSound") then return end
  pcall(PlaySound, (SOUNDKIT and SOUNDKIT.RAID_WARNING) or 8959, "Master")
end

local function fmtLeft(sec)
  sec = math.max(0, math.floor((sec or 0) + 0.5))
  if sec >= 60 then return ("%d min"):format(math.floor(sec / 60)) end
  return ("%d sec"):format(sec)
end
FPO.FmtLeft = fmtLeft

-- Called once a second with fresh states. prev holds last tick's per slot.
local prev = {}
function FPO:CheckAlerts(states)
  for _, slot in ipairs(FPO.SLOTS) do
    local st, old = states[slot], prev[slot]
    if st and old and old.weapon == st.weapon and st.weapon then
      local p = st.poison or old.poison
      local icon = p and ("|T%s:0|t "):format(FPO:ItemIcon(p.item)) or ""
      local name = p and FPO:PoisonName(p) or "Poison"
      if old.has and not st.has then
        if FPO:GetSetting("alerts") then FPO:Notify(("%s%s wore off your %s."):format(icon, name, FPO.HAND[slot])) end
        st.lowSent = nil
      elseif st.has and FPO:IsLow(st) then
        st.lowSent = old.lowSent
        if not old.lowSent then
          st.lowSent = true
          if FPO:GetSetting("alerts") then
            local what = (st.left and st.left < (FPO:GetSetting("lowMinutes") or 5) * 60)
              and (fmtLeft(st.left) .. " left") or (("%d charges left"):format(st.charges or 0))
            FPO:Notify(("%s%s on your %s: %s."):format(icon, name, FPO.HAND[slot], what))
          end
          lowSound()
        end
      end
    elseif st and old and st.has and FPO:IsLow(st) then
      st.lowSent = old.lowSent -- weapon swapped: don't re-alert straight away
    end
    prev[slot] = st
  end
end

---------------------------------------------------------------------------
-- Restock plan
---------------------------------------------------------------------------

FPO.merchant = nil -- [itemID] = { index, price (copper each), qty, avail } while a vendor is open

function FPO:Price(id)
  local m = FPO.merchant and FPO.merchant[id]
  if m then return m.price, "vendor" end
  local p = FPO:DB().prices[id]
  if p then return p, "saved" end
end

-- The poisons a character's table lists: in bags, known, or with a target
function FPO:ListedPoisons(c, count)
  -- One row per family: its highest rank you know and can use. A family you
  -- know no recipe for shows its highest rank in bags (or with a target).
  local level = c.level or 60
  local best, order = {}, {}
  for _, p in ipairs(FPO.POISONS) do
    local have = count(p.item)
    local known = (c.known[p.spell] and p.level <= level) and true or false
    local listed = known or have > 0 or (c.keep[p.item] or 0) > 0
    if listed then
      local b = best[p.family]
      if not b then order[#order + 1] = p.family end
      if not b or (known and not b.known) or (known == b.known and p.level > b.p.level) then
        best[p.family] = { p = p, known = known }
      end
    end
  end
  local out = {}
  for _, fam in ipairs(order) do
    local p = best[fam].p
    out[#out + 1] = { p = p, have = count(p.item), keep = c.keep[p.item] or 0 }
  end
  return out
end

-- Every poison in your bags, any rank (for the right-click menu)
function FPO:BagPoisons()
  local out = {}
  for _, p in ipairs(FPO.POISONS) do
    local have = FPO:BagCount(p.item)
    if have > 0 then out[#out + 1] = { p = p, have = have } end
  end
  return out
end

-- c: a character table. count(id) -> how many in bags.
-- Returns { rows, makes = {{p, n, crafts}}, mats = {{id, need, have, short}},
--           short (any), cost (copper, nil if a price is unknown), costSource }
function FPO:Plan(c, count)
  local plan = { makes = {}, mats = {}, rows = FPO:ListedPoisons(c, count) }
  local need = {}
  for _, r in ipairs(plan.rows) do
    local p = r.p
    r.make = math.max(0, r.keep - r.have)
    if r.keep > 0 and r.make > 0 then
      local crafts = math.ceil(r.make / (p.makes or 1))
      plan.makes[#plan.makes + 1] = { p = p, n = crafts * (p.makes or 1), crafts = crafts }
      for i = 1, #p.mats, 2 do
        need[p.mats[i]] = (need[p.mats[i]] or 0) + p.mats[i + 1] * crafts
      end
    end
  end
  local cost, known = 0, true
  local sources = {}
  for _, m in ipairs(FPO.MATERIALS) do
    if need[m.id] then
      local have = count(m.id)
      local short = math.max(0, need[m.id] - have)
      plan.mats[#plan.mats + 1] = { id = m.id, need = need[m.id], have = have, short = short }
      if short > 0 then
        plan.short = true
        local price, src = FPO:Price(m.id)
        if price then cost = cost + price * short; sources[src] = true
        else known = false end
      end
    end
  end
  if plan.short and known then
    plan.cost = cost
    plan.costSource = sources.saved and "saved" or "vendor"
  end
  return plan
end

-- "Makes 8 Instant, 8 Deadly. Materials about 1g 64s. Buys only what you're short."
function FPO:PlanText(plan)
  if #plan.makes == 0 then
    local any = false
    for _, r in ipairs(plan.rows) do if r.keep > 0 then any = true end end
    if any then return "Everything is stocked." end
    return "Set how many of each poison to keep with + and -."
  end
  local parts = {}
  for _, m in ipairs(plan.makes) do parts[#parts + 1] = ("%d %s"):format(m.n, FPO:ShortName(m.p)) end
  local s = "Makes " .. table.concat(parts, ", ") .. "."
  if not plan.short then
    s = s .. " You have the materials."
  elseif plan.cost then
    s = s .. (" Materials about %s."):format(FPO:Money(plan.cost)) .. " Buys only what you're short."
  else
    s = s .. " Buys only what you're short."
  end
  return s
end

function FPO:LivePlan()
  return FPO:Plan(FPO:Char(), function(id) return FPO:BagCount(id) end)
end

function FPO:SetKeep(c, item, delta)
  local v = math.max(0, math.min(KEEP_MAX, (c.keep[item] or 0) + delta * KEEP_STEP))
  c.keep[item] = v > 0 and v or nil
end

---------------------------------------------------------------------------
-- Vendors: prices, buying
---------------------------------------------------------------------------

local function merchantItemID(i)
  if GetMerchantItemID then
    local ok, id = pcall(GetMerchantItemID, i)
    id = ok and tonumber(safe(id))
    if id then return id end
  end
  local link = GetMerchantItemLink and safe(GetMerchantItemLink(i))
  return type(link) == "string" and tonumber(link:match("|Hitem:(%d+)")) or nil
end

-- Reads the open vendor. Returns true if it sells any poison material.
function FPO:ScanMerchant()
  local list, any = {}, false
  local db = FPO:DB()
  local n = (GetMerchantNumItems and safe(GetMerchantNumItems())) or 0
  for i = 1, n do
    local id = merchantItemID(i)
    if id and FPO.isMaterial[id] then
      local info
      if C_MerchantFrame and C_MerchantFrame.GetItemInfo then
        local ok, t = pcall(C_MerchantFrame.GetItemInfo, i)
        if ok and type(t) == "table" then info = { price = safe(t.price), qty = safe(t.stackCount), avail = safe(t.numAvailable) } end
      end
      if not info and GetMerchantItemInfo then
        local _, _, price, qty, avail = GetMerchantItemInfo(i)
        info = { price = safe(price), qty = safe(qty), avail = safe(avail) }
      end
      local price, qty = tonumber(info and info.price), tonumber(info and info.qty) or 1
      if price and price > 0 then
        qty = math.max(1, qty)
        local each = price / qty
        list[id] = { index = i, price = each, qty = qty, avail = tonumber(info.avail) or -1 }
        db.prices[id] = each
        any = true
      end
    end
  end
  FPO.merchant = any and list or nil
  return any
end

-- How many of each to buy so you're short of nothing (only what this vendor sells)
function FPO:BuyList(plan)
  local out, cost = {}, 0
  for _, m in ipairs(plan.mats) do
    local v = m.short > 0 and FPO.merchant and FPO.merchant[m.id]
    if v then
      local n = m.short
      if v.avail and v.avail >= 0 then n = math.min(n, v.avail * v.qty) end
      if n > 0 then
        out[#out + 1] = { id = m.id, n = n, v = v }
        cost = cost + n * v.price
      end
    end
  end
  return out, cost
end

FPO.busyUntil = 0

function FPO:BuyMaterials()
  if not FPO.merchant then FPO:Print("talk to a poison vendor first."); return end
  local list, cost = FPO:BuyList(FPO:LivePlan())
  if #list == 0 then return end
  local money = safe(GetMoney()) or 0
  if cost > money then FPO:Print(("you need %s for the materials."):format(FPO:Money(cost))); return end
  for _, b in ipairs(list) do
    local v = b.v
    if v.qty > 1 then
      -- Sold in bundles: one bundle per call
      for _ = 1, math.ceil(b.n / v.qty) do pcall(BuyMerchantItem, v.index) end
    else
      local maxStack = (GetMerchantItemMaxStack and safe(GetMerchantItemMaxStack(v.index))) or 20
      maxStack = math.max(1, tonumber(maxStack) or 20)
      local left = b.n
      while left > 0 do
        local n = math.min(left, maxStack)
        local ok, err = pcall(BuyMerchantItem, v.index, n)
        if not ok then FPO:Err("buy", err); break end
        left = left - n
      end
    end
    FPO:Debug("bought", b.n, FPO:ItemName(b.id))
  end
  FPO.busyUntil = GetTime() + 3 -- until the bags catch up
end

---------------------------------------------------------------------------
-- Crafting
---------------------------------------------------------------------------

-- How many of a poison you can craft from what's in your bags
function FPO:CanCraft(p, count)
  count = count or function(id) return FPO:BagCount(id) end
  local n = math.huge
  for i = 1, #p.mats, 2 do n = math.min(n, math.floor(count(p.mats[i]) / p.mats[i + 1])) end
  return n == math.huge and 0 or n
end

function FPO:IsCasting()
  if not UnitCastingInfo then return false end
  local ok, name = pcall(UnitCastingInfo, "player")
  if not ok then return false end
  if issecretvalue and issecretvalue(name) then return true end
  return name ~= nil
end

-- Next thing the step button does:
--   { kind = "buy", cost } | { kind = "craft", p, n } | { kind = "busy", text }
--   { kind = "wait", text } (needs a vendor) | { kind = "done" }
function FPO:NextStep(plan)
  plan = plan or FPO:LivePlan()
  if GetTime() < FPO.busyUntil then return { kind = "busy", text = "Buying..." } end
  if FPO:IsCasting() and FPO.crafting then return { kind = "busy", text = "Crafting..." } end
  if FPO.merchant then
    local list, cost = FPO:BuyList(plan)
    if #list > 0 then return { kind = "buy", cost = cost } end
  end
  for _, m in ipairs(plan.makes) do
    local n = math.min(m.crafts, FPO:CanCraft(m.p))
    if n > 0 then return { kind = "craft", p = m.p, n = n * (m.p.makes or 1), crafts = n } end
  end
  if #plan.makes > 0 then return { kind = "wait", text = "Visit a poison vendor" } end
  return { kind = "done" }
end

-- Craft n of poison p. Modern API first (C_TradeSkillUI.CraftRecipe with a
-- count), else the Classic window's DoTradeSkill. Both need the Poisons
-- window open; if it isn't, we try to open it and ask for another click.
function FPO:Craft(p, crafts)
  local kind = FPO:TradeSkillOpen()
  if not kind then
    local T = C_TradeSkillUI
    if T and T.OpenTradeSkill and pcall(T.OpenTradeSkill, FPO.POISONS_SKILLLINE) then
      FPO:Print("opening Poisons. Click Craft again once it's open.")
    else
      FPO:Print(("open your %s window (spellbook), then click Craft again."):format(poisonsSkillName()))
    end
    return false
  end
  FPO.crafting = true
  if kind == "modern" and C_TradeSkillUI.CraftRecipe then
    local ok, err = pcall(C_TradeSkillUI.CraftRecipe, p.spell, crafts)
    if ok then return true end
    FPO:Err("CraftRecipe", err)
  end
  if DoTradeSkill and GetNumTradeSkills and GetTradeSkillInfo then
    local want, en = FPO:PoisonName(p), p.en
    for i = 1, (safe(GetNumTradeSkills()) or 0) do
      local link = GetTradeSkillItemLink and safe(GetTradeSkillItemLink(i))
      local item = type(link) == "string" and tonumber(link:match("|Hitem:(%d+)"))
      local name = safe((GetTradeSkillInfo(i)))
      if item == p.item or name == want or name == en then
        local ok, err = pcall(DoTradeSkill, i, crafts)
        if ok then return true end
        FPO:Err("DoTradeSkill", err)
        break
      end
    end
  end
  FPO.crafting = false
  FPO:Print(("couldn't find %s in your Poisons window."):format(FPO:PoisonName(p)))
  return false
end

function FPO:DoStep()
  if InCombatLockdown() then FPO:Print("try again after the fight."); return end
  local step = FPO:NextStep()
  if step.kind == "buy" then FPO:BuyMaterials()
  elseif step.kind == "craft" then FPO:Craft(step.p, step.crafts) end
  FPO:Changed()
end

---------------------------------------------------------------------------
-- Saving this character's counts (for the other rogues' tabs)
---------------------------------------------------------------------------

function FPO:SaveBags()
  local c = FPO:Char()
  local bags = {}
  for _, p in ipairs(FPO.POISONS) do
    local n = FPO:BagCount(p.item)
    if n > 0 then bags[p.item] = n end
  end
  for _, m in ipairs(FPO.MATERIALS) do
    local n = FPO:BagCount(m.id)
    if n > 0 then bags[m.id] = n end
  end
  c.bags = bags
  c.seen = time()
end

---------------------------------------------------------------------------
-- Change notification: redraw the bar and the panel (throttled)
---------------------------------------------------------------------------

local queued = false
function FPO:Changed()
  if queued then return end
  queued = true
  C_Timer.After(0.2, function()
    queued = false
    if FPO.Bar then FPO:Try("bar update", FPO.Bar.Update, FPO.Bar) end
    if FPO.Panel then FPO:Try("panel update", FPO.Panel.Refresh, FPO.Panel) end
  end)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local H = {}

local function onLogin()
  local db = FPO:DB()
  local _, class = UnitClass("player")
  class = safe(class)
  local key = FPO:CharKey()
  -- Keep saved data of every character; only rogues get a table and the addon
  if db.chars[key] then db.chars[key].class = class or db.chars[key].class end
  if class ~= "ROGUE" then return false end
  FPO.me = key
  local c = FPO:Char()
  c.class = "ROGUE"
  c.level = safe(UnitLevel("player")) or c.level
  FPO:ScanSkill()
  FPO:ScanRecipes()
  FPO:SaveBags()
  return true
end

function H.PLAYER_LOGIN()
  if not onLogin() then
    ev:UnregisterAllEvents()
    return
  end
  FPO.ready = true
  FPO:RegisterSlash()
  if FPO.Bar then FPO:Try("bar build", FPO.Bar.Build, FPO.Bar) end
  if FPO.Macro then FPO:Try("macro build", FPO.Macro.Build, FPO.Macro) end
  C_Timer.NewTicker(1, function()
    if FPO.Bar then FPO:Try("bar tick", FPO.Bar.Tick, FPO.Bar) end
  end)
  -- Item names can come in late on a fresh login
  C_Timer.After(5, function() FPO:ResetNames(); FPO:Changed() end)
  FPO:Changed()
end

function H.BAG_UPDATE_DELAYED()
  FPO.busyUntil = 0
  FPO:SaveBags()
  -- Right away, not throttled: the lockpicking button's macro names a bag
  -- slot, so it must follow the bags before the next click
  if FPO.Bar then FPO:Try("bar update", FPO.Bar.Update, FPO.Bar) end
  FPO:Changed()
end
function H.LOOT_CLOSED() FPO:Changed() end
function H.UNIT_SPELLCAST_SUCCEEDED(unit, _, spellID)
  if safe(unit) ~= "player" or safe(spellID) ~= FPO.PICK_LOCK then return end
  local p = FPO.lastPick
  if p and GetTime() - p.t < 15 then FPO:PickWorked(p.item) end
  FPO.lastPick = nil
  -- The box's tooltip drops "Locked" a moment after the cast
  C_Timer.After(0.3, function() FPO:Changed() end)
  C_Timer.After(1, function() FPO:Changed() end)
end
function H.UNIT_INVENTORY_CHANGED(unit) if safe(unit) == "player" then FPO:Changed() end end
H.PLAYER_EQUIPMENT_CHANGED = function() FPO:Changed() end
function H.PLAYER_REGEN_ENABLED() if FPO.Bar then FPO:Try("after combat", FPO.Bar.AfterCombat, FPO.Bar) end end
function H.PLAYER_REGEN_DISABLED() if FPO.Bar then FPO:Try("combat", FPO.Bar.EnterCombat, FPO.Bar) end end
function H.PLAYER_LEVEL_UP(level)
  FPO:Char().level = tonumber(safe(level)) or safe(UnitLevel("player"))
  FPO:ScanRecipes()
  FPO:Changed()
end
function H.SKILL_LINES_CHANGED() FPO:ScanSkill(); FPO:Changed() end
function H.LEARNED_SPELL_IN_TAB() FPO:ScanRecipes(); FPO:Changed() end
H.SPELLS_CHANGED = H.LEARNED_SPELL_IN_TAB
function H.TRADE_SKILL_SHOW() C_Timer.After(0.5, function() FPO:Try("trade scan", FPO.ScanTradeSkill, FPO); FPO:Changed() end) end
H.TRADE_SKILL_LIST_UPDATE = H.TRADE_SKILL_SHOW
H.TRADE_SKILL_UPDATE = H.TRADE_SKILL_SHOW
function H.GET_ITEM_INFO_RECEIVED(id)
  id = safe(id)
  if id and (FPO.byItem[id] or FPO.isMaterial[id] or FPO.byBox[id]) then FPO:ResetNames(); FPO:Changed() end
end
function H.UNIT_SPELLCAST_STOP(unit)
  if safe(unit) ~= "player" then return end
  C_Timer.After(0.3, function()
    if not FPO:IsCasting() then FPO.crafting = false end
    FPO:Changed()
  end)
end
H.UNIT_SPELLCAST_INTERRUPTED = H.UNIT_SPELLCAST_STOP
H.UNIT_SPELLCAST_FAILED = H.UNIT_SPELLCAST_STOP
function H.UNIT_SPELLCAST_START(unit) if safe(unit) == "player" then FPO:Changed() end end

function H.MERCHANT_SHOW()
  local sells = FPO:ScanMerchant()
  if sells and FPO:GetSetting("autoOpen") and FPO.Panel and not InCombatLockdown() then
    FPO.Panel:OpenAtVendor()
  end
  FPO:Changed()
end
function H.MERCHANT_UPDATE() if FPO.merchant then FPO:ScanMerchant(); FPO:Changed() end end
function H.MERCHANT_CLOSED()
  FPO.merchant = nil
  if FPO.Panel then FPO.Panel:CloseFromVendor() end
  FPO:Changed()
end

local UNIT_EVENTS = {
  UNIT_INVENTORY_CHANGED = true, UNIT_SPELLCAST_STOP = true, UNIT_SPELLCAST_START = true,
  UNIT_SPELLCAST_INTERRUPTED = true, UNIT_SPELLCAST_FAILED = true, UNIT_SPELLCAST_SUCCEEDED = true,
}

ev:SetScript("OnEvent", function(_, event, ...)
  if event ~= "PLAYER_LOGIN" and not FPO.ready then return end
  local fn = H[event]
  if not fn then return end
  local ok, err = pcall(fn, ...)
  if not ok then FPO:Err(event, err) end
end)

for event in pairs(H) do
  local ok = false
  if UNIT_EVENTS[event] and ev.RegisterUnitEvent then
    ok = pcall(ev.RegisterUnitEvent, ev, event, "player")
  end
  if not ok then pcall(ev.RegisterEvent, ev, event) end
end

---------------------------------------------------------------------------
-- Slash commands (rogues only)
---------------------------------------------------------------------------

local HELP = {
  "/fpo  open or close the poisons window",
  "/fpo move  drag the poison bar (or use Edit Mode); /fpo move again to lock",
  "/fpo macro  which macros the macro helper follows (tick them in Options, or add a line #fpo)",
  "/fpo fixkeys  make Shift/Ctrl/Alt + your macro's key press the macro (not bar switching etc.)",
  "/fpo unignore  bring back boxes you Shift-clicked away in the box menu",
  "/fpo reset  put the bar and macro helper back in the default spot",
  "/fpo scale N  bar size, 0.5 to 2",
  "/fpo options  the Options tab",
  "/fpo debug  print errors in chat",
}

function FPO:RegisterSlash()
  SLASH_FOREVERPOISONS1 = "/fpo"
  SLASH_FOREVERPOISONS2 = "/foreverpoisons"
  SlashCmdList.FOREVERPOISONS = function(arg)
    arg = (arg or ""):lower()
    local cmd, val = arg:match("^(%S*)%s*(.-)$")
    local db = FPO:DB()
    if cmd == "" then
      if FPO.Panel then FPO.Panel:Toggle() end
    elseif cmd == "move" then
      if FPO.Bar then FPO.Bar:ToggleMove() end
      if FPO.Macro and not InCombatLockdown() then FPO.Macro:SetEditing(not FPO.Macro:IsEditing()) end
    elseif cmd == "macro" then
      if FPO.Macro then FPO.Macro:Command(val) end
    elseif cmd == "unignore" then
      wipe(db.ignoreBoxes)
      FPO:Print("the lockpicking button uses every box again (diaries stay skipped).")
      FPO:Changed()
    elseif cmd == "fixkeys" then
      FPO:FixKeys()
    elseif cmd == "reset" then
      db.point = { unpack(FPO.DEFAULTS.point) }
      db.macroPoint = { unpack(FPO.DEFAULTS.macroPoint) }
      if FPO.Macro then FPO.Macro:ApplyPosition() end
      db.scale = FPO.DEFAULTS.scale
      if FPO.Bar then FPO.Bar:ApplyPosition() end
      FPO:Print("bar position and size reset.")
    elseif cmd == "scale" and tonumber(val) then
      db.scale = math.max(0.5, math.min(2, tonumber(val)))
      if FPO.Bar then FPO.Bar:ApplyPosition() end
      FPO:Print("bar scale", db.scale)
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
      if FPO.Panel then FPO.Panel:Open("options") end
    elseif cmd == "debug" then
      FPO.debug = not FPO.debug
      FPO:Print("debug:", FPO.debug and "on" or "off")
    else
      FPO:Print("commands:")
      for _, line in ipairs(HELP) do print("  " .. line) end
    end
  end
end
