-- Forever Execute: a button for your execute spell that lights up when the
-- target is low enough.
--   Priest   Shadow Word: Death   (20%, Early Demise adds crit there)
--   Warrior  Execute              (20%)
--   Paladin  Hammer of Wrath      (20%)
-- The icon shows the spell's cooldown; under it the target's health bar has
-- a mark at the threshold. At or below it (and the spell ready) the icon
-- glows and a sound plays once per target. Click the icon to cast.
-- Forever can hide health numbers in combat (secret values): then the bar
-- still fills (widgets can show hidden numbers), turns red past the mark
-- when the game offers colour curves, and the glow follows the same curve.

local ADDON, ns = ...
local FEX = {}
ns.FEX = FEX
_G.ForeverExecute = FEX

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
local function secret(v) return issecretvalue and issecretvalue(v) or false end
FEX.safe = safe

local PREFIX = "|cffb48cffForever Execute:|r "
function FEX:Print(...)
  local t = {}
  for i = 1, select("#", ...) do t[i] = tostring((select(i, ...))) end
  print(PREFIX .. table.concat(t, " "))
end
function FEX:Try(where, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then
    local db = ForeverExecuteDB
    if db then
      db.errors = db.errors or {}
      if #db.errors < 50 then db.errors[#db.errors + 1] = { where = where, err = tostring(err), t = time() } end
    end
    if FEX.debug then FEX:Print("|cffff6b6berror|r", where, tostring(err)) end
  end
  return ok
end

-- class -> spells, first one you know wins: { name, threshold % }
FEX.SPELLS = {
  PRIEST  = { { "Shadow Word: Death", 20 } },
  WARRIOR = { { "Execute", 20 } },
  PALADIN = { { "Hammer of Wrath", 20 } },
  HUNTER  = { { "Kill Shot", 20 } },
}
-- spells the game only allows in range: "usable" tells us even when health is hidden
FEX.RANGE_GATED = { ["Execute"] = true, ["Hammer of Wrath"] = true, ["Kill Shot"] = true }

local DEFAULTS = { scale = 1, sound = true, always = false, locked = true, text = "hp" }

-- the trigger: db.at = { hp = 400 } (health number) or { pct = 25 };
-- nil = the spell's own 20%
function FEX:Threshold()
  local at = FEX:DB().at
  if at and at.hp then return "hp", at.hp end
  if at and at.pct then return "pct", at.pct end
  return "pct", FEX.spell and FEX.spell.pct or 20
end

-- 1234567 -> "1,234,567"
function FEX.Commas(n)
  local s = tostring(math.floor(n + 0.5))
  local k
  repeat s, k = s:gsub("^(-?%d+)(%d%d%d)", "%1,%2") until k == 0
  return s
end

function FEX:DB()
  ForeverExecuteDB = ForeverExecuteDB or {}
  local db = ForeverExecuteDB
  for k, v in pairs(DEFAULTS) do if db[k] == nil then db[k] = v end end
  return db
end

local function spellInfo(name)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, i = pcall(C_Spell.GetSpellInfo, name)
    if ok and type(i) == "table" then return safe(i.spellID), safe(i.iconID), safe(i.name) end
  elseif GetSpellInfo then
    local n, _, icon, _, _, _, id = GetSpellInfo(name)
    return safe(id), safe(icon), safe(n)
  end
end

local function knows(id)
  if not id then return false end
  if IsPlayerSpell then
    local ok, k = pcall(IsPlayerSpell, id)
    if ok and k then return true end
  end
  if IsSpellKnown then
    local ok, k = pcall(IsSpellKnown, id)
    if ok and k then return true end
  end
  return false
end

-- which spell this character uses, or nil
function FEX:Pick()
  local _, class = UnitClass("player")
  for _, s in ipairs(FEX.SPELLS[class] or {}) do
    local id, icon, name = spellInfo(s[1])
    if id and knows(id) then return { name = name or s[1], id = id, icon = icon, pct = s[2], gated = FEX.RANGE_GATED[s[1]] } end
  end
end

local function usable(sp)
  local f = (C_Spell and C_Spell.IsSpellUsable) or IsUsableSpell
  if not f then return nil end
  local ok, u, noMana = pcall(f, sp.id)
  if not ok then return nil end
  return safe(u), safe(noMana)
end

local function cooldown(sp)
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, c = pcall(C_Spell.GetSpellCooldown, sp.id)
    if ok and type(c) == "table" then return safe(c.startTime) or 0, safe(c.duration) or 0 end
  elseif GetSpellCooldown then
    local ok, s, d = pcall(GetSpellCooldown, sp.id)
    if ok then return safe(s) or 0, safe(d) or 0 end
  end
  return 0, 0
end

-- health: readable percent, or nil plus the raw (maybe hidden) numbers
function FEX.Health(unit)
  local h, m = UnitHealth(unit), UnitHealthMax(unit)
  if secret(h) or secret(m) then return nil, h, m end
  h, m = tonumber(h), tonumber(m)
  if not h or not m or m <= 0 then return nil, h, m end
  return h / m * 100, h, m
end

-- the state the display shows
-- { show, pct (or nil), inRange (true/false/nil = unknown), ready, cdStart, cdDur }
function FEX:State()
  local sp = FEX.spell
  if not sp then return { show = false } end
  local has = UnitExists("target") and UnitCanAttack("player", "target") and not UnitIsDeadOrGhost("target")
  if not has then return { show = false } end
  local pct, h, m = FEX.Health("target")
  local inRange
  local kind, n = FEX:Threshold()
  if pct then
    if kind == "hp" then inRange = h <= n else inRange = pct <= n + 0.001 end
  end
  local u, noMana = usable(sp)
  if inRange == nil and sp.gated and u ~= nil and not FEX:DB().at then inRange = (u or noMana) and true or false end
  local s, d = cooldown(sp)
  local gcd = d > 0 and d <= 1.6
  local ready = (d == 0 or gcd) and u ~= false
  return { show = true, pct = pct, h = h, m = m, inRange = inRange, ready = ready, cdStart = s, cdDur = d, gcd = gcd }
end

---------------------------------------------------------------------------
-- Display
---------------------------------------------------------------------------

local SIZE, BAR_H = 44, 8
local f, btn, glow, glowAnim, bar, mark, pctText, label
local curveColor, curveGlow -- colour curves, when the game has them
local lastGuid, played

local function makeCurves()
  curveColor, curveGlow = nil, nil
  local kind, n = FEX:Threshold()
  if kind ~= "pct" then return end -- a health number can't be checked while it's hidden
  if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and UnitHealthPercent and CreateColor) then return end
  local ok = pcall(function()
    local t = n / 100
    local step = Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step
    local c = C_CurveUtil.CreateColorCurve()
    if step then c:SetType(step) end
    c:AddPoint(0, CreateColor(0.95, 0.25, 0.25, 1))
    c:AddPoint(t + 0.0001, CreateColor(0.55, 0.5, 0.62, 1))
    c:AddPoint(1, CreateColor(0.55, 0.5, 0.62, 1))
    local g = C_CurveUtil.CreateColorCurve()
    if step then g:SetType(step) end
    g:AddPoint(0, CreateColor(1, 1, 1, 1))
    g:AddPoint(t + 0.0001, CreateColor(1, 1, 1, 0))
    g:AddPoint(1, CreateColor(1, 1, 1, 0))
    curveColor, curveGlow = c, g
  end)
  if not ok then curveColor, curveGlow = nil, nil end
