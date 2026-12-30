-- Forever Mage: core
-- Settings, saved data, what you can conjure (highest rank you know), the
-- top-up and trade logic, reagent counts and the restock plan, buying at a
-- vendor, low-supply alerts, the duo glow, events and /fmage. Panel.lua draws
-- the /fmage window, Travel.lua the travel popup and the minimap button,
-- Bar.lua the mage bar.
--
-- Only runs for mages. Other characters load the files and stop at login,
-- leaving the saved data alone.
--
-- Forever notes (see ForeverMetrics for the history):
--   * Some API returns are "secret values" that can't be compared or used.
--     Everything read from the game goes through safe() first.
--   * Never register COMBAT_LOG_EVENT_UNFILTERED (blocked-action popup).
--   * Events are registered with pcall and handlers run inside pcall; errors
--     are saved to ForeverMageDB.errors and print only with /fmage debug.
--   * Nothing is ever sent anywhere: no addon messages, no chat.

local ADDON, ns = ...
local FMG = ns.FMG

FMG.PREFIX = "|cff8fb4ffForever Mage:|r"
FMG.debug = false
_G.ForeverMage = FMG

BINDING_HEADER_FOREVERMAGE = "Forever Mage"
BINDING_NAME_FOREVERMAGE_TRAVEL = "Open / close the travel popup"
BINDING_NAME_FOREVERMAGE_PANEL = "Open / close the Mage Kit window"

