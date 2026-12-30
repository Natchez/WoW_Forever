-- Forever Mage: Arcane Blast spell power readout
-- After each Arcane Blast, shows your arcane spell power with the stacks
-- (each stack adds 12% of your Intellect as spell damage, up to 4, for 18
-- sec), so you can judge your next Arcane Wrath. Sits under the mage bar;
-- hidden while you have no stacks. Setting: General > "Show Arcane Blast
-- spell power".

local ADDON, ns = ...
local FMG = ns.FMG
local safe = FMG.safe

local Blast = {}
FMG.Blast = Blast

Blast.RANKS = { 400574, 1239696, 1239697, 1239699, 1239700 }
Blast.PER_STACK = 0.12
Blast.MAX = 4

local frame, base -- base = arcane spell power with no stacks

local function spellPower()
  if not GetSpellBonusDamage then return nil end
  local ok, v = pcall(GetSpellBonusDamage, 7) -- 7 = Arcane
  v = ok and tonumber(safe(v))
  return v and math.floor(v + 0.5)
end

local function intellect()
  local ok, _, v = pcall(UnitStat, "player", 4)
  return (ok and tonumber(safe(v))) or 0
end

function Blast:Known()
  for _, id in ipairs(Blast.RANKS) do if FMG:Known(id) then return true end end
  return false
end

-- Stacks and seconds left. Looks at buffs and debuffs (SoD put it on you
-- as a debuff), by spell id or by name.
function Blast:Stacks()
  local name = FMG:SpellName(Blast.RANKS[1], "Arcane Blast")
  local ids = {}
  for _, id in ipairs(Blast.RANKS) do ids[id] = true end
  if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return 0 end
  for _, filter in ipairs({ "HELPFUL", "HARMFUL" }) do
    for i = 1, 40 do
      local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, filter)
      if not ok or type(a) ~= "table" then break end
      local n, id = safe(a.name), safe(a.spellId)
      if (id and ids[id]) or (n and n == name) then
        local stacks = tonumber(safe(a.applications)) or 1
        local exp = tonumber(safe(a.expirationTime))
        return math.max(1, stacks), exp and exp > 0 and math.max(0, exp - GetTime()) or nil
      end
    end
  end
  return 0
end

-- { sp, gain, stacks, left, estimated }
function Blast:State()
  local sp = spellPower() or 0
  local stacks, left = Blast:Stacks()
  if stacks == 0 then base = sp end
  local gain = base and (sp - base) or 0
  local est = false
  if stacks > 0 and gain <= 0 then
    -- the game's number doesn't include the stacks: work it out
    gain = math.floor(intellect() * Blast.PER_STACK * stacks + 0.5)
    sp, est = sp + gain, true
  end
  return { sp = sp, gain = gain, stacks = stacks, left = left, estimated = est }
end

function Blast:Update()
  if not frame then return end
  local want = FMG:GetSetting("showBlast") and Blast:Known()
  local s = want and Blast:State()
  if not s or (s.stacks == 0 and not Blast.preview) then frame:Hide(); return end
  frame.sp:SetText(("%s%d|r"):format(s.estimated and "|cffd9b3ff~" or "|cffd9b3ff", s.sp))
  frame.gain:SetText(s.gain > 0 and ("+%d"):format(s.gain) or "")
  for i = 1, Blast.MAX do frame.pips[i]:SetAlpha(i <= s.stacks and 1 or 0.18) end
  frame.timer:SetText(s.left and ("%d"):format(math.ceil(s.left)) or "")
  frame:Show()
end

function Blast:Build()
  frame = CreateFrame("Frame", "ForeverMageBlast", UIParent, "BackdropTemplate")
  frame:SetSize(150, 26)
  local bar = _G.ForeverMageBar
  if bar then frame:SetPoint("TOP", bar, "BOTTOM", 0, -4) else frame:SetPoint("CENTER", 0, -240) end
  if frame.SetBackdrop then
    frame:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    frame:SetBackdropColor(0.06, 0.05, 0.10, 0.85)
    frame:SetBackdropBorderColor(0.55, 0.42, 0.85, 0.9)
  end
  local icon = frame:CreateTexture(nil, "ARTWORK")
  icon:SetSize(20, 20); icon:SetPoint("LEFT", 3, 0); icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  icon:SetTexture(FMG:SpellIcon(Blast.RANKS[1]) or 135735)
  local lbl = frame:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  lbl:SetPoint("TOPLEFT", icon, "TOPRIGHT", 5, 1); lbl:SetText("arcane SP")
  frame.sp = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  frame.sp:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 5, -2)
  frame.gain = frame:CreateFontString(nil, "OVERLAY", "GameFontGreenSmall")
  frame.gain:SetPoint("LEFT", frame.sp, "RIGHT", 4, 0)
  frame.pips = {}
  for i = 1, Blast.MAX do
    local p = frame:CreateTexture(nil, "ARTWORK")
    p:SetSize(7, 7); p:SetColorTexture(0.78, 0.6, 1, 1)
    p:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4 - (Blast.MAX - i) * 9, -4)
    frame.pips[i] = p
  end
  frame.timer = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  frame.timer:SetPoint("BOTTOMRIGHT", -5, 3)
  frame:Hide()

  local ev = CreateFrame("Frame")
  for _, e in ipairs({ "UNIT_AURA", "UNIT_STATS", "PLAYER_EQUIPMENT_CHANGED", "SPELLS_CHANGED" }) do
    pcall(ev.RegisterEvent, ev, e)
  end
  ev:SetScript("OnEvent", function(_, e, unit)
    if e == "UNIT_AURA" or e == "UNIT_STATS" then
      if safe(unit) ~= "player" then return end
    end
    FMG:Try("blast " .. e, Blast.Update, Blast)
  end)
  C_Timer.NewTicker(0.5, function() if frame:IsShown() then FMG:Try("blast tick", Blast.Update, Blast) end end)
  FMG:OnSetting("showBlast", function() Blast:Update() end)
  Blast:Update()
end
