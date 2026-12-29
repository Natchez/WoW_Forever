-- Forever First Aid: the button and its menu
--   Left-click   the best fix: a cure if you or your friendly target has a
--                poison, bleed or disease, else your best bandage
--   Shift        bandage, even with something to cure
--   Alt          anti-venom (also in combat)
--   Ctrl         on yourself, even with a friend targeted
--   Right-click  the menu: everything you carry, what it fixes; click a row
--                to use it, Shift-click a bandage to make it the one the
--                button uses
-- Glows green (poison), red (bleed) or yellow (disease). The Recently
-- Bandaged wait and the cures' 1 minute cooldown sweep over the icon.
-- Positioning: Edit Mode, or /faid move.

local ADDON, ns = ...
local FAID = ns.FAID
local safe = FAID.safe

local Button = {}
FAID.Button = Button

local SIZE, ROW_H, MENU_W = 40, 24, 250
local holder, btn, overlay, menu
local rows = {}
local plan = {}
local editing, isDirty = false, true

---------------------------------------------------------------------------
-- Look
---------------------------------------------------------------------------

local function tooltip(self)
  if editing then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local m = plan.main
  if m then
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, m.item)
    else GameTooltip:SetText(FAID.ItemName(m), 1, 1, 1) end
    GameTooltip:AddLine(" ")
    local c = plan.kind and FAID.KIND_COLOR[plan.kind]
    if plan.kind then
      GameTooltip:AddLine(("%s: %s"):format(plan.unit == "player" and "You" or plan.who, FAID.KIND_NAME[plan.kind]), c[1], c[2], c[3])
    end
    -- in combat the macro is the one from before the fight
    local fixed = InCombatLockdown() and btn.macroMain
    if fixed and fixed ~= m then
      GameTooltip:AddLine(("Left-click: %s (set before the fight)"):format(FAID.ItemName(fixed)), 0.5, 0.83, 0.42)
      if plan.kind == "poison" then GameTooltip:AddLine("Alt-click: anti-venom", 0.5, 0.83, 0.42) end
    else
      GameTooltip:AddLine(("Left-click: %s on %s"):format(FAID.ItemName(m), plan.unit == "player" and "yourself" or plan.who), 0.5, 0.83, 0.42)
    end
  else
    GameTooltip:SetText("First aid", 1, 1, 1)
    GameTooltip:AddLine("No bandages or cures in your bags", 0.66, 0.6, 0.48)
  end
  if plan.blocked then
    GameTooltip:AddLine(("%s: its cure can't be used in combat"):format(FAID.KIND_NAME[plan.blocked]), 1, 0.42, 0.42)
  end
  if plan.missing then
    GameTooltip:AddLine(("%s: you carry nothing that cures it"):format(FAID.KIND_NAME[plan.missing]), 1, 0.42, 0.42)
  end
  if plan.bandage and plan.main ~= plan.bandage then
    GameTooltip:AddLine("Shift: " .. FAID.ItemName(plan.bandage), 0.66, 0.6, 0.48)
  end
  if plan.antivenom and plan.main ~= plan.antivenom then
    GameTooltip:AddLine("Alt: " .. FAID.ItemName(plan.antivenom) .. " (works in combat)", 0.66, 0.6, 0.48)
  end
  GameTooltip:AddLine("Ctrl: on yourself   Right-click: menu", 0.66, 0.6, 0.48)
  GameTooltip:Show()
end

local function glow(color)
  if color then
    btn.glow:SetVertexColor(color[1], color[2], color[3])
    btn.glow:SetAlpha(0.6)
    if not btn.pulse:IsPlaying() then btn.pulse:Play() end
  else
    btn.pulse:Stop(); btn.glow:SetAlpha(0)
  end
end

local function sweep()
  local m = plan.main
  if not m then btn.cd:Clear(); return end
  if m == plan.bandage and plan.recentlyBandaged and plan.recentlyBandaged > 0 then
    btn.cd:SetCooldown(GetTime() - (60 - plan.recentlyBandaged), 60)
    return
  end
  local f = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if f then
    local ok, s, d = pcall(f, m.item)
    s, d = ok and tonumber(safe(s)), ok and tonumber(safe(d))
    if s and d and d > 1.5 then btn.cd:SetCooldown(s, d); return end
  end
  btn.cd:Clear()
end

