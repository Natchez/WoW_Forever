-- Forever Poisons: the macro helper
-- For each macro you tag (put a line "#fpo" anywhere in it), a row shows
-- what pressing that macro right now would cast: the macro's name and the
-- spell that fires, then one icon per spell in the macro with a label under
-- each saying what picks it ("Stealth", "Shift", "Ctrl", "No key"), the one
-- that would fire lit up. While you hold Shift, Ctrl or Alt it can also show
-- that spell's full tooltip. With no tagged macros it follows the first macro
-- that has "/cast [" in it, so a single macro works with no setup.
--
-- How it decides: the same way WoW does. Each "/cast" line is checked top to
-- bottom, and inside a line each "[conditions] Spell" choice left to right,
-- with SecureCmdOptionParse (the game's own macro condition reader; reading
-- it is allowed any time, in combat too). If a line's spell is on cooldown
-- the next line gets its turn, like a two-line "Death Mark, else Eviscerate"
-- macro. It follows whatever the macro says (Forever lets Ambush work out of
-- stealth, so "[mod:alt] Ambush" is fine). It can't know combo points or
-- energy: neither can the macro.
--
-- Nothing here is secure (it only shows), so it can move and update in
-- combat. Positioning: Edit Mode, or /fpo move.

local ADDON, ns = ...
local FPO = ns.FPO
local safe = FPO.safe

local Macro = {}
FPO.Macro = Macro

local ICON, STEP, PAD, LABEL_H, NAME_H = 30, 50, 6, 12, 14
local MAX_SPELLS, MAX_ROWS = 6, 6
local ROW_H = NAME_H + 2 + ICON + LABEL_H + 6
local THEME = {
  bg     = { 0.12, 0.085, 0.055, 0.75 },
  border = { 0.66, 0.51, 0.31, 0.95 },
  gold   = { 1, 0.82, 0 },
  dim    = { 0.66, 0.6, 0.48 },
}

local holder, overlay
local rows = {}         -- row frames, each with .slots
local editing = false
local tracked = {}      -- { { name, lines, spells, current } } one per macro

---------------------------------------------------------------------------
-- Reading a macro (pure, tested)
---------------------------------------------------------------------------

local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end

