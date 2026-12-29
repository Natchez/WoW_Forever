-- Forever First Aid: what the button should do
-- Who it's for (your friendly target, else you), what's wrong with them
-- (poison, bleed, disease), the best item you carry for that or your best
-- bandage, and the macro the button runs. Button.lua draws the button and
-- the menu. Works on every class.
--
-- Forever notes (see ForeverMetrics for the history):
--   * Everything read from the game goes through safe() (secret values).
--   * Never register COMBAT_LOG_EVENT_UNFILTERED.
--   * Events are registered with pcall and handlers run inside pcall; errors
--     go to ForeverFirstAidDB.errors and print only with /faid debug.
--   * The button is a SecureActionButton: its macro only changes out of
--     combat. The macro has a fixed Alt clause for anti-venom so poison can
--     still be cured in a fight.

local ADDON, ns = ...
local FAID = ns.FAID

FAID.PREFIX = "|cffe8c27aForever First Aid:|r"
FAID.debug = false
_G.ForeverFirstAid = FAID

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
FAID.safe = safe

function FAID:Print(...) print(FAID.PREFIX, ...) end

function FAID:Err(where, err)
  pcall(function()
    local db = ForeverFirstAidDB
    if type(db) ~= "table" then return end
    db.errors = db.errors or {}
    local list = db.errors
    err = tostring(err):sub(1, 400)
    for i = #list, math.max(1, #list - 20), -1 do
      local o = list[i]
      if o.where == where and o.err == err then o.n, o.last = (o.n or 1) + 1, time(); return end
    end
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    list[#list + 1] = { t = time(), where = tostring(where), err = err, v = meta and meta(ADDON, "Version"), n = 1 }
    while #list > 40 do table.remove(list, 1) end
  end)
  if FAID.debug then print("|cffff5555Forever First Aid error|r", where, err) end
end

function FAID:Try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then FAID:Err(label, err) end
  return ok
end

---------------------------------------------------------------------------
-- Saved data: ForeverFirstAidDB = { point, scale, hideEmpty, errors,
--   chars["Name-Realm"] = { prefer = bandage item id or nil } }
---------------------------------------------------------------------------

FAID.DEFAULT_POINT = { "CENTER", "UIParent", "CENTER", 220, -230 }

function FAID:DB()
  ForeverFirstAidDB = ForeverFirstAidDB or {}
  local db = ForeverFirstAidDB
  db.point = db.point or { unpack(FAID.DEFAULT_POINT) }
  db.scale = db.scale or 1
  db.chars = db.chars or {}
  return db
end

function FAID:Char()
  local key = (safe(UnitName("player")) or "?") .. "-" .. (safe(GetRealmName and GetRealmName()) or "?")
  local db = FAID:DB()
  db.chars[key] = db.chars[key] or {}
  return db.chars[key]
end

---------------------------------------------------------------------------
-- Items
---------------------------------------------------------------------------

function FAID.Count(id)
  local f = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not f then return 0 end
  local ok, n = pcall(f, id)
  return (ok and tonumber(safe(n))) or 0
end

-- Can you use it (First Aid skill high enough)? true when the game won't say
function FAID.Usable(id)
  local f = (C_Item and C_Item.IsUsableItem) or IsUsableItem
  if not f then return true end
  local ok, usable, noMana = pcall(f, id)
  if not ok then return true end
  usable = safe(usable)
  if usable == nil then return true end
  return usable and true or false
end

function FAID.ItemName(e)
  local f = (C_Item and C_Item.GetItemNameByID) or (GetItemInfo and function(id) return (GetItemInfo(id)) end)
  local n = f and safe(f(e.item))
  return n or e.en
end

function FAID.ItemIcon(id)
  local f = (C_Item and C_Item.GetItemIconByID) or GetItemIcon
  local ok, i = pcall(f or function() end, id)
  return (ok and safe(i)) or 134400
end

-- Best bandage you carry and can use (your preferred one if you picked one)
function FAID:BestBandage(count, usable)
  count, usable = count or FAID.Count, usable or FAID.Usable
  local pref = FAID:Char().prefer
  if pref and count(pref) > 0 and usable(pref) then
    for _, b in ipairs(FAID.BANDAGES) do if b.item == pref then return b end end
  end
  for i = #FAID.BANDAGES, 1, -1 do
    local b = FAID.BANDAGES[i]
    if count(b.item) > 0 and usable(b.item) then return b end
  end
end

-- Cure for a kind: the weakest one you carry that reaches `level`, else the
-- strongest you carry
function FAID:BestCure(kind, level, count)
  count = count or FAID.Count
  local have
  for _, c in ipairs(FAID.CURES[kind] or {}) do
    if count(c.item) > 0 then
      if c.cap >= (level or 0) then return c end
      have = c
    end
  end
  return have
end

---------------------------------------------------------------------------
-- Who, and what's wrong
---------------------------------------------------------------------------

local function friendlyTarget()
  if not safe(UnitExists("target")) then return false end
  if safe(UnitIsUnit("target", "player")) then return false end
  if not safe(UnitIsFriend("player", "target")) then return false end
  if safe(UnitIsDeadOrGhost("target")) then return false end
  return true
end
FAID.FriendlyTarget = friendlyTarget

function FAID.IsBleed(name)
  if type(name) ~= "string" then return false end
  local low = name:lower()
  for _, w in ipairs(FAID.BLEED_WORDS) do
    if low:find("%f[%a]" .. w) then return true end
  end
  return false
end

-- Debuffs on a unit: { poison = true, bleed = true, disease = true },
-- plus recentlyBandaged = seconds left
function FAID:Afflictions(unit)
  local out = {}
  for i = 1, 40 do
    local name, kind, spell, expires
    if C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
      local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
      if not ok or type(a) ~= "table" then break end
      name, kind, spell, expires = safe(a.name), safe(a.dispelName), safe(a.spellId), safe(a.expirationTime)
    elseif UnitDebuff then
      local ok, n, _, _, k, _, exp, _, _, _, sid = pcall(UnitDebuff, unit, i)
      if not ok or not n then break end
      name, kind, spell, expires = safe(n), safe(k), safe(sid), safe(exp)
    else
      break
    end
    if spell == FAID.RECENTLY_BANDAGED or name == "Recently Bandaged" then
      out.recentlyBandaged = expires and math.max(0, expires - GetTime()) or 60
    elseif kind == "Poison" then out.poison = name or true
    elseif kind == "Disease" then out.disease = name or true
    elseif kind == "Bleed" or FAID.IsBleed(name) then out.bleed = name or true
    end
  end
  return out
end

---------------------------------------------------------------------------
-- The plan: what left-click does and what the button shows
--   { unit = "target"|"player", who = name, main = item entry, kind = nil |
--     "poison" | "bleed" | "disease", bandage, antivenom, afflicted,
--     blocked = kind that needs an out-of-combat item, recentlyBandaged }
---------------------------------------------------------------------------

function FAID:Plan(combat)
  if combat == nil then combat = InCombatLockdown() end
  local plan = {}
  local candidates = {}
  if friendlyTarget() then candidates[#candidates + 1] = "target" end
  candidates[#candidates + 1] = "player"
  plan.bandage = FAID:BestBandage()
  local lvl = tonumber(safe(UnitLevel("player"))) or 1
  plan.antivenom = FAID:BestCure("poison", lvl)
  for _, unit in ipairs(candidates) do
    local aff = FAID:Afflictions(unit)
    if unit == candidates[1] then plan.afflicted, plan.unit, plan.recentlyBandaged = aff, unit, aff.recentlyBandaged end
    for _, kind in ipairs(FAID.KINDS) do
      if aff[kind] then
        local ulvl = tonumber(safe(UnitLevel(unit))) or lvl
        local cure = FAID:BestCure(kind, ulvl)
        if cure and cure.noCombat and combat then
          plan.blocked = plan.blocked or kind
        elseif cure then
          plan.main, plan.kind, plan.unit, plan.afflicted = cure, kind, unit, aff
          plan.recentlyBandaged = aff.recentlyBandaged
          break
        else
          plan.missing = plan.missing or kind
        end
      end
    end
    if plan.main then break end
  end
  if not plan.main then plan.main = plan.bandage end
  plan.who = safe(UnitName(plan.unit or "player")) or "you"
  return plan
end

-- One /use with clauses: Shift = bandage, Alt = anti-venom (both on your
-- friendly target, else you), Ctrl = on yourself, plain = the plan's item.
local function clause(prefix, item, unit)
  local t = "item:" .. item
  if unit == "player" then
    return ("[%s@player] %s"):format(prefix, t)
  end
  return ("[%smod:ctrl,@player][%s@target,help,nodead][%s@player] %s"):format(prefix, prefix, prefix, t)
end

function FAID:Macro(plan)
  plan = plan or FAID:Plan()
  local parts = {}
  if plan.bandage then parts[#parts + 1] = clause("mod:shift,", plan.bandage.item) end
  if plan.antivenom then parts[#parts + 1] = clause("mod:alt,", plan.antivenom.item) end
  if plan.main then parts[#parts + 1] = clause("", plan.main.item, plan.kind and plan.unit or nil) end
  if #parts == 0 then return nil end
  return "/use " .. table.concat(parts, "; ")
end

-- Macro for one menu row: that item, on your friendly target else you
function FAID.RowMacro(item)
  return "/use " .. clause("", item)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local H = {}
FAID.H = H

local function dirty() if FAID.Button then FAID.Button:Dirty() end end

function H.PLAYER_LOGIN()
  FAID:DB(); FAID:Char()
  FAID.Button:Build()
  FAID:RegisterSlash()
end
H.BAG_UPDATE_DELAYED = dirty
H.BAG_UPDATE_COOLDOWN = dirty
H.PLAYER_TARGET_CHANGED = dirty
H.SKILL_LINES_CHANGED = dirty
H.PLAYER_LEVEL_UP = dirty
function H.UNIT_AURA(unit)
  unit = safe(unit)
  if unit == "player" or unit == "target" then dirty() end
end
function H.PLAYER_REGEN_DISABLED() if FAID.Button then FAID.Button:EnterCombat() end end
function H.PLAYER_REGEN_ENABLED() dirty() end

for ev in pairs(H) do pcall(frame.RegisterEvent, frame, ev) end
frame:SetScript("OnEvent", function(_, ev, ...)
  local fn = H[ev]
  if fn then FAID:Try(ev, fn, ...) end
end)

---------------------------------------------------------------------------
-- /faid
---------------------------------------------------------------------------

function FAID:RegisterSlash()
  SLASH_FOREVERFIRSTAID1 = "/faid"
  SLASH_FOREVERFIRSTAID2 = "/firstaid"
  SlashCmdList.FOREVERFIRSTAID = function(arg)
    arg = (arg or ""):lower()
    local cmd, val = arg:match("^(%S*)%s*(.-)$")
    local db = FAID:DB()
    if cmd == "move" then
      FAID.Button:ToggleMove()
    elseif cmd == "reset" then
      db.point = { unpack(FAID.DEFAULT_POINT) }; db.scale = 1
      FAID.Button:ApplyPosition()
      FAID:Print("moved back and size reset.")
    elseif cmd == "scale" and tonumber(val) then
      db.scale = math.max(0.5, math.min(2, tonumber(val)))
      FAID.Button:ApplyPosition()
      FAID:Print("size", db.scale)
    elseif cmd == "hide" then
      db.hideEmpty = not db.hideEmpty
      FAID:Print(db.hideEmpty and "the button hides when you carry nothing for it." or "the button always shows.")
      dirty()
    elseif cmd == "best" then
      FAID:Char().prefer = nil
      FAID:Print("back to your best bandage.")
      dirty()
    elseif cmd == "debug" then
      FAID.debug = not FAID.debug
      FAID:Print("debug:", FAID.debug and "on" or "off")
      if FAID.debug then
        local p = FAID:Plan()
        FAID:Print("plan:", p.main and p.main.en or "nothing", "on", p.who, p.kind or "", p.blocked and ("(" .. p.blocked .. " waits for combat to end)") or "")
      end
    else
      FAID:Print("left-click: the best fix (cure, else bandage). Shift: bandage. Alt: anti-venom (works in combat). Ctrl: on yourself. Right-click: menu.")
      print("  /faid move | reset | scale 1.2 | hide (when empty) | best (forget your preferred bandage) | debug")
    end
  end
end