-- Refresh the plan and the look. The macro only changes out of combat.
function Button:Update()
  if not holder then return end
  isDirty = false
  plan = FAID:Plan()
  local m = plan.main
  local combat = InCombatLockdown()
  if not combat then
    btn:SetAttribute("macrotext1", FAID:Macro(plan))
    local empty = not m and not plan.antivenom
    holder:SetShown(editing or not (empty and FAID:DB().hideEmpty))
  end
  btn.icon:SetTexture(m and FAID.ItemIcon(m.item) or FAID.ItemIcon(1251))
  btn.icon:SetDesaturated(not m)
  btn.count:SetText(m and FAID.Count(m.item) or "")
  -- badge: a cure that waits for the fight to end, or Alt for poison when
  -- the macro couldn't switch in combat
  local badge
  if plan.blocked then badge = "|cffff6b5bcombat|r"
  elseif combat and plan.kind == "poison" and btn.macroKind ~= "poison" then badge = "|cff7fd36bAlt|r" end
  btn.badge:SetText(badge or "")
  if not combat then btn.macroKind, btn.macroMain = plan.kind, m end
  glow(plan.kind and FAID.KIND_COLOR[plan.kind] or (plan.blocked and FAID.KIND_COLOR[plan.blocked]) or nil)
  sweep()
  if GameTooltip:IsOwned(btn) then tooltip(btn) end
end

function Button:Dirty() isDirty = true end

function Button:EnterCombat()
  if menu and menu:IsShown() then menu:Hide() end
end

---------------------------------------------------------------------------
-- Menu (out of combat only)
---------------------------------------------------------------------------

local function menuEntries()
  local out = {}
  for i = #FAID.BANDAGES, 1, -1 do
    local b = FAID.BANDAGES[i]
    local n = FAID.Count(b.item)
    if n > 0 then
      local usable = FAID.Usable(b.item)
      out[#out + 1] = { e = b, n = n, kind = "bandage",
        note = usable and ("heals %d"):format(b.heals) or ("needs First Aid %d"):format(b.skill), bad = not usable }
    end
  end
  for _, kind in ipairs(FAID.KINDS) do
    for _, c in ipairs(FAID.CURES[kind]) do
      local n = FAID.Count(c.item)
      if n > 0 then
        out[#out + 1] = { e = c, n = n, kind = kind,
          note = ("%s up to %d%s"):format(FAID.KIND_NAME[kind]:lower(), c.cap, c.noCombat and " · not in combat" or "") }
      end
    end
  end
  return out
end