end

local function build()
  local db = FEX:DB()
  f = CreateFrame("Frame", "ForeverExecuteFrame", UIParent)
  f:SetSize(SIZE + 20, SIZE + BAR_H + 24)
  f:SetScale(db.scale)
  if db.point then f:SetPoint(db.point[1], UIParent, db.point[2], db.point[3], db.point[4])
  else f:SetPoint("CENTER", UIParent, "CENTER", 0, -160) end
  f:SetMovable(true); f:SetClampedToScreen(true)
  f:Hide()

  btn = CreateFrame("Button", "ForeverExecuteButton", f, "SecureActionButtonTemplate")
  btn:SetSize(SIZE, SIZE)
  btn:SetPoint("TOP", 0, 0)
  btn:RegisterForClicks("AnyUp", "AnyDown")
  btn:RegisterForDrag("LeftButton")
  btn:SetScript("OnDragStart", function() if not FEX:DB().locked and not InCombatLockdown() then f:StartMoving() end end)
  btn:SetScript("OnDragStop", function()
    f:StopMovingOrSizing()
    local p, _, rp, x, y = f:GetPoint()
    FEX:DB().point = { p, rp, x, y }
  end)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetAllPoints(); btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  btn.cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
  btn.cd:SetAllPoints()
  local edge = CreateFrame("Frame", nil, btn, "BackdropTemplate")
  edge:SetPoint("TOPLEFT", -3, 3); edge:SetPoint("BOTTOMRIGHT", 3, -3)
  edge:SetFrameLevel(btn.cd:GetFrameLevel() + 1)
  if edge.SetBackdrop then
    edge:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
    edge:SetBackdropBorderColor(0.42, 0.36, 0.5, 1)
  end
  btn.edge = edge
  btn:SetScript("OnEnter", function(self)
    if not FEX.spell then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, FEX.spell.id) else GameTooltip:SetText(FEX.spell.name) end
    GameTooltip:AddLine(" ")
    local kind, n = FEX:Threshold()
    GameTooltip:AddLine("Lights up at or below " .. (kind == "hp" and (FEX.Commas(n) .. " target health") or (n .. "% target health")) .. ". Click to cast.", 0.7, 0.55, 1, true)
    if not FEX:DB().locked then GameTooltip:AddLine("Drag to move. /fexec lock when done.", 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)

  -- glow: a bright border that pulses
  glow = CreateFrame("Frame", nil, btn, "BackdropTemplate")
  glow:SetPoint("TOPLEFT", -8, 8); glow:SetPoint("BOTTOMRIGHT", 8, -8)
  glow:SetFrameLevel(edge:GetFrameLevel() + 1)
  if glow.SetBackdrop then
    glow:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 16 })
    glow:SetBackdropBorderColor(0.8, 0.55, 1, 1)
  end
  glow.inner = glow:CreateTexture(nil, "BACKGROUND")
  glow.inner:SetPoint("TOPLEFT", 4, -4); glow.inner:SetPoint("BOTTOMRIGHT", -4, 4)
  glow.inner:SetColorTexture(0.7, 0.4, 1, 0.25)
  glow:SetAlpha(0)
  glowAnim = glow:CreateAnimationGroup()
  local a1 = glowAnim:CreateAnimation("Scale")
  if a1.SetScaleFrom then a1:SetScaleFrom(1, 1); a1:SetScaleTo(1.08, 1.08) elseif a1.SetScale then a1:SetScale(1.08, 1.08) end
  a1:SetDuration(0.45)
  glowAnim:SetLooping("BOUNCE")

  label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetPoint("BOTTOM", btn, "TOP", 0, 6)
  label:SetTextColor(0.85, 0.65, 1)

  bar = CreateFrame("StatusBar", nil, f)
  bar:SetSize(SIZE + 16, BAR_H)
  bar:SetPoint("TOP", btn, "BOTTOM", 0, -8)
  bar:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
  bar:SetStatusBarColor(0.55, 0.5, 0.62)
  bar:SetMinMaxValues(0, 1); bar:SetValue(1)
  bar.bg = bar:CreateTexture(nil, "BACKGROUND")
  bar.bg:SetPoint("TOPLEFT", -1, 1); bar.bg:SetPoint("BOTTOMRIGHT", 1, -1)
  bar.bg:SetColorTexture(0.05, 0.04, 0.07, 0.9)
  mark = bar:CreateTexture(nil, "OVERLAY")
  mark:SetSize(2, BAR_H + 6)
  mark:SetColorTexture(1, 0.85, 0.4, 1)
  pctText = f:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  pctText:SetPoint("TOP", bar, "BOTTOM", 0, -3)
