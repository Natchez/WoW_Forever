-- Forever Totems: core
-- Settings, saved data, which totems you know, your totem sets, totem
-- timers, events and /ftotem. Keys.lua does the key bindings, Layouts.lua
-- draws the three layouts (bar, ring, totem pole), Options.lua the window.
--
-- Only runs for shamans. Other characters load the files and stop at login.
--
-- Forever notes (see ForeverMetrics for the history):
--   * Some API returns are "secret values": everything read from the game
--     goes through safe() first.
--   * Never register COMBAT_LOG_EVENT_UNFILTERED (blocked-action popup).
--   * Events are registered with pcall and handlers run inside pcall; errors
--     are saved to ForeverTotemsDB.errors and print only with /ftotem debug.
--   * Buttons that cast are SecureActionButtons. Their spells only change out
--     of combat; changes asked for in combat wait for the fight to end.

local ADDON, ns = ...
local FTO = ns.FTO

FTO.PREFIX = "|cff4aa8eeForever Totems:|r"
FTO.debug = false
_G.ForeverTotems = FTO

---------------------------------------------------------------------------
-- Settings. Options.lua builds the window from this table: `choices` rows
-- cycle, the rest are checkboxes.
---------------------------------------------------------------------------

FTO.SETTINGS = {
  { key = "layout", label = "Layout", default = "bar",
    choices = { { "bar", "Bar" }, { "ring", "Ring" }, { "pole", "Totem pole" } } },
  { key = "scale", label = "Size", default = 1,
    choices = { { 0.8, "Small" }, { 1, "Normal" }, { 1.2, "Large" }, { 1.4, "Larger" } } },
  { key = "timers", label = "Show time left on totems that are down", default = true },
  { key = "flash", label = "Flash when a totem dies or runs out in combat", default = true },
  { key = "hotkeys", label = "Show hotkeys on the buttons", default = true },
  { key = "unlearned", label = "Show totems you haven't learned yet (grey)", default = true },
  { key = "hideBlizzBar", label = "Hide Blizzard's totem bar", hint = "The game's own totem bar. Turn this off to get it back.", default = false },
  { key = "hideBlizzTimers", label = "Hide Blizzard's totem timers by your portrait", default = false },
  { key = "minimap", label = "Show the minimap button", hint = "Left-click: these options. You can also Shift-click the panel around the totems.", default = true },
  { key = "barOpen", label = "Bar: keep every totem showing", hint = "Off: the arrow button opens and closes them.", default = false },
  { key = "ringOpen", label = "Ring: keep the ring open", hint = "Off: the middle button opens and closes it.", default = false },
}
FTO.bySetting = {}
for _, s in ipairs(FTO.SETTINGS) do FTO.bySetting[s.key] = s end

FTO.DEFAULTS = {
  point = { "CENTER", "UIParent", "CENTER", 0, -230 },
}

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
FTO.safe = safe

function FTO:Print(...) print(FTO.PREFIX, ...) end