local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", "ForeverFirstAidRow" .. i, menu, "SecureActionButtonTemplate")
  r:SetSize(MENU_W - 12, ROW_H - 2)
  r:SetPoint("TOPLEFT", 6, -22 - (i - 1) * ROW_H)
  r:RegisterForClicks("AnyUp", "AnyDown")
  r:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  r.icon = r:CreateTexture(nil, "ARTWORK"); r.icon:SetSize(20, 20); r.icon:SetPoint("LEFT", 2, 0)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1); r.name:SetJustifyH("LEFT")
  r.note = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.note:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, -1); r.note:SetJustifyH("LEFT")
  r.count = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.count:SetPoint("RIGHT", -4, 0)
  r.tick = r:CreateTexture(nil, "OVERLAY"); r.tick:SetSize(14, 14); r.tick:SetPoint("RIGHT", r.count, "LEFT", -4, 0)
  r.tick:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  r:SetScript("PostClick", function(self, button, down)
    if down then return end
    if self.kind == "bandage" and IsShiftKeyDown() then
      FAID:Char().prefer = self.e.item
      FAID:Print(("%s is the bandage the button uses now. /faid best goes back to your best."):format(FAID.ItemName(self.e)))
      Button:Dirty()
    end
    menu:Hide()
  end)
  r:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.e.item) end
    if self.kind == "bandage" then GameTooltip:AddLine("Shift-click: the button uses this bandage", 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local function openMenu()
  if InCombatLockdown() then FAID:Print("the menu opens after the fight. Alt-click still uses anti-venom."); return end
  if menu:IsShown() then menu:Hide(); return end
  local list = menuEntries()
  for i, x in ipairs(list) do
    local r = getRow(i)
    r.e, r.kind = x.e, x.kind
    r:SetAttribute("type1", "macro")
    r:SetAttribute("macrotext1", FAID.RowMacro(x.e.item))
    if x.kind == "bandage" then
      r:SetAttribute("shift-type1", "macro")
      r:SetAttribute("shift-macrotext1", "/stopmacro")
    else
      r:SetAttribute("shift-type1", nil)
    end
    r.icon:SetTexture(FAID.ItemIcon(x.e.item))
    r.name:SetText(FAID.ItemName(x.e))
    local col = x.kind ~= "bandage" and FAID.KIND_COLOR[x.kind]
    r.note:SetText(x.note)
    if x.bad then r.note:SetTextColor(1, 0.42, 0.36)
    elseif col then r.note:SetTextColor(col[1], col[2], col[3])
    else r.note:SetTextColor(0.6, 0.6, 0.6) end
    r.count:SetText(x.n)
    r.tick:SetShown(x.kind == "bandage" and plan.bandage == x.e)
    r:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide() end
  menu.empty:SetShown(#list == 0)
  menu:SetHeight(28 + math.max(1, #list) * ROW_H)
  menu:ClearAllPoints()
  menu:SetPoint("BOTTOM", holder, "TOP", 0, 6)
  menu:Show()
end

---------------------------------------------------------------------------
-- Edit Mode and /faid move
---------------------------------------------------------------------------

local function savePosition()
  local p, _, rp, x, y = holder:GetPoint()
  if p then FAID:DB().point = { p, "UIParent", rp, x, y } end
end

function Button:ApplyPosition()
  if not holder or InCombatLockdown() then return end
  local pt = FAID:DB().point
  holder:ClearAllPoints()
  holder:SetPoint(pt[1], UIParent, pt[3], pt[4], pt[5])
  holder:SetScale(FAID:DB().scale or 1)
end

local function enterEdit()
  if not holder or InCombatLockdown() then return end
  editing = true
  if menu then menu:Hide() end
  overlay:Show(); holder:Show()
end

local function exitEdit()
  if not holder or not editing then return end
  editing = false
  overlay:Hide()
  holder:StopMovingOrSizing()
  if not InCombatLockdown() then savePosition() end
  Button:Dirty()
end

function Button:ToggleMove()
  if InCombatLockdown() then FAID:Print("can't move it in combat."); return end
  if editing then exitEdit(); FAID:Print("locked.")
  else enterEdit(); FAID:Print("drag the button, then /faid move again to lock.") end
end

---------------------------------------------------------------------------
-- Build
---------------------------------------------------------------------------

function Button:Build()
  holder = CreateFrame("Frame", "ForeverFirstAidFrame", UIParent)
  holder:SetSize(SIZE + 12, SIZE + 12)
  holder:SetMovable(true); holder:SetClampedToScreen(true)
  holder:SetFrameStrata("MEDIUM")
  local bg = holder:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0.086, 0.10, 0.14, 0.85)

  btn = CreateFrame("Button", "ForeverFirstAidButton", holder, "SecureActionButtonTemplate")
  btn:SetSize(SIZE, SIZE)
  btn:SetPoint("CENTER")
  btn:RegisterForClicks("AnyUp", "AnyDown")
  btn:SetAttribute("type1", "macro")
  btn.edge = btn:CreateTexture(nil, "BACKGROUND", nil, 1)
  btn.edge:SetPoint("TOPLEFT", -1, 1); btn.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  btn.edge:SetColorTexture(0.24, 0.29, 0.43, 1)
  btn.icon = btn:CreateTexture(nil, "ARTWORK")
  btn.icon:SetAllPoints(); btn.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  btn.cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
  btn.cd:SetAllPoints()
  btn.count = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  btn.count:SetPoint("BOTTOMRIGHT", -2, 2)
  btn.badge = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  btn.badge:SetPoint("TOPLEFT", 2, -2)
  btn.glow = btn:CreateTexture(nil, "BACKGROUND")
  btn.glow:SetPoint("TOPLEFT", -7, 7); btn.glow:SetPoint("BOTTOMRIGHT", 7, -7)
  btn.glow:SetTexture("Interface\\Buttons\\WHITE8x8")
  btn.glow:SetAlpha(0)
  local ag = btn.glow:CreateAnimationGroup()
  local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0.25); a1:SetToAlpha(0.75); a1:SetDuration(0.6); a1:SetOrder(1)
  local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(0.75); a2:SetToAlpha(0.25); a2:SetDuration(0.6); a2:SetOrder(2)
  ag:SetLoopingType("REPEAT")
  btn.pulse = ag
  btn:SetScript("OnEnter", tooltip)
  btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
  btn:SetScript("PostClick", function(_, button, down)
    if down or editing then return end
    if button == "RightButton" then openMenu() end
  end)

  menu = CreateFrame("Frame", "ForeverFirstAidMenu", holder, "BackdropTemplate")
  menu:SetSize(MENU_W, 60)
  menu:SetFrameStrata("DIALOG")
  if menu.SetBackdrop then
    menu:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                       tile = true, tileSize = 16, edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    menu:SetBackdropColor(0.05, 0.06, 0.08, 0.96)
    menu:SetBackdropBorderColor(0.91, 0.76, 0.48, 1)
  end
  local title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  title:SetPoint("TOPLEFT", 8, -7)
  title:SetText("First aid")
  menu.empty = menu:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  menu.empty:SetPoint("TOPLEFT", 10, -26)
  menu.empty:SetText("No bandages or cures in your bags")
  menu:Hide()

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
  overlay:SetScript("OnDragStart", function() if not InCombatLockdown() then holder:StartMoving() end end)
  overlay:SetScript("OnDragStop", function() holder:StopMovingOrSizing(); if not InCombatLockdown() then savePosition() end end)
  local lbl = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lbl:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
  lbl:SetText("First Aid")
  overlay:Hide()

  Button:ApplyPosition()
  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Button)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Button)
  end
  -- updates come in bursts (UNIT_AURA); redraw at most 5 times a second,
  -- and once a second anyway for the cooldown text and the badge
  local since = 0
  C_Timer.NewTicker(0.2, function()
    since = since + 0.2
    if isDirty or since >= 1 then since = 0; FAID:Try("update", Button.Update, Button) end
  end)
  Button:Update()
end

function Button:Plan() return plan end