end

local function setupSpell()
  FEX.spell = FEX:Pick()
  if not f then return end
  if not FEX.spell then f:Hide(); return end
  btn.icon:SetTexture(FEX.spell.icon or 136149)
  if not InCombatLockdown() then
    btn:SetAttribute("type", "spell")
    btn:SetAttribute("spell", FEX.spell.name)
  else
    FEX.pendingAttr = true
  end
  makeCurves()
end

local function setShown(show)
  -- the frame holds a secure button: only change visibility out of combat,
  -- in combat fade it instead (Blizzard doesn't allow hiding it then)
  if InCombatLockdown() then
    f:SetAlpha(show and 1 or 0.25) -- still clickable, so keep it faintly visible
    return
  end
  f:SetAlpha(1)
  f:SetShown(show)
end

function FEX:Update()
  if not f or not FEX.spell then return end
  local db = FEX:DB()
  local s = FEX:State()
  if not db.locked then s.show = true end
  if not s.show then setShown(false); glowAnim:Stop(); return end

  -- health bar (works with hidden numbers too) and the mark
  local kind, n = FEX:Threshold()
  local frac
  if kind == "pct" then frac = n / 100 elseif s.pct and s.m > 0 then frac = n / s.m end
  if frac and frac > 0 and frac < 1 then
    mark:ClearAllPoints(); mark:SetPoint("CENTER", bar, "LEFT", bar:GetWidth() * frac, 0); mark:Show()
  else mark:Hide() end
  if s.pct then
    bar:SetMinMaxValues(0, 100); bar:SetValue(s.pct)
    if db.text == "pct" then pctText:SetText(("%d%%"):format(math.floor(s.pct + 0.5)))
    elseif db.text == "both" then pctText:SetText(FEX.Commas(s.h) .. "  ·  " .. math.floor(s.pct + 0.5) .. "%")
    else pctText:SetText(FEX.Commas(s.h)) end
  else
    pcall(bar.SetMinMaxValues, bar, 0, s.m or 1)
    pcall(bar.SetValue, bar, s.h or 0)
    -- hidden: the game may still let a text show it
    if db.text ~= "pct" and s.h ~= nil then
      if not pcall(pctText.SetText, pctText, s.h) then pctText:SetText("") end
    else pctText:SetText("") end
  end

  local lit = s.inRange == true and s.ready
  if s.inRange ~= nil then
    bar:SetStatusBarColor(s.inRange and 0.95 or 0.55, s.inRange and 0.25 or 0.5, s.inRange and 0.25 or 0.62)
    glow:SetAlpha(lit and 1 or 0)
  elseif curveColor then
    -- hidden health: let the game colour the bar and fade the glow
    pcall(function()
      local c = UnitHealthPercent("target", false, curveColor)
      bar:GetStatusBarTexture():SetVertexColor(c:GetRGBA())
      if s.ready then
        local g = UnitHealthPercent("target", false, curveGlow)
        glow:SetAlpha(select(4, g:GetRGBA()))
      else glow:SetAlpha(0) end
    end)
  else
    glow:SetAlpha(0)
  end

  if lit or (s.inRange == nil and curveGlow and s.ready) then
    if not glowAnim:IsPlaying() then glowAnim:Play() end
  else glowAnim:Stop() end
  label:SetText(lit and FEX.spell.name:upper() or "")
  btn.icon:SetDesaturated(s.inRange == false)
  btn.icon:SetAlpha(s.ready and 1 or 0.55)

  if s.cdDur > 1.6 then btn.cd:SetCooldown(s.cdStart, s.cdDur) else btn.cd:Clear() end

  -- sound once per target when it comes into range
  local guid = safe(UnitGUID("target"))
  if guid ~= lastGuid then lastGuid, played = guid, false end
  if lit and not played then
    played = true
    if db.sound and PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.RAID_WARNING or 8959, "SFX") end
  end
  setShown(true)
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local function on(e) pcall(ev.RegisterEvent, ev, e) end
ev:SetScript("OnEvent", function(_, e, arg1)
  if e == "PLAYER_LOGIN" then
    FEX:Try("build", build)
    FEX:Try("spell", setupSpell)
    C_Timer.NewTicker(0.15, function() FEX:Try("update", FEX.Update, FEX) end)
  elseif e == "SPELLS_CHANGED" or e == "LEARNED_SPELL_IN_TAB" or e == "PLAYER_LEVEL_UP" then
    if not InCombatLockdown() then FEX:Try("spell", setupSpell) else FEX.pendingSpell = true end
  elseif e == "PLAYER_REGEN_ENABLED" then
    if FEX.pendingSpell or FEX.pendingAttr then
      FEX.pendingSpell, FEX.pendingAttr = nil, nil
      FEX:Try("spell", setupSpell)
    end
    FEX:Try("update", FEX.Update, FEX)
  else
    FEX:Try("update", FEX.Update, FEX)
  end
end)
for _, e in ipairs({ "PLAYER_LOGIN", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_LEVEL_UP", "PLAYER_REGEN_ENABLED",
  "PLAYER_TARGET_CHANGED", "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_USABLE" }) do on(e) end