-- "/cast [stealth] Ambush; [mod:shift] Eviscerate; Backstab" ->
-- { {cond="[stealth]", spell="Ambush"}, ..., {cond="", spell="Backstab"} }
function FPO.SplitClauses(opts)
  local out = {}
  for part in (opts .. ";"):gmatch("([^;]*);") do
    part = trim(part)
    if part ~= "" then
      -- one or more bracket groups: "[mod:shift][stealth] X"
      local cond, rest = "", part
      while true do
        local c, r = rest:match("^(%b[])%s*(.*)$")
        if not c then break end
        cond, rest = cond .. c, r
      end
      local spell = trim(rest or ""):gsub("^!", ""):gsub("%(.-%)$", "")
      spell = trim(spell)
      if spell ~= "" then out[#out + 1] = { cond = cond or "", spell = spell } end
    end
  end
  return out
end

local KEY_WORDS = {
  stealth = "Stealth", combat = "Combat", ["mod:shift"] = "Shift", ["mod:ctrl"] = "Ctrl",
  ["mod:alt"] = "Alt", ["modifier:shift"] = "Shift", ["modifier:ctrl"] = "Ctrl",
  ["modifier:alt"] = "Alt", mod = "Any key", modifier = "Any key", harm = "Enemy", help = "Friend",
}

-- "[stealth,mod:shift]" -> "Stealth + Shift"; "" -> "No key". Conditions it
-- doesn't name (nostealth, @focus...) are left out of the label.
function FPO.ConditionLabel(cond)
  local words, seen = {}, {}
  for group in cond:gmatch("%[(.-)%]") do
    for c in group:gmatch("[^,]+") do
      local w = KEY_WORDS[trim(c):lower()]
      if w and not seen[w] then seen[w] = true; words[#words + 1] = w end
    end
  end
  if #words == 0 then return "No key" end
  return table.concat(words, " + ")
end

-- A macro body -> { lines = {...}, spells = {...} }. Only /cast and /use
-- lines count; /castsequence and everything else is skipped.
function FPO.ParseMacro(body)
  local res = { lines = {}, spells = {} }
  if type(body) ~= "string" then return res end
  local seen = {}
  for raw in (body .. "\n"):gmatch("([^\n]*)\n") do
    local cmd, opts = trim(raw):match("^/(%a+)%s+(.*)$")
    cmd = cmd and cmd:lower()
    if cmd == "cast" or cmd == "use" then
      local clauses = FPO.SplitClauses(opts)
      if #clauses > 0 then
        res.lines[#res.lines + 1] = { clauses = clauses }
        for _, c in ipairs(clauses) do
          local key = c.spell:lower()
          if not seen[key] then
            seen[key] = true
            res.spells[#res.spells + 1] = { spell = c.spell, label = FPO.ConditionLabel(c.cond) }
          end
        end
      end
    end
  end
  return res
end

-- What fires now. parse(text) is SecureCmdOptionParse; onCooldown(spell)
-- says whether a spell can't be cast yet. Returns { spell, label } or nil.
function FPO.MacroPick(p, parse, onCooldown)
  if not p then return nil end
  for i, line in ipairs(p.lines) do
    for _, c in ipairs(line.clauses) do
      local ok, r = pcall(parse, c.cond .. " " .. c.spell)
      r = ok and safe(r) or nil
      if type(r) == "string" and r ~= "" then
        local pick = { spell = c.spell, label = FPO.ConditionLabel(c.cond) }
        -- a later line gets its turn when this one's spell is on cooldown
        if i < #p.lines and onCooldown and onCooldown(c.spell) then break end
        return pick
      end
    end
  end
  return nil
end

---------------------------------------------------------------------------
-- The game side: macros, spell icons, cooldowns
---------------------------------------------------------------------------

local function macroList()
  local out = {}
  if not GetNumMacros or not GetMacroInfo then return out end
  local ok, numAcc, numChar = pcall(GetNumMacros)
  if not ok then return out end
  local first = (MAX_ACCOUNT_MACROS or 120)
  for i = first + 1, first + (tonumber(safe(numChar)) or 0) do
    local name, _, body = GetMacroInfo(i)
    if safe(name) then out[#out + 1] = { name = safe(name), body = safe(body) } end
  end
  for i = 1, tonumber(safe(numAcc)) or 0 do
    local name, _, body = GetMacroInfo(i)
    if safe(name) then out[#out + 1] = { name = safe(name), body = safe(body) } end
  end
  return out
end

-- Is this macro tagged? A line that starts with "#fpo"
function FPO.IsTagged(body)
  if type(body) ~= "string" then return false end
  for raw in (body .. "\n"):gmatch("([^\n]*)\n") do
    if trim(raw):lower():match("^#fpo") then return true end
  end
  return false
end

-- The macros to show: every tagged one (character macros first), else the
-- first with "/cast [" in it.
function FPO:FindMacros(list)
  list = list or macroList()
  local out = {}
  for _, m in ipairs(list) do
    if FPO.IsTagged(m.body) then out[#out + 1] = m end
  end
  if #out > 0 then return out, true end
  for _, m in ipairs(list) do
    if type(m.body) == "string" and m.body:lower():find("/cast%s*%[") then return { m }, false end
  end
  return out, false
end

local function spellInfo(name)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, t = pcall(C_Spell.GetSpellInfo, name)
    if ok and type(t) == "table" then return safe(t.spellID), safe(t.iconID) end
  end
  if GetSpellInfo then
    local ok, _, _, icon, _, _, _, id = pcall(GetSpellInfo, name)
    if ok then return safe(id), safe(icon) end
  end
end

local function onCooldown(name)
  local id = spellInfo(name)
  if not id then return false end
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, t = pcall(C_Spell.GetSpellCooldown, id)
    if ok and type(t) == "table" then
      local start, dur = tonumber(safe(t.startTime)), tonumber(safe(t.duration))
      -- the global cooldown (1.5 sec or less) doesn't count
      return start and dur and dur > 1.5 and (start + dur - GetTime()) > 0 or false
    end
  end
  if GetSpellCooldown then
    local ok, start, dur = pcall(GetSpellCooldown, id)
    start, dur = ok and tonumber(safe(start)), ok and tonumber(safe(dur))
    return start and dur and dur > 1.5 and (start + dur - GetTime()) > 0 or false
  end
  return false
end

local function parseNow(text)
  if not SecureCmdOptionParse then return nil end
  return SecureCmdOptionParse(text)
end

---------------------------------------------------------------------------
-- Position (saved in UIParent units)
---------------------------------------------------------------------------

function Macro:ApplyPosition()
  if not holder then return end
  local p = FPO:DB().macroPoint
  holder:ClearAllPoints()
  if p[3] == "BOTTOMLEFT" then
    holder:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[4], p[5])
  else
    holder:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  end
end

local function savePosition()
  local cx, cy = holder:GetCenter()
  if not cx or not cy then return end
  FPO:DB().macroPoint = { "CENTER", "UIParent", "BOTTOMLEFT", math.floor(cx + 0.5), math.floor(cy + 0.5) }
  Macro:ApplyPosition()
end

---------------------------------------------------------------------------
-- Drawing
---------------------------------------------------------------------------

local function modHeld()
  return (IsShiftKeyDown and IsShiftKeyDown()) or (IsControlKeyDown and IsControlKeyDown())
      or (IsAltKeyDown and IsAltKeyDown())
end

local function showSpellTip(owner, spell)
  local id = spellInfo(spell)
  GameTooltip:SetOwner(owner, "ANCHOR_TOP")
  if id and GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, id)
  else GameTooltip:SetText(spell, 1, 1, 1) end
  GameTooltip:Show()
  Macro.tipShown = true
end

local function hideTip()
  if Macro.tipShown then
    Macro.tipShown = false
    if GameTooltip:GetOwner() == holder then GameTooltip:Hide() end
  end
end

local function makeSlot(row)
  local s = CreateFrame("Frame", nil, row)
  s:SetSize(ICON, ICON + LABEL_H)
  s.edge = s:CreateTexture(nil, "BACKGROUND")
  s.edge:SetPoint("TOPLEFT", -1, 1); s.edge:SetPoint("BOTTOMRIGHT", s, "TOPRIGHT", 1, -ICON - 1)
  s.icon = s:CreateTexture(nil, "ARTWORK")
  s.icon:SetPoint("TOPLEFT"); s.icon:SetSize(ICON, ICON)
  s.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  s.label = s:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  s.label:SetPoint("TOP", s.icon, "BOTTOM", 0, -1)
  s.label:SetWidth(STEP - 2); s.label:SetWordWrap(false)
  s:EnableMouse(true)
  s:SetScript("OnEnter", function(self)
    if editing or not self.spell then return end
    showSpellTip(self, self.spell)
    GameTooltip:AddLine(("Picked by: %s"):format(self.labelText or ""), THEME.dim[1], THEME.dim[2], THEME.dim[3])
    GameTooltip:Show()
  end)
  s:SetScript("OnLeave", function() GameTooltip:Hide(); Macro.tipShown = false end)
  s:Hide()
  return s
end

local function makeRow(i)
  local r = CreateFrame("Frame", nil, holder)
  r:SetSize(140, ROW_H)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  r.name:SetPoint("TOPLEFT", 1, 0)
  r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.slots = {}
  for j = 1, MAX_SPELLS do r.slots[j] = makeSlot(r) end
  r:Hide()
  return r
end

local SAMPLE = { name = "Stab", current = { spell = "Ambush" }, spells = {
  { spell = "Ambush", label = "Stealth" }, { spell = "Eviscerate", label = "Shift" },
  { spell = "Death Mark", label = "Ctrl" }, { spell = "Backstab", label = "No key" } } }

local function paintRow(r, t)
  local n = math.min(#t.spells, MAX_SPELLS)
  local cur = t.current
  for i, s in ipairs(r.slots) do
    local d = t.spells[i]
    if d and i <= n then
      s.spell, s.labelText = d.spell, d.label
      local _, icon = spellInfo(d.spell)
      s.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
      local on = cur and cur.spell:lower() == d.spell:lower()
      s.icon:SetDesaturated(not on)
      s.icon:SetAlpha(on and 1 or 0.5)
      if on then s.edge:SetColorTexture(THEME.gold[1], THEME.gold[2], THEME.gold[3], 1)
      else s.edge:SetColorTexture(0.2, 0.17, 0.12, 0.9) end
      s.label:SetText(d.label)
      if on then s.label:SetTextColor(THEME.gold[1], THEME.gold[2], THEME.gold[3])
      else s.label:SetTextColor(THEME.dim[1], THEME.dim[2], THEME.dim[3]) end
      s:ClearAllPoints()
      s:SetPoint("TOPLEFT", r, "TOPLEFT", (STEP - ICON) / 2 + (i - 1) * STEP, -NAME_H - 2)
      s:Show()
    else
      s.spell = nil
      s:Hide()
    end
  end
  local now = cur and cur.spell or "nothing (no condition matches)"
  r.name:SetText(("%s |cffffffff%s|r"):format(t.name or "", now))
  local w = math.max(n * STEP, (r.name:GetStringWidth() or 100) + 4, 140)
  r:SetSize(w, ROW_H)
  return w
end

local function paint()
  if not holder then return end
  local list = editing and #tracked == 0 and { SAMPLE } or tracked
  local width = 0
  for i, r in ipairs(rows) do
    local t = list[i]
    if t and i <= MAX_ROWS then
      width = math.max(width, paintRow(r, t))
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, -PAD - (i - 1) * ROW_H)
      r:Show()
    else
      r:Hide()
    end
  end
  local n = math.min(#list, MAX_ROWS)
  holder:SetSize(width + PAD * 2, PAD * 2 + math.max(n, 1) * ROW_H - 4)
  -- Full tooltip while a modifier is held: for the first macro whose pick
  -- is one a key chose (else the first macro)
  local tipSpell
  if not editing and modHeld() and FPO:GetSetting("macroTip") then
    for _, t in ipairs(tracked) do
      local c = t.current
      if c and (c.label:find("Shift") or c.label:find("Ctrl") or c.label:find("Alt") or c.label:find("Any key")) then
        tipSpell = c.spell; break
      end
    end
    tipSpell = tipSpell or (tracked[1] and tracked[1].current and tracked[1].current.spell)
  end
  if tipSpell then
    if not Macro.tipShown or Macro.tipFor ~= tipSpell then
      showSpellTip(holder, tipSpell)
      Macro.tipFor = tipSpell
    end
  else
    hideTip()
    Macro.tipFor = nil
  end
end

local function wanted()
  return editing or (FPO:GetSetting("macroHelper") and #tracked > 0)
end

-- Read the macros again (login, UPDATE_MACROS)
function Macro:Reload()
  tracked = {}
  local list, tagged = FPO:FindMacros()
  Macro.tagged = tagged
  for _, m in ipairs(list) do
    local p = FPO.ParseMacro(m.body)
    if #p.spells > 0 then
      p.name = m.name
      tracked[#tracked + 1] = p
    end
  end
  Macro:Update()
end

-- Work out what fires now and redraw (modifier, stealth, cooldowns)
function Macro:Update()
  if not holder then return end
  for _, t in ipairs(tracked) do t.current = FPO.MacroPick(t, parseNow, onCooldown) end
  holder:SetShown(wanted() and true or false)
  if holder:IsShown() then paint() else hideTip() end
end

-- For tests
function Macro:State() return tracked, rows end

---------------------------------------------------------------------------
-- Edit Mode
---------------------------------------------------------------------------

local function enterEdit()
  if not holder then return end
  editing = true
  overlay:Show()
  Macro:Update()
end

local function exitEdit()
  if not holder or not editing then return end
  editing = false
  overlay:Hide()
  holder:StopMovingOrSizing()
  savePosition()
  Macro:Update()
end

function Macro:SetEditing(on) if on then enterEdit() else exitEdit() end end
function Macro:IsEditing() return editing end

---------------------------------------------------------------------------
-- /fpo macro: what it's following
---------------------------------------------------------------------------

function Macro:Command()
  if #tracked == 0 then
    FPO:Print("no macros to follow. Add a line #fpo to any macro (or make one with \"/cast [\" in it).")
    return
  end
  local names = {}
  for _, t in ipairs(tracked) do names[#names + 1] = t.name end
  FPO:Print(("macro helper follows: %s."):format(table.concat(names, ", ")))
  if not Macro.tagged then FPO:Print("Add a line #fpo to each macro you want shown, and it follows those instead.") end
end

---------------------------------------------------------------------------
-- Build (from Core on PLAYER_LOGIN, rogues only)
---------------------------------------------------------------------------

function Macro:Build()
  holder = CreateFrame("Frame", "ForeverPoisonsMacro", UIParent, "BackdropTemplate")
  holder:SetFrameStrata("MEDIUM")
  holder:SetClampedToScreen(true)
  holder:SetMovable(true)
  if holder.SetBackdrop then
    holder:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    holder:SetBackdropColor(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
    holder:SetBackdropBorderColor(THEME.border[1], THEME.border[2], THEME.border[3], THEME.border[4])
  end
  for i = 1, MAX_ROWS do rows[i] = makeRow(i) end

  overlay = CreateFrame("Frame", nil, holder, "BackdropTemplate")
  overlay:SetPoint("TOPLEFT", -3, 3); overlay:SetPoint("BOTTOMRIGHT", 3, -3)
  overlay:SetFrameLevel((holder:GetFrameLevel() or 1) + 20)
  if overlay.SetBackdrop then
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    overlay:SetBackdropColor(0.1, 0.45, 0.85, 0.25)
    overlay:SetBackdropBorderColor(0.3, 0.65, 1, 0.9)
  end
  overlay:EnableMouse(true)
  overlay:RegisterForDrag("LeftButton")
  overlay:SetScript("OnDragStart", function() holder:StartMoving() end)
  overlay:SetScript("OnDragStop", function() holder:StopMovingOrSizing(); savePosition() end)
  local lbl = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lbl:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
  lbl:SetText("Forever Poisons macro")
  overlay:Hide()

  holder:Hide()
  Macro:ApplyPosition()

  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Macro)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Macro)
  end
  FPO:OnSetting("macroHelper", function() Macro:Update() end)
  FPO:OnSetting("macroTip", function() Macro:Update() end)

  -- Its own events: keys, stealth, target, cooldowns, macro edits
  local ev = CreateFrame("Frame")
  local events = { "MODIFIER_STATE_CHANGED", "UPDATE_STEALTH", "UPDATE_SHAPESHIFT_FORM",
    "PLAYER_TARGET_CHANGED", "SPELL_UPDATE_COOLDOWN", "PLAYER_REGEN_ENABLED", "PLAYER_REGEN_DISABLED",
    "UPDATE_MACROS", "SPELLS_CHANGED" }
  for _, e in ipairs(events) do pcall(ev.RegisterEvent, ev, e) end
  ev:SetScript("OnEvent", function(_, event)
    if event == "UPDATE_MACROS" or event == "SPELLS_CHANGED" then
      FPO:Try("macro reload", Macro.Reload, Macro)
    else
      FPO:Try("macro update", Macro.Update, Macro)
    end
  end)
  -- Backup for anything without an event (e.g. a cooldown running out)
  C_Timer.NewTicker(0.25, function() if holder:IsShown() then FPO:Try("macro tick", Macro.Update, Macro) end end)
  Macro:Reload()
end