local function saveError(where, ...)
  pcall(function(...)
    local parts = {}
    for i = 1, select("#", ...) do
      local v = select(i, ...)
      if issecretvalue and issecretvalue(v) then v = "<secret>" end
      parts[#parts + 1] = tostring(v)
    end
    local err = table.concat(parts, " "):sub(1, 400)
    local db = ForeverTotemsDB
    if type(db) ~= "table" then return end
    db.errors = db.errors or {}
    local list = db.errors
    for i = #list, math.max(1, #list - 20), -1 do
      local o = list[i]
      if o.where == where and o.err == err then o.n, o.last = (o.n or 1) + 1, time(); return end
    end
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    list[#list + 1] = { t = time(), where = tostring(where), err = err, v = meta and meta(ADDON, "Version"), n = 1 }
    while #list > 40 do table.remove(list, 1) end
  end, ...)
end

function FTO:Err(where, ...)
  saveError(where, ...)
  if FTO.debug then print("|cffff5555Forever Totems error|r", where, ...) end
end

function FTO:Try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then FTO:Err(label, err) end
  return ok
end

---------------------------------------------------------------------------
-- Saved data: ForeverTotemsDB (account-wide)
--   settings {key = value}   point  where the totems sit   errors
--   chars["Name-Realm"] = { sets = { Solo = {earth = "Searing Totem"...} },
--                           active = "Solo" }
---------------------------------------------------------------------------

function FTO:DB()
  ForeverTotemsDB = ForeverTotemsDB or {}
  local db = ForeverTotemsDB
  if not db.point then db.point = { unpack(FTO.DEFAULTS.point) } end
  db.settings = db.settings or {}
  db.chars = db.chars or {}
  return db
end

function FTO:CharKey()
  local name = safe(UnitName("player")) or "?"
  local realm = safe(GetRealmName and GetRealmName()) or "?"
  return name .. "-" .. realm
end

function FTO:Char()
  local db = FTO:DB()
  local key = FTO:CharKey()
  local c = db.chars[key] or {}
  db.chars[key] = c
  c.sets = c.sets or {}
  c.active = c.active or FTO.SET_NAMES[1]
  return c
end

local listeners = {}
function FTO:GetSetting(key)
  local v = FTO:DB().settings[key]
  if v == nil and FTO.bySetting[key] then v = FTO.bySetting[key].default end
  return v
end
function FTO:SetSetting(key, value)
  FTO:DB().settings[key] = value
  for _, fn in ipairs(listeners[key] or {}) do FTO:Try("setting " .. key, fn, value) end
end
function FTO:OnSetting(key, fn)
  listeners[key] = listeners[key] or {}
  table.insert(listeners[key], fn)
end

---------------------------------------------------------------------------
-- Spells
---------------------------------------------------------------------------

local function isKnown(id)
  for _, f in ipairs({ IsPlayerSpell, IsSpellKnown }) do
    if f then
      local ok, r = pcall(f, id)
      if ok and safe(r) then return true end
    end
  end
  return false
end

-- Highest rank you know of a totem (or tool), or nil
function FTO:Known(t)
  if not t then return nil end
  for i = #t.ranks, 1, -1 do
    if isKnown(t.ranks[i]) then return t.ranks[i] end
  end
  return nil
end

function FTO:SpellName(t)
  local id = FTO:Known(t) or t.ranks[1]
  local n
  if C_Spell and C_Spell.GetSpellName then
    local ok, r = pcall(C_Spell.GetSpellName, id); n = ok and safe(r)
  end
  if not n and GetSpellInfo then
    local ok, r = pcall(GetSpellInfo, id); n = ok and safe(r)
  end
  return n or t.name
end

function FTO:SpellIcon(t)
  local id = FTO:Known(t) or t.ranks[1]
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, r = pcall(C_Spell.GetSpellTexture, id)
    if ok and safe(r) then return safe(r) end
  end
  if GetSpellTexture then
    local ok, r = pcall(GetSpellTexture, id)
    if ok and safe(r) then return safe(r) end
  end
  return 136232
end

-- Spell cooldown: start, duration (0, 0 when ready or unknown)
function FTO:Cooldown(t)
  local id = FTO:Known(t)
  if not id then return 0, 0 end
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, info = pcall(C_Spell.GetSpellCooldown, id)
    if ok and type(info) == "table" then
      return tonumber(safe(info.startTime)) or 0, tonumber(safe(info.duration)) or 0
    end
  end
  if GetSpellCooldown then
    local ok, s, d = pcall(GetSpellCooldown, id)
    if ok then return tonumber(safe(s)) or 0, tonumber(safe(d)) or 0 end
  end
  return 0, 0
end

-- Every totem of an element, in Data.lua order:
-- { t, known = rank id or nil }. Unlearned ones only with the setting on.
function FTO:Totems(el, withUnlearned)
  local out = {}
  for _, t in ipairs(FTO.TOTEMS) do
    if t.el == el then
      local k = FTO:Known(t)
      if k or (withUnlearned and not t.talent) then out[#out + 1] = { t = t, known = k } end
    end
  end
  return out
end

function FTO:Level() return tonumber(safe(UnitLevel("player"))) or 1 end

---------------------------------------------------------------------------
-- Sets: one totem per element, several named sets per character
---------------------------------------------------------------------------

function FTO:Set(name)
  local c = FTO:Char()
  name = name or c.active
  local s = c.sets[name] or {}
  c.sets[name] = s
  return s
end

-- The set totem of an element: what you picked if you still know it, else
-- the first default you know, else the first totem you know there.
function FTO:SetTotem(el, name)
  local s = FTO:Set(name)
  local t = FTO.byName[s[el] or ""]
  if t and FTO:Known(t) then return t end
  for _, n in ipairs(FTO.DEFAULT_SET[el] or {}) do
    local d = FTO.byName[n]
    if d and FTO:Known(d) then return d end
  end
  local list = FTO:Totems(el)
  return list[1] and list[1].t or nil
end

function FTO:PickSetTotem(t)
  if not t then return end
  FTO:Set()[t.el] = t.name
  FTO:Changed()
end

-- Cycle an element's set totem through the ones you know (mouse wheel on
-- the totem pole)
function FTO:CycleSetTotem(el, dir)
  local list = FTO:Totems(el)
  if #list == 0 then return end
  local cur = FTO:SetTotem(el)
  local idx = 1
  for i, e in ipairs(list) do if e.t == cur then idx = i end end
  idx = ((idx - 1 + (dir or 1)) % #list) + 1
  FTO:PickSetTotem(list[idx].t)
end

function FTO:UseSet(name)
  for _, n in ipairs(FTO.SET_NAMES) do
    if n:lower() == tostring(name):lower() then
      FTO:Char().active = n
      FTO:Changed()
      return n
    end
  end
end

-- "/castsequence reset=10 Earth, Fire, Water, Air": one press per totem
function FTO:DropMacro()
  local names = {}
  for _, e in ipairs(FTO.ELEMENTS) do
    local t = FTO:SetTotem(e.key)
    if t then names[#names + 1] = FTO:SpellName(t) end
  end
  if #names == 0 then return nil end
  return "/castsequence reset=10 " .. table.concat(names, ", ")
end

---------------------------------------------------------------------------
-- Totems that are down: GetTotemInfo per element
---------------------------------------------------------------------------

-- { name, start, duration, left, icon } or nil
function FTO:Active(el)
  local e = FTO.byElement[el]
  if not e or not GetTotemInfo then return nil end
  local ok, have, name, start, dur, icon = pcall(GetTotemInfo, e.slot)
  if not ok or not safe(have) then return nil end
  name, start, dur = safe(name), tonumber(safe(start)), tonumber(safe(dur))
  if not name or name == "" then return nil end
  local left = (start and dur and dur > 0) and math.max(0, start + dur - GetTime()) or nil
  return { name = name, start = start, duration = dur, left = left, icon = safe(icon) }
end

-- Is this totem the one that's down for its element?
function FTO:IsDown(t)
  local a = FTO:Active(t.el)
  if not a then return nil end
  local n = FTO:SpellName(t)
  if a.name:find(n, 1, true) or a.name:find(t.short, 1, true) then return a end
  return nil
end

function FTO.Clock(sec)
  if not sec then return "" end
  if sec >= 60 then return ("%d:%02d"):format(math.floor(sec / 60), math.floor(sec % 60)) end
  return ("%d"):format(math.ceil(sec))
end

---------------------------------------------------------------------------
-- Change notification: one place every view listens to
---------------------------------------------------------------------------

local changed = {}
function FTO:OnChanged(fn) table.insert(changed, fn) end
function FTO:Changed()
  for _, fn in ipairs(changed) do FTO:Try("changed", fn) end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local H = {}
FTO.H = H

local wasDown = {}
local function totemsChanged()
  local combat = InCombatLockdown()
  for _, e in ipairs(FTO.ELEMENTS) do
    local a = FTO:Active(e.key)
    if wasDown[e.key] and not a and combat and FTO:GetSetting("flash") and not FTO.recalled then
      if FTO.Layouts then FTO.Layouts:Flash(e.key) end
    end
    wasDown[e.key] = a and true or false
  end
  if FTO.Layouts then FTO.Layouts:Tick() end
end

-- Each step on its own, so one failing still leaves /ftotem able to say why
function H.PLAYER_LOGIN()
  local _, class = UnitClass("player")
  if safe(class) ~= "SHAMAN" then FTO.off = true; return end
  FTO:DB(); FTO:Char()
  local steps = {
    { "keys", function() FTO.Keys:Build() end },
    { "layouts", function() FTO.Layouts:Build() end },
    { "blizzard", function() FTO.Blizz:Build() end },
    { "minimap", function() FTO.Minimap:Build() end },
  }
  for _, s in ipairs(steps) do
    local ok, err = pcall(s[2])
    if not ok then
      FTO.startError = s[1] .. ": " .. tostring(err)
      FTO:Err("start " .. s[1], err)
      print(FTO.PREFIX, "|cffff5555couldn't start|r (" .. FTO.startError .. "). Please send this line.")
      return
    end
  end
  FTO.ready = true
  FTO:Changed()
end
function H.PLAYER_TOTEM_UPDATE() totemsChanged() end
function H.SPELLS_CHANGED() FTO:Changed() end
H.LEARNED_SPELL_IN_TAB = H.SPELLS_CHANGED
H.PLAYER_LEVEL_UP = H.SPELLS_CHANGED
function H.UPDATE_BINDINGS() if FTO.Layouts then FTO.Layouts:Hotkeys() end end
function H.PLAYER_REGEN_ENABLED() FTO:Changed() end
function H.PLAYER_REGEN_DISABLED() if FTO.Keys:BindMode() then FTO.Keys:ToggleBindMode(false) end end
function H.UNIT_SPELLCAST_SUCCEEDED(unit, _, spell)
  if safe(unit) ~= "player" then return end
  spell = safe(spell)
  for _, id in ipairs(FTO.RECALL.ranks) do
    if spell == id then
      FTO.recalled = true
      C_Timer.After(1, function() FTO.recalled = nil end)
    end
  end
end

for ev in pairs(H) do
  if ev == "UNIT_SPELLCAST_SUCCEEDED" then
    pcall(frame.RegisterUnitEvent, frame, ev, "player")
  else
    pcall(frame.RegisterEvent, frame, ev)
  end
end
frame:SetScript("OnEvent", function(_, ev, ...)
  if FTO.off and ev ~= "PLAYER_LOGIN" then return end
  local fn = H[ev]
  if fn then FTO:Try(ev, fn, ...) end
end)

---------------------------------------------------------------------------
-- /ftotem
---------------------------------------------------------------------------

local HELP = {
  "/ftotem  open the options",
  "/ftotem bar | ring | pole  switch layout",
  "/ftotem set solo | duo | dungeon  switch totem set",
  "/ftotem keys  set hotkeys: hover a totem and press a key",
  "/ftotem move  move the totems (or use Edit Mode)",
  "/ftotem reset  put them back in the middle",
  "/ftotem debug  print errors in chat",
}

function FTO:RegisterSlash()
  SLASH_FOREVERTOTEMS1 = "/ftotem"
  SLASH_FOREVERTOTEMS2 = "/ftotems"
  SlashCmdList.FOREVERTOTEMS = function(arg)
    arg = (arg or ""):lower()
    if FTO.off then FTO:Print("only works on shamans. Log in on a shaman (Ollie) to see the totems."); return end
    if not FTO.ready then
      FTO:Print(FTO.startError and ("couldn't start: " .. FTO.startError) or "still starting up. Try again in a moment.")
      return
    end
    local cmd, val = arg:match("^(%S*)%s*(.-)$")
    if cmd == "" or cmd == "options" then
      if FTO.Options then FTO.Options:Toggle() end
    elseif cmd == "bar" or cmd == "ring" or cmd == "pole" then
      FTO:SetSetting("layout", cmd)
      FTO:Print("layout:", cmd)
    elseif cmd == "set" and val ~= "" then
      local n = FTO:UseSet(val)
      if n then FTO:Print("totem set:", n) else FTO:Print("sets: solo, duo, dungeon") end
    elseif cmd == "keys" or cmd == "bind" then
      FTO.Keys:ToggleBindMode()
    elseif cmd == "move" then
      FTO.Layouts:ToggleMove()
    elseif cmd == "reset" then
      if InCombatLockdown() then FTO:Print("not in combat."); return end
      FTO:DB().point = { unpack(FTO.DEFAULTS.point) }
      FTO.Layouts:ApplyPosition()
      FTO:Print("moved back to the middle.")
    elseif cmd == "debug" then
      FTO.debug = not FTO.debug
      FTO:Print("debug:", FTO.debug and "on" or "off")
    else
      FTO:Print("commands:")
      for _, line in ipairs(HELP) do print("  " .. line) end
    end
  end
end

-- Registered as the files load (not at login), so /ftotem always answers
FTO:RegisterSlash()