---------------------------------------------------------------------------
-- /fexec
---------------------------------------------------------------------------

SLASH_FOREVEREXECUTE1 = "/fexec"
SLASH_FOREVEREXECUTE2 = "/fexecute"
SlashCmdList.FOREVEREXECUTE = function(msg)
  local db = FEX:DB()
  local cmd, rest = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
  if cmd == "move" or cmd == "unlock" then
    if InCombatLockdown() then FEX:Print("not in combat.") return end
    db.locked = false; FEX:Print("drag the icon to move it. |cffffd100/fexec lock|r when done.")
  elseif cmd == "lock" then
    db.locked = true; FEX:Print("locked.")
  elseif cmd == "reset" then
    if InCombatLockdown() then FEX:Print("not in combat.") return end
    db.point = nil; db.scale = 1
    f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "CENTER", 0, -160); f:SetScale(1)
    FEX:Print("back in the middle, normal size.")
  elseif cmd == "scale" then
    local n = tonumber(rest)
    if not n or n < 0.5 or n > 2.5 then FEX:Print("/fexec scale 0.5 to 2.5") return end
    if InCombatLockdown() then FEX:Print("not in combat.") return end
    db.scale = n; f:SetScale(n)
  elseif cmd == "at" then
    local num, isPct = rest:match("^(%d+)%s*(%%?)$")
    num = tonumber(num)
    if rest == "" or rest == "default" then db.at = nil
    elseif not num or num <= 0 then FEX:Print("/fexec at 400 (health) · /fexec at 25% · /fexec at default") return
    elseif isPct == "%" then
      if num >= 100 then FEX:Print("a percent under 100, like 25%.") return end
      db.at = { pct = num }
    else db.at = { hp = num } end
    makeCurves()
    local kind, n = FEX:Threshold()
    FEX:Print("lights up at " .. (kind == "hp" and (FEX.Commas(n) .. " health") or (n .. "%")) .. " or less" .. (db.at and "." or " (the spell's own)."))
    if db.at and FEX.spell and FEX.spell.gated then FEX:Print("note: the game still only lets you cast " .. FEX.spell.name .. " at 20% or less.") end
  elseif cmd == "text" then
    if rest == "hp" or rest == "pct" or rest == "both" then db.text = rest else db.text = (db.text == "hp") and "pct" or "hp" end
    FEX:Print("under the bar: " .. ({ hp = "health number", pct = "percent", both = "health number and percent" })[db.text] .. ".")
  elseif cmd == "sound" then
    db.sound = not db.sound; FEX:Print("sound " .. (db.sound and "on" or "off") .. ".")
  elseif cmd == "debug" then
    FEX.debug = not FEX.debug
    FEX:Print("debug " .. (FEX.debug and "on" or "off") .. ".")
    if FEX.debug then
      local s = FEX:State()
      FEX:Print("spell:", FEX.spell and FEX.spell.name or "none known",
        "| health readable:", tostring(not secret(UnitHealth("player"))),
        "| colour curves:", tostring(curveColor ~= nil),
        "| in range:", tostring(s.inRange))
      for _, e in ipairs(db.errors or {}) do FEX:Print("|cffff6b6b" .. e.where .. "|r", e.err) end
    end
  else
    local kind, n = FEX:Threshold()
    FEX:Print(FEX.spell and ("watching |cffffd100" .. FEX.spell.name .. "|r, lights up at " .. (kind == "hp" and (FEX.Commas(n) .. " health") or (n .. "%")) .. " or less.")
      or "no execute spell known on this character yet (Shadow Word: Death, Execute, Hammer of Wrath).")
    FEX:Print("/fexec at 400 · at 25% · at default · text hp|pct|both · move · lock · reset · scale 1.2 · sound · debug")
  end
end