---------------------------------------------------------------------------
-- Settings: one row each. Panel.lua builds Options from this table.
-- `choices` rows are cycled with a button; `item` rows are a reagent's
-- Restock switch (greyed out below the reagent's level); the rest are
-- checkboxes. `hint` is the grey line under the label.
---------------------------------------------------------------------------

FMG.SETTINGS = {
  { group = "Reagents", key = "restock17031", item = 17031, label = "Restock Rune of Teleportation", hint = "Teleports \194\183 sold by reagent vendors", default = true },
  { group = "Reagents", key = "restock17056", item = 17056, label = "Restock Light Feather", hint = "Slow Fall", default = false },
  { group = "Reagents", key = "restock17032", item = 17032, label = "Restock Rune of Portals", hint = "Portals \194\183 unlocks at level 40", default = false },
  { group = "Reagents", key = "restock17020", item = 17020, label = "Restock Arcane Powder", hint = "Arcane Brilliance \194\183 unlocks at level 56", default = false },
  { group = "Conjure", key = "waterTarget", label = "Top up water to", default = 20,
    choices = { { 0, "Off" }, { 10, "10" }, { 20, "20" }, { 40, "40" }, { 60, "60" }, { 80, "80" } } },
  { group = "Conjure", key = "foodTarget", label = "Top up food to", default = 20,
    choices = { { 0, "Off" }, { 10, "10" }, { 20, "20" }, { 40, "40" }, { 60, "60" }, { 80, "80" } } },
  { group = "Conjure", key = "lowWater", label = "Alert when water or food is under", default = 5,
    choices = { { 0, "Off" }, { 3, "3" }, { 5, "5" }, { 10, "10" }, { 20, "20" } } },
  { group = "General", key = "feedAlerts", label = "Send alerts to the Forever Metrics feed",
    hint = "Low water, food or runes. Falls back to chat when Forever Metrics isn't installed.", default = true },
  { group = "General", key = "autoOpen", label = "Open /fmage at a reagent vendor",
    hint = "Opens beside the vendor window when it sells a reagent you restock.", default = true },
  { group = "General", key = "duoGlow", label = "Glow when your duo partner asks",
    hint = "Lights up the water or port button when they say \"water\" or \"port\".", default = true },
  { group = "General", key = "showBar", label = "Show the mage bar",
    hint = "Travel and food & water icons on screen. Move it with Edit Mode or /fmage move.", default = true },
  { group = "General", key = "showBlast", label = "Show Arcane Blast spell power",
    hint = "Under the mage bar after each Arcane Blast: your arcane spell power with the stacks.", default = true },
  { group = "General", key = "minimap", label = "Show the minimap button",
    hint = "Opens the travel popup. The mage bar does the same, so it's off unless you want both.", default = false },
}

FMG.DEFAULTS = {
  point = { "CENTER", "UIParent", "CENTER", 260, 0 }, -- travel popup
  barPoint = { "CENTER", "UIParent", "CENTER", 0, -200 }, -- mage bar
  minimapAngle = 200,
}

FMG.KEEP_STEP, FMG.KEEP_MAX = 5, 200
FMG.TRADE_EACH = 10
FMG.RUNE_LOW = 2
FMG.GLOW_SECONDS = 30

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
FMG.safe = safe

function FMG:Print(...)
  print(FMG.PREFIX, ...)
end

function FMG:Debug(...)
  if FMG.debug then print("|cff888888Forever Mage:|r", ...) end
end

-- Error log: saved to ForeverMageDB.errors (newest last, up to 40; a repeat
-- bumps a count) so an uploaded saved file shows what failed.
local function saveError(where, ...)
  pcall(function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if issecretvalue and issecretvalue(v) then v = "<secret>" end
      parts[#parts + 1] = tostring(v)
    end
    local err = table.concat(parts, " "):sub(1, 400)
    local db = ForeverMageDB
    if type(db) ~= "table" then return end
    db.errors = db.errors or {}
    local list = db.errors
    for i = #list, math.max(1, #list - 20), -1 do
      local o = list[i]
      if o.where == where and o.err == err then o.n, o.last = (o.n or 1) + 1, time(); return end
    end
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    list[#list + 1] = { t = time(), where = tostring(where), err = err, v = meta and meta("ForeverMage", "Version"), n = 1 }
    while #list > 40 do table.remove(list, 1) end
  end, ...)
end

function FMG:Err(where, ...)
  saveError(where, ...)
  if FMG.debug then print("|cffff5555Forever Mage error|r", where, ...) end
end

function FMG:Try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then FMG:Err(label, err) end
  return ok
end

---------------------------------------------------------------------------
-- Saved data: ForeverMageDB (account-wide)
--   settings  {key = value}     prices {itemID = copper each, last vendor seen}
--   point     travel popup spot     panelPoint  /fmage window spot
--   minimapAngle                    errors      caught errors
--   chars["Name-Realm"] = { name, class, level, keep = {itemID = n}, seen }
---------------------------------------------------------------------------

function FMG:DB()
  ForeverMageDB = ForeverMageDB or {}
  local db = ForeverMageDB
  for k, v in pairs(FMG.DEFAULTS) do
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
  return db
end

function FMG:CharKey()
  local db = FMG:DB()
  local name = safe(UnitName("player")) or "?"
  -- Forever's GetRealmName() can return "": fall back to the last realm seen
  local realm = safe(GetRealmName and GetRealmName())
  if type(realm) == "string" and realm ~= "" then db.realm = realm
  else realm = db.realm or (ForeverMetricsDB and ForeverMetricsDB.realm) or "?" end
  return name .. "-" .. realm, name
end

function FMG:Char(key)
  local db = FMG:DB()
  local name
  if not key then key, name = FMG:CharKey() end
  local c = db.chars[key] or {}
  db.chars[key] = c
  c.name = c.name or name or key:match("^[^-]+")
  c.keep = c.keep or {}
  return c
end

function FMG:Level()
  local c = FMG:Char()
  return c.level or tonumber(safe(UnitLevel("player"))) or 1
end

function FMG:GetSetting(key)
  local s = FMG:DB().settings
  if s[key] ~= nil then return s[key] end
  for _, d in ipairs(FMG.SETTINGS) do
    if d.key == key then return d.default end
  end
end

local hooks = {}
function FMG:OnSetting(key, fn)
  hooks[key] = hooks[key] or {}
  table.insert(hooks[key], fn)
end

function FMG:SetSetting(key, value)
  FMG:DB().settings[key] = value
  for _, fn in ipairs(hooks[key] or {}) do
    local ok, err = pcall(fn, value)
    if not ok then FMG:Err("setting " .. tostring(key), err) end
  end
  FMG:Changed()
end

---------------------------------------------------------------------------
-- Items and spells
---------------------------------------------------------------------------

function FMG:ItemName(id, fallback)
  local ok, n = pcall(function()
    if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(id) end
    if GetItemInfo then return (GetItemInfo(id)) end
  end)
  n = ok and safe(n) or nil
  if type(n) == "string" and n ~= "" then return n end
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  if fallback then return fallback end
  local r = FMG.byReagent[id] or FMG.byConjured[id]
  return r and r.en or ("item " .. tostring(id))
end

function FMG:ItemIcon(id)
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
  return "Interface\\Icons\\INV_Misc_QuestionMark"
end

function FMG:SpellName(id, fallback)
  local ok, n = pcall(function()
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(id) end
    if GetSpellInfo then return (GetSpellInfo(id)) end
  end)
  n = ok and safe(n)
  if type(n) == "string" and n ~= "" then return n end
  return fallback
end

function FMG:SpellIcon(id)
  local ok, icon = pcall(function()
    if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
    if GetSpellTexture then return GetSpellTexture(id) end
  end)
  icon = ok and safe(icon)
  return icon or "Interface\\Icons\\Spell_Arcane_TeleportOrgrimmar"
end

-- "Teleport: Orgrimmar" -> "Orgrimmar" in your language, else the English city
function FMG:CityName(t)
  local n = FMG:SpellName(t.spell)
  local city = type(n) == "string" and n:match("^[^:]+:%s*(.+)$")
  return city or t.city
end

function FMG:Known(id)
  for _, f in ipairs({ IsPlayerSpell, IsSpellKnown }) do
    if f then
      local ok, r = pcall(f, id)
      if ok and safe(r) then return true end
    end
  end
  return false
end

-- Count in your bags (not the bank)
function FMG:BagCount(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, id, false)
  return (ok and tonumber(safe(n))) or 0
end

-- Gold text: "1g 64s", "35s 20c"
function FMG:Money(copper)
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
-- Conjuring: highest rank you know, top-up and trade
---------------------------------------------------------------------------

-- kind = "water" | "food". known(spellID) defaults to the game.
-- Returns { kind, best (rank row or nil), next (rank row or nil), have, target }
function FMG:Conjure(kind, known, count)
  known = known or function(id) return FMG:Known(id) end
  count = count or function(id) return FMG:BagCount(id) end
  local list = kind == "water" and FMG.WATER or FMG.FOOD
  local best
  for _, r in ipairs(list) do
    if known(r.spell) then best = r end
  end
  local nxt = list[(best and best.rank or 0) + 1]
  local key = kind == "water" and "waterTarget" or "foodTarget"
  return { kind = kind, best = best, next = nxt, have = best and count(best.item) or 0,
           target = FMG:GetSetting(key) or 0 }
end

-- "Rank 3 · next rank at 30"
function FMG:RankText(st, level)
  level = level or FMG:Level()
  if not st.best then
    return st.next and ("Not learned \194\183 rank 1 at level %d"):format(st.next.level) or "Not learned"
  end
  local s = ("Rank %d"):format(st.best.rank)
  if not st.next then return s .. " \194\183 top rank" end
  if st.next.level <= level then return s .. (" \194\183 rank %d at your trainer"):format(st.next.rank) end
  return s .. (" \194\183 next rank at %d"):format(st.next.level)
end

function FMG:ConjureName(st)
  if st.best then return FMG:ItemName(st.best.item, st.best.en) end
  return FMG.CONJURE_EN[st.kind]
end

-- Which one the top-up button conjures: the one furthest below its target
-- (have / target), water on a tie. nil when both are met (or unknown).
function FMG:TopUpPick(w, f)
  local pick, low
  for _, st in ipairs({ w, f }) do
    if st.best and st.target > 0 and st.have < st.target then
      local ratio = st.have / st.target
      if not low or ratio < low then pick, low = st, ratio end
    end
  end
  return pick
end

-- Trade button: is your target someone you can trade with right now?
-- Returns true, or false and why.
function FMG:CanTradeTarget()
  if not safe(UnitExists("target")) then return false, "Target a player first." end
  if safe(UnitIsUnit("target", "player")) then return false, "Target someone else." end
  if not safe(UnitIsPlayer("target")) then return false, "Your target isn't a player." end
  if not safe(UnitIsFriend("player", "target")) then return false, "Your target isn't friendly." end
  if CheckInteractDistance then
    local ok, near = pcall(CheckInteractDistance, "target", 2)
    -- (a secret answer counts as "close enough": the game says no if not)
    if ok and not (issecretvalue and issecretvalue(near)) and not near then
      return false, "Get closer to your target to trade."
    end
  end
  return true
end

FMG.tradeUntil = 0

-- IN-GAME CHECK: InitiateTrade from a button click, then TRADE_SHOW fills it
function FMG:StartTrade()
  if InCombatLockdown() then FMG:Print("trading waits until the fight is over."); return false end
  local ok, why = FMG:CanTradeTarget()
  if not ok then FMG:Print(why); return false end
  FMG.tradeUntil = GetTime() + 15
  local ok2, err = pcall(InitiateTrade, "target")
  if not ok2 then FMG:Err("InitiateTrade", err); FMG.tradeUntil = 0; return false end
  return true
end

local function numSlots(bag)
  local f = (C_Container and C_Container.GetContainerNumSlots) or GetContainerNumSlots
  if not f then return 0 end
  local ok, n = pcall(f, bag)
  return (ok and tonumber(safe(n))) or 0
end

-- { id, count } or nil for an empty slot
local function slotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local ok, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
    if not ok or type(info) ~= "table" then return nil end
    local id = tonumber(safe(info.itemID))
    if not id then return nil end
    return { id = id, count = tonumber(safe(info.stackCount)) or 1, locked = safe(info.isLocked) and true or false }
  end
  if GetContainerItemInfo then
    local ok, _, count, locked, _, _, _, link, _, _, id = pcall(GetContainerItemInfo, bag, slot)
    if not ok then return nil end
    id = tonumber(safe(id))
    link = safe(link)
    if not id and type(link) == "string" then id = tonumber(link:match("|Hitem:(%d+)")) end
    if not id then return nil end
    return { id = id, count = tonumber(safe(count)) or 1, locked = safe(locked) and true or false }
  end
end

-- The biggest stack of item in your bags: bag, slot, count
function FMG:FindStack(item)
  local bestBag, bestSlot, bestN
  for bag = 0, (NUM_BAG_SLOTS or 4) do
    for slot = 1, numSlots(bag) do
      local it = slotInfo(bag, slot)
      if it and it.id == item and not it.locked and (not bestN or it.count > bestN) then
        bestBag, bestSlot, bestN = bag, slot, it.count
      end
    end
  end
  return bestBag, bestSlot, bestN
end

-- Conjured item of a kind to hand over: your best rank, else the best rank in bags
local function tradeItem(kind)
  local st = FMG:Conjure(kind)
  if st.best and st.have > 0 then return st.best.item end
  local list = kind == "water" and FMG.WATER or FMG.FOOD
  for i = #list, 1, -1 do
    if FMG:BagCount(list[i].item) > 0 then return list[i].item end
  end
end

-- IN-GAME CHECK: on TRADE_SHOW after our button, put up to TRADE_EACH water
-- and food in the first trade slots (split a bigger stack, else pick it up).
-- Returns what it placed: { {item, n, tradeSlot}, ... }
function FMG:FillTrade()
  local placed, tslot = {}, 1
  local C = C_Container or {}
  local split = C.SplitContainerItem or SplitContainerItem
  local pickup = C.PickupContainerItem or PickupContainerItem
  for _, kind in ipairs({ "water", "food" }) do
    local item = tradeItem(kind)
    local bag, slot, n = nil, nil, nil
    if item then bag, slot, n = FMG:FindStack(item) end
    if bag then
      if ClearCursor then pcall(ClearCursor) end
      local give = math.min(n, FMG.TRADE_EACH)
      local ok, err
      if n > give and split then ok, err = pcall(split, bag, slot, give)
      else ok, err = pcall(pickup, bag, slot) end
      if ok then ok, err = pcall(ClickTradeButton, tslot) end
      if ok then
        placed[#placed + 1] = { item = item, n = give, tradeSlot = tslot }
        tslot = tslot + 1
      else
        FMG:Err("trade " .. kind, err)
      end
      if CursorHasItem and safe(CursorHasItem()) and ClearCursor then pcall(ClearCursor) end
    end
  end
  if #placed == 0 then FMG:Print("no conjured water or food in your bags to trade.") end
  return placed
end

---------------------------------------------------------------------------
-- Reagents: counts, restock plan, vendor
---------------------------------------------------------------------------

function FMG:ReagentLocked(r, level)
  return (level or FMG:Level()) < (r.level or 0)
end

function FMG:RestockOn(r, level)
  return FMG:GetSetting("restock" .. r.id) and not FMG:ReagentLocked(r, level)
end

function FMG:KeepFor(c, r)
  local v = c.keep[r.id]
  if v == nil then return r.keep or 0 end
  return v
end

function FMG:SetKeep(c, id, delta)
  local r = FMG.byReagent[id]
  if not r then return end
  local v = math.max(0, math.min(FMG.KEEP_MAX, FMG:KeepFor(c, r) + delta * FMG.KEEP_STEP))
  c.keep[id] = v
end

FMG.merchant = nil -- [itemID] = { index, price (copper each), qty, avail } while a vendor is open

function FMG:Price(id)
  local m = FMG.merchant and FMG.merchant[id]
  if m then return m.price, "vendor" end
  local p = FMG:DB().prices[id]
  if p then return p, "saved" end
end

-- c: a character table. count(id) -> how many in bags. level: player level.
-- Returns { restock = {rows}, counting = {rows}, buys = {{r, n}}, cost (nil if
-- a price is unknown) }. A row is { r, have, keep, short, locked }.
function FMG:ReagentPlan(c, count, level)
  level = level or c.level or 1
  local plan = { restock = {}, counting = {}, buys = {} }
  local cost, priced = 0, true
  for _, r in ipairs(FMG.REAGENTS) do
    local row = { r = r, have = count(r.id), locked = FMG:ReagentLocked(r, level) }
    if FMG:RestockOn(r, level) then
      row.keep = FMG:KeepFor(c, r)
      row.short = math.max(0, row.keep - row.have)
      plan.restock[#plan.restock + 1] = row
      if row.short > 0 then
        plan.buys[#plan.buys + 1] = { r = r, n = row.short }
        local price = FMG:Price(r.id)
        if price then cost = cost + price * row.short else priced = false end
      end
    else
      plan.counting[#plan.counting + 1] = row
    end
  end
  if #plan.buys > 0 and priced then plan.cost = cost end
  return plan
end

-- "At a reagent vendor it buys 7 Rune of Teleportation · 70s"
function FMG:PlanText(plan)
  if #plan.restock == 0 then return "Turn on Restock for a reagent in Options to keep a number of it." end
  if #plan.buys == 0 then return "Everything is at its Keep number." end
  local parts = {}
  for _, b in ipairs(plan.buys) do parts[#parts + 1] = ("%d %s"):format(b.n, FMG:ItemName(b.r.id, b.r.en)) end
  local s = "At a reagent vendor it buys " .. table.concat(parts, ", ")
  if plan.cost then s = s .. " \194\183 " .. FMG:Money(plan.cost) end
  return s
end

function FMG:LivePlan()
  return FMG:ReagentPlan(FMG:Char(), function(id) return FMG:BagCount(id) end, FMG:Level())
end

local function merchantItemID(i)
  if GetMerchantItemID then
    local ok, id = pcall(GetMerchantItemID, i)
    id = ok and tonumber(safe(id))
    if id then return id end
  end
  local link = GetMerchantItemLink and safe(GetMerchantItemLink(i))
  return type(link) == "string" and tonumber(link:match("|Hitem:(%d+)")) or nil
end

-- Reads the open vendor. Returns true if it sells any reagent.
function FMG:ScanMerchant()
  local list, any = {}, false
  local db = FMG:DB()
  local n = (GetMerchantNumItems and tonumber(safe(GetMerchantNumItems()))) or 0
  for i = 1, n do
    local id = merchantItemID(i)
    if id and FMG.byReagent[id] then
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
  FMG.merchant = any and list or nil
  return any
end

-- Does the open vendor sell a reagent you restock?
function FMG:VendorSellsRestocked()
  if not FMG.merchant then return false end
  for id in pairs(FMG.merchant) do
    local r = FMG.byReagent[id]
    if r and FMG:RestockOn(r) then return true end
  end
  return false
end

-- How many of each to buy (only what this vendor sells)
function FMG:BuyList(plan)
  local out, cost = {}, 0
  for _, b in ipairs(plan.buys) do
    local v = FMG.merchant and FMG.merchant[b.r.id]
    if v then
      local n = b.n
      if v.avail and v.avail >= 0 then n = math.min(n, v.avail * v.qty) end
      if n > 0 then
        out[#out + 1] = { id = b.r.id, n = n, v = v }
        cost = cost + n * v.price
      end
    end
  end
  return out, cost
end

FMG.busyUntil = 0

-- Buys the shortfall: one call per bundle for items sold in bundles, else
-- chunks of the item's stack size. Returns the calls made (for tests).
function FMG:BuyReagents()
  if InCombatLockdown() then FMG:Print("buying waits until the fight is over."); return end
  if not FMG.merchant then FMG:Print("talk to a reagent vendor first."); return end
  local list, cost = FMG:BuyList(FMG:LivePlan())
  if #list == 0 then return end
  local money = tonumber(safe(GetMoney())) or 0
  if cost > money then FMG:Print(("you need %s for the reagents."):format(FMG:Money(cost))); return end
  local calls = {}
  for _, b in ipairs(list) do
    local v = b.v
    if v.qty > 1 then
      for _ = 1, math.ceil(b.n / v.qty) do
        pcall(BuyMerchantItem, v.index); calls[#calls + 1] = 1
      end
    else
      local maxStack = (GetMerchantItemMaxStack and safe(GetMerchantItemMaxStack(v.index))) or 10
      maxStack = math.max(1, tonumber(maxStack) or 10)
      local left = b.n
      while left > 0 do
        local n = math.min(left, maxStack)
        local ok, err = pcall(BuyMerchantItem, v.index, n)
        if not ok then FMG:Err("buy", err); break end
        calls[#calls + 1] = n
        left = left - n
      end
    end
    FMG:Debug("bought", b.n, FMG:ItemName(b.id))
  end
  FMG.busyUntil = GetTime() + 3 -- until the bags catch up
  return calls
end

---------------------------------------------------------------------------
-- Alerts: Forever Metrics feed when it's there and on, else one chat line
---------------------------------------------------------------------------

-- Returns "feed" or "chat" (handy for testing)
function FMG:Notify(text)
  if FMG:GetSetting("feedAlerts") then
    local FM = _G.ForeverMetrics
    if type(FM) == "table" and type(FM.OnNewEntry) == "function" and type(FM.GetSetting) == "function" then
      local ok, on = pcall(FM.GetSetting, FM, "feed")
      if ok and on then
        local ok2 = pcall(FM.OnNewEntry, FM, { t = time(), k = "mage", x = text })
        if ok2 then return "feed" end
      end
    end
  end
  print(FMG.PREFIX .. " " .. text)
  return "chat"
end

-- Low water / food / runes: once on the way down, again only after it's
-- been back up. seed = true sets the state without alerting (login).
FMG.lowSent = {}
function FMG:CheckAlerts(seed)
  local checks = {}
  local limit = FMG:GetSetting("lowWater") or 0
  if limit > 0 then
    for _, kind in ipairs({ "water", "food" }) do
      local st = FMG:Conjure(kind)
      if st.best then
        checks[#checks + 1] = { key = kind, n = st.have, low = st.have < limit, item = st.best.item, en = st.best.en }
      end
    end
  end
  if FMG:Level() >= 20 then
    local n = FMG:BagCount(FMG.RUNE_TELEPORT)
    checks[#checks + 1] = { key = "rune", n = n, low = n < FMG.RUNE_LOW, item = FMG.RUNE_TELEPORT, en = "Rune of Teleportation" }
  end
  local sent = {}
  for _, ch in ipairs(checks) do
    if ch.low and not FMG.lowSent[ch.key] then
      FMG.lowSent[ch.key] = true
      if not seed then
        local icon = ("|T%s:0|t "):format(FMG:ItemIcon(ch.item))
        FMG:Notify(("%s%s is low: %d left."):format(icon, FMG:ItemName(ch.item, ch.en), ch.n))
        sent[#sent + 1] = ch.key
      end
    elseif not ch.low then
      FMG.lowSent[ch.key] = nil
    end
  end
  return sent
end

---------------------------------------------------------------------------
-- Duo glow: a party member (or your Forever Metrics duo partner) asking for
-- water, food or a port lights up the matching buttons for 30 seconds.
---------------------------------------------------------------------------

FMG.glowUntil = { conjure = 0, travel = 0 }

local WATER_WORDS = { "water", "food", "drink", "drinks", "waters", "foods" }
local PORT_WORDS = { "port", "ports", "portal", "portals", "teleport", "tele" }

-- English-only: returns wantsConjure, wantsTravel
function FMG.Keywords(text)
  text = safe(text)
  if type(text) ~= "string" then return false, false end
  text = " " .. text:lower():gsub("[^%a]", " ") .. " "
  local function any(list)
    for _, w in ipairs(list) do
      if text:find(" " .. w .. " ", 1, true) then return true end
    end
    return false
  end
  return any(WATER_WORDS), any(PORT_WORDS)
end

local function shortName(n)
  return type(n) == "string" and (n:match("^([^-]+)") or n) or nil
end

-- Is this sender someone whose asks we glow for?
function FMG:IsDuoSender(sender, event)
  sender = shortName(safe(sender))
  if not sender or sender == "" then return false end
  local me = shortName(safe(UnitName("player")))
  if sender == me then return false end
  if event == "CHAT_MSG_PARTY" or event == "CHAT_MSG_PARTY_LEADER" then return true end
  for i = 1, 4 do
    local n = shortName(safe(UnitName("party" .. i)))
    if n and n == sender then return true end
  end
  local FM = _G.ForeverMetrics
  local Duo = type(FM) == "table" and FM.Duo
  if type(Duo) == "table" and type(Duo.IsPartnerChar) == "function" then
    local ok, yes = pcall(Duo.IsPartnerChar, Duo, sender)
    if ok and yes then return true end
  end
  return false
end

function FMG:Glow(kind)
  FMG.glowUntil[kind] = GetTime() + FMG.GLOW_SECONDS
  FMG:Changed()
  C_Timer.After(FMG.GLOW_SECONDS + 0.1, function() FMG:Changed() end)
end

function FMG:Glowing(kind)
  return GetTime() < (FMG.glowUntil[kind] or 0)
end

-- Returns which glows it started (for tests)
function FMG:OnChat(event, text, sender)
  if not FMG:GetSetting("duoGlow") then return end
  local water, port = FMG.Keywords(text)
  if not water and not port then return end
  if not FMG:IsDuoSender(sender, event) then return end
  if water then FMG:Glow("conjure") end
  if port then FMG:Glow("travel") end
  return water, port
end

---------------------------------------------------------------------------
-- Change notification: redraw the panel and travel popup (throttled)
---------------------------------------------------------------------------

local queued = false
function FMG:Changed()
  if queued then return end
  queued = true
  C_Timer.After(0.2, function()
    queued = false
    if FMG.Panel then FMG:Try("panel update", FMG.Panel.Refresh, FMG.Panel) end
    if FMG.Travel then FMG:Try("travel update", FMG.Travel.Update, FMG.Travel) end
    if FMG.Bar then FMG:Try("bar update", FMG.Bar.Update, FMG.Bar) end
  end)
end

function FMG:ToggleTravel()
  if not FMG.ready or not FMG.Travel then return end
  FMG.Travel:Toggle()
end

function FMG:TogglePanel()
  if not FMG.ready or not FMG.Panel then return end
  FMG.Panel:Toggle()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local H = {}

local function onLogin()
  local db = FMG:DB()
  local _, class = UnitClass("player")
  class = safe(class)
  local key = FMG:CharKey()
  if db.chars[key] then db.chars[key].class = class or db.chars[key].class end
  if class ~= "MAGE" then return false end
  FMG.me = key
  local c = FMG:Char()
  c.class = "MAGE"
  c.level = tonumber(safe(UnitLevel("player"))) or c.level
  c.seen = time()
  return true
end

function H.PLAYER_LOGIN()
  if not onLogin() then
    ev:UnregisterAllEvents()
    return
  end
  FMG.ready = true
  FMG:RegisterSlash()
  if FMG.Travel then FMG:Try("travel build", FMG.Travel.Build, FMG.Travel) end
  if FMG.Bar then FMG:Try("bar build", FMG.Bar.Build, FMG.Bar) end
  if FMG.Blast then FMG:Try("blast build", FMG.Blast.Build, FMG.Blast) end
  FMG:CheckAlerts(true)
  -- Item names can come in late on a fresh login
  C_Timer.After(5, function() FMG:Changed() end)
  FMG:Changed()
end

function H.BAG_UPDATE_DELAYED()
  FMG.busyUntil = 0
  FMG:CheckAlerts()
  -- The top-up button's spell follows the bags right away (out of combat)
  if FMG.Panel then FMG:Try("panel secure", FMG.Panel.ApplySecure, FMG.Panel) end
  FMG:Changed()
end
function H.PLAYER_LEVEL_UP(level)
  FMG:Char().level = tonumber(safe(level)) or tonumber(safe(UnitLevel("player")))
  FMG:Changed()
end
function H.SPELLS_CHANGED()
  if FMG.Panel then FMG:Try("panel secure", FMG.Panel.ApplySecure, FMG.Panel) end
  if FMG.Travel then FMG:Try("travel secure", FMG.Travel.ApplySecure, FMG.Travel) end
  FMG:Changed()
end
H.LEARNED_SPELL_IN_TAB = H.SPELLS_CHANGED
function H.PLAYER_TARGET_CHANGED() FMG:Changed() end
function H.BAG_UPDATE_COOLDOWN() FMG:Changed() end -- mana gem cooldown on the bar
function H.GET_ITEM_INFO_RECEIVED(id)
  id = safe(id)
  if id and (FMG.byReagent[id] or FMG.byConjured[id]) then FMG:Changed() end
end

function H.PLAYER_REGEN_DISABLED()
  if FMG.Panel then FMG:Try("combat", FMG.Panel.EnterCombat, FMG.Panel) end
  if FMG.Bar then FMG:Try("combat", FMG.Bar.EnterCombat, FMG.Bar) end
end
function H.PLAYER_REGEN_ENABLED()
  if FMG.Panel then FMG:Try("after combat", FMG.Panel.AfterCombat, FMG.Panel) end
  if FMG.Travel then FMG:Try("after combat", FMG.Travel.AfterCombat, FMG.Travel) end
  if FMG.Bar then FMG:Try("after combat", FMG.Bar.AfterCombat, FMG.Bar) end
end

function H.MERCHANT_SHOW()
  FMG:ScanMerchant()
  if FMG:GetSetting("autoOpen") and FMG:VendorSellsRestocked() and FMG.Panel and not InCombatLockdown() then
    FMG.Panel:OpenAtVendor()
  end
  FMG:Changed()
end
function H.MERCHANT_UPDATE() if FMG.merchant then FMG:ScanMerchant(); FMG:Changed() end end
function H.MERCHANT_CLOSED()
  FMG.merchant = nil
  if FMG.Panel then FMG.Panel:CloseFromVendor() end
  FMG:Changed()
end

function H.TRADE_SHOW()
  if GetTime() > FMG.tradeUntil then return end
  FMG.tradeUntil = 0
  -- Give the trade window a moment to be ready for items
  C_Timer.After(0.2, function() FMG:Try("fill trade", FMG.FillTrade, FMG) end)
end
function H.TRADE_CLOSED() FMG.tradeUntil = 0 end

local function chat(event)
  return function(text, sender) FMG:OnChat(event, text, sender) end
end
H.CHAT_MSG_PARTY = chat("CHAT_MSG_PARTY")
H.CHAT_MSG_PARTY_LEADER = chat("CHAT_MSG_PARTY_LEADER")
H.CHAT_MSG_WHISPER = chat("CHAT_MSG_WHISPER")

ev:SetScript("OnEvent", function(_, event, ...)
  if event ~= "PLAYER_LOGIN" and not FMG.ready then return end
  local fn = H[event]
  if not fn then return end
  local ok, err = pcall(fn, ...)
  if not ok then FMG:Err(event, err) end
end)

for event in pairs(H) do
  pcall(ev.RegisterEvent, ev, event)
end

---------------------------------------------------------------------------
-- Slash commands (mages only)
---------------------------------------------------------------------------

local HELP = {
  "/fmage  open or close the Mage Kit window",
  "/fmage travel  open or close the travel popup",
  "/fmage move  drag the mage bar (or use Edit Mode); /fmage move again to lock",
  "/fmage move travel  drag the travel popup instead",
  "/fmage reset  put the bar, travel popup and minimap button back",
  "/fmage options  Options",
  "/fmage debug  print errors in chat",
}

function FMG:RegisterSlash()
  SLASH_FOREVERMAGE1 = "/fmage"
  SLASH_FOREVERMAGE2 = "/forevermage"
  SlashCmdList.FOREVERMAGE = function(arg)
    arg = (arg or ""):lower()
    local cmd = arg:match("^(%S*)")
    local db = FMG:DB()
    if cmd == "" then
      if FMG.Panel then FMG.Panel:Toggle() end
    elseif cmd == "travel" or cmd == "port" then
      FMG:ToggleTravel()
    elseif cmd == "move" then
      if arg:find("travel", 1, true) then
        if FMG.Travel then FMG.Travel:ToggleMove() end
      elseif FMG.Bar then FMG.Bar:ToggleMove() end
    elseif cmd == "reset" then
      db.point = { unpack(FMG.DEFAULTS.point) }
      db.barPoint = { unpack(FMG.DEFAULTS.barPoint) }
      db.minimapAngle = FMG.DEFAULTS.minimapAngle
      if FMG.Travel then FMG.Travel:ApplyPosition() end
      if FMG.Bar then FMG.Bar:ApplyPosition() end
      FMG:Print("bar, travel popup and minimap button reset.")
    elseif cmd == "options" or cmd == "config" or cmd == "settings" then
      if FMG.Panel then FMG.Panel:Open("options") end
    elseif cmd == "debug" then
      FMG.debug = not FMG.debug
      FMG:Print("debug:", FMG.debug and "on" or "off")
    else
      FMG:Print("commands:")
      for _, line in ipairs(HELP) do print("  " .. line) end
    end
  end
end
