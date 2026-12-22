-- Forever Poisons: the poison bar
-- Two icons, main hand and off hand: the poison on the weapon, its charges on
-- the icon, the time left under it, and an orange glow when it runs low.
--   Left-click   puts the same poison on that weapon again
--   Right-click  a small menu of the poisons in your bags; picking one applies
--                it and makes it that hand's left-click poison
--
-- Both icons and every menu entry are SecureActionButtons with a macro
-- ("/use <poison>" then "/use 16" or "/use 17"), so a click applies poison
-- without the addon calling anything protected. Secure buttons can only be
-- shown, hidden, moved or given a new macro out of combat: those changes
-- wait for PLAYER_REGEN_ENABLED. Icons, text and the glow update any time.
--
-- Positioning: joins Blizzard's Edit Mode, with /fpo move as a fallback.

local ADDON, ns = ...
local FPO = ns.FPO
local safe = FPO.safe

local Bar = {}
FPO.Bar = Bar

local SIZE, GAP, PAD, TIME_H = 36, 6, 6, 13
local MENU_MAX, ROW_H, MENU_W = 20, 22, 210
local THEME = {
  bg     = { 0.12, 0.085, 0.055, 0.75 },  -- same leather and gold as ForeverMetrics
  border = { 0.66, 0.51, 0.31, 0.95 },
}
local ORANGE = { 1, 0.55, 0.1 }

local holder, overlay, menu
local buttons = {}      -- [16], [17]
local entries = {}
local editing = false
local pending = false   -- secure changes waiting for combat to end
local states = {}       -- [slot] = latest WeaponState

---------------------------------------------------------------------------
-- Position and scale (saved in UIParent units, like Forever Buffs)
---------------------------------------------------------------------------

local function relScale()
  local a, b = holder:GetEffectiveScale(), UIParent:GetEffectiveScale()
  if not a or not b or b == 0 then return 1 end
  return a / b
end

function Bar:ApplyPosition()
  if not holder then return end
  if InCombatLockdown() then pending = true; Bar.positionPending = true; return end
  Bar.positionPending = false
  local db = FPO:DB()
  holder:SetScale(db.scale or 1)
  local p = db.point
  local rel = relScale()
  holder:ClearAllPoints()
  if p[3] == "BOTTOMLEFT" then
    holder:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[4] / rel, p[5] / rel)
  else
    holder:SetPoint(p[1], UIParent, p[3], p[4] / rel, p[5] / rel)
  end
end

local function savePosition()
  local cx, cy = holder:GetCenter()
  if not cx or not cy then return end
  local rel = relScale()
  FPO:DB().point = { "CENTER", "UIParent", "BOTTOMLEFT", math.floor(cx * rel + 0.5), math.floor(cy * rel + 0.5) }
  Bar:ApplyPosition()
end

---------------------------------------------------------------------------
-- Text
---------------------------------------------------------------------------

local function fmtTime(sec)
  sec = math.max(0, math.floor((sec or 0) + 0.5))
  if sec >= 60 then return ("%dm"):format(math.ceil(sec / 60)) end
  return ("%ds"):format(sec)
end

local function showTooltip(b)
  if editing then return end
  local st, slot = states[b.slot], b.slot
  GameTooltip:SetOwner(b, "ANCHOR_TOP")
  if st and st.weapon and GameTooltip.SetInventoryItem then
    pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", slot)
  else
    GameTooltip:SetText(FPO.HAND[slot], 1, 1, 1)
  end
  GameTooltip:AddLine(" ")
  if st and st.has then
    local name = st.poison and FPO:PoisonName(st.poison) or "Poison"
    local extra = (st.charges and st.charges > 0) and (", %d charges"):format(st.charges) or ""
    GameTooltip:AddLine(("%s: %s left%s"):format(name, FPO.FmtLeft(st.left), extra), 1, 0.82, 0)
  else
    GameTooltip:AddLine(("No poison on your %s"):format(FPO.HAND[slot]), 1, 0.42, 0.42)
  end
  if b.poison then
    local n = FPO:BagCount(b.poison.item)
    GameTooltip:AddLine(("Left-click: apply %s (%d in bags)"):format(FPO:PoisonName(b.poison), n), 0.5, 0.83, 0.42)
  end
  GameTooltip:AddLine("Right-click: choose a poison", 0.66, 0.6, 0.48)
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- The menu
---------------------------------------------------------------------------

local function hideMenu()
  if not menu or not menu:IsShown() then return end
  if InCombatLockdown() then return end
  menu:Hide()
end

local function makeEntry(i)
  local e = CreateFrame("Button", "ForeverPoisonsMenuEntry" .. i, menu, "SecureActionButtonTemplate")
  e:SetSize(MENU_W - 12, ROW_H)
  e:RegisterForClicks("AnyUp", "AnyDown")
  e:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  e.icon = e:CreateTexture(nil, "ARTWORK")
  e.icon:SetSize(ROW_H - 4, ROW_H - 4)
  e.icon:SetPoint("LEFT", 2, 0)
  e.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  e.check = e:CreateTexture(nil, "OVERLAY")
  e.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
  e.check:SetSize(16, 16)
  e.check:SetPoint("RIGHT", -2, 0)
  e.count = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  e.count:SetPoint("RIGHT", e.check, "LEFT", -2, 0)
  e.name = e:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  e.name:SetPoint("LEFT", e.icon, "RIGHT", 5, 0)
  e.name:SetPoint("RIGHT", e.count, "LEFT", -4, 0)
  e.name:SetJustifyH("LEFT")
  e.name:SetWordWrap(false)
  e:SetScript("PostClick", function(self, _, down)
    if down then return end
    if self.poison and self.slot then FPO:Remember(self.slot, self.poison) end
    hideMenu()
    FPO:Changed()
  end)
  e:Hide()
  return e
end

local function openMenu(b)
  if InCombatLockdown() then FPO:Print("the poison menu can't open in combat."); return end
  if menu:IsShown() and menu.slot == b.slot then menu:Hide(); return end
  local slot = b.slot
  local st = states[slot]
  local current = st and st.poison
  local c = FPO:Char()
  local rows = FPO:ListedPoisons(c, function(id) return FPO:BagCount(id) end)
  if current then
    local found = false
    for _, r in ipairs(rows) do if r.p == current then found = true end end
    if not found then table.insert(rows, 1, { p = current, have = FPO:BagCount(current.item) }) end
  end
  local n = 0
  for i = 1, MENU_MAX do
    local e, r = entries[i], rows[i]
    if r then
      n = i
      e.poison, e.slot = r.p, slot
      e.icon:SetTexture(FPO:ItemIcon(r.p.item))
      e.name:SetText(FPO:PoisonName(r.p))
      e.count:SetText(r.have)
      e.check:SetShown(r.p == current)
      e:SetAttribute("type", "macro")
      e:SetAttribute("macrotext", FPO:ApplyMacro(r.p, slot))
      if r.have > 0 then
        e:Enable(); e.icon:SetDesaturated(false); e.name:SetTextColor(1, 1, 1); e.count:SetTextColor(1, 1, 1)
      else
        e:Disable(); e.icon:SetDesaturated(true); e.name:SetTextColor(0.5, 0.5, 0.5); e.count:SetTextColor(0.5, 0.5, 0.5)
      end
      e:ClearAllPoints()
      e:SetPoint("TOPLEFT", menu, "TOPLEFT", 6, -22 - (i - 1) * ROW_H)
      e:Show()
    else
      e.poison = nil
      e:SetAttribute("type", nil)
      e:SetAttribute("macrotext", nil)
      e:Hide()
    end
  end
  menu.title:SetText(n > 0 and ("Poison for your %s"):format(FPO.HAND[slot]) or "No poisons in your bags")
  menu:SetSize(MENU_W, 28 + math.max(n, 0) * ROW_H)
  menu.slot = slot
  menu:ClearAllPoints()
  local _, y = b:GetCenter()
  if y and y > UIParent:GetHeight() / 2 then
    menu:SetPoint("TOP", b, "BOTTOM", 0, -TIME_H - 4)
  else
    menu:SetPoint("BOTTOM", b, "TOP", 0, 4)
  end
  menu:Show()
end

local function buildMenu()
  menu = CreateFrame("Frame", "ForeverPoisonsMenu", UIParent, "BackdropTemplate")
  menu:SetFrameStrata("DIALOG")
  menu:SetClampedToScreen(true)
  menu:EnableMouse(true)
  if menu.SetBackdrop then
    menu:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    menu:SetBackdropColor(0.08, 0.06, 0.04, 0.95)
    menu:SetBackdropBorderColor(THEME.border[1], THEME.border[2], THEME.border[3], 1)
  end
  menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  menu.title:SetPoint("TOPLEFT", 8, -7)
  for i = 1, MENU_MAX do entries[i] = makeEntry(i) end
  -- Closes when the mouse has been away for a few seconds, or with Escape
  local away = 0
  menu:SetScript("OnUpdate", function(self, elapsed)
    local over = self:IsMouseOver(8, -8, -8, 8) or (holder and holder:IsMouseOver())
    away = over and 0 or (away + elapsed)
    if away > 3 then away = 0; hideMenu() end
  end)
  menu:SetScript("OnShow", function() away = 0 end)
  tinsert(UISpecialFrames, "ForeverPoisonsMenu")
  menu:Hide()
end

---------------------------------------------------------------------------
-- Bar buttons
---------------------------------------------------------------------------

local function makeButton(slot)
  local b = CreateFrame("Button", slot == 16 and "ForeverPoisonsMainHand" or "ForeverPoisonsOffHand", holder, "SecureActionButtonTemplate")
  b.slot = slot
  b:SetSize(SIZE, SIZE)
  -- AnyDown too, so it works whichever way "cast on key down" is set
  b:RegisterForClicks("AnyUp", "AnyDown")

  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  b.edge:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.9)

  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")

  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)

  b.time = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  b.time:SetPoint("TOP", b, "BOTTOM", 0, -1)

  -- Orange pulse when low
  b.glow = b:CreateTexture(nil, "OVERLAY")
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3])
  b.glow:SetSize(SIZE * 1.9, SIZE * 1.9)
  b.glow:SetPoint("CENTER")
  b.glow:SetAlpha(0)
  local ag = b.glow:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(0.25); a:SetToAlpha(0.95); a:SetDuration(0.8)
  if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
  b.pulse = ag

  -- Left-click is the secure macro ("type1"); right-click has no secure
  -- action, so PostClick opens our menu instead.
  b:SetScript("PostClick", function(self, button, down)
    if down or button ~= "RightButton" or editing then return end
    openMenu(self)
  end)
  b:SetScript("OnEnter", showTooltip)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Icons, text, glow: safe in combat
local function paint(b)
  local st = states[b.slot] or {}
  local p = st.poison or b.poison
  if editing then
    b.icon:SetTexture(FPO:ItemIcon(b.slot == 16 and 6947 or 2892))
    b.icon:SetDesaturated(false)
    b.count:SetText(b.slot == 16 and "60" or "")
    b.time:SetText("28m"); b.time:SetTextColor(1, 0.82, 0)
    b.pulse:Stop(); b.glow:SetAlpha(0)
    return
  end
  b.icon:SetTexture(p and FPO:ItemIcon(p.item) or (st.weapon and safe(GetInventoryItemTexture("player", b.slot))) or "Interface\\Icons\\Ability_Poisons")
  if st.has then
    b.icon:SetDesaturated(false)
    b.count:SetText((st.charges and st.charges > 0) and st.charges or "")
    b.time:SetText(st.left and fmtTime(st.left) or "")
    local low = FPO:IsLow(st)
    if low then
      b.time:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
      if not b.pulse:IsPlaying() then b.pulse:Play() end
    else
      b.time:SetTextColor(1, 0.82, 0)
      b.pulse:Stop(); b.glow:SetAlpha(0)
    end
  else
    b.icon:SetDesaturated(true)
    b.count:SetText("")
    b.time:SetText("off"); b.time:SetTextColor(1, 0.42, 0.42)
    b.pulse:Stop(); b.glow:SetAlpha(0)
  end
end

local function setMacro(b, p)
  b.poison = p
  b:SetAttribute("type", nil)
  b:SetAttribute("type1", p and "macro" or nil)
  b:SetAttribute("macrotext1", p and FPO:ApplyMacro(p, b.slot) or nil)
  b.macroFor = p
end

-- Secure part: which buttons show, where, and what left-click does.
-- Out of combat only.
local function applySecure()
  if InCombatLockdown() then pending = true; return end
  pending = false
  if Bar.positionPending then Bar:ApplyPosition() end
  local show = editing or FPO:GetSetting("showBar")
  local list = {}
  for _, slot in ipairs(FPO.SLOTS) do
    local b, st = buttons[slot], states[slot] or {}
    if editing or st.weapon then
      list[#list + 1] = b
      local p = FPO:ClickPoison(slot, st)
      if p ~= b.macroFor then setMacro(b, p) end
      b:Show()
    else
      setMacro(b, nil)
      b:Hide()
    end
  end
  for i, b in ipairs(list) do
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD + (i - 1) * (SIZE + GAP), -PAD)
  end
  local n = math.max(#list, 1)
  holder:SetSize(PAD * 2 + n * SIZE + (n - 1) * GAP, PAD * 2 + SIZE + TIME_H)
  if show and #list > 0 then holder:Show() else holder:Hide(); hideMenu() end
end

local function readStates()
  for _, slot in ipairs(FPO.SLOTS) do
    local st = FPO:WeaponState(slot)
    states[slot] = st
    -- What's on a hand now is what left-click puts back once it wears off
    if st.poison then FPO:Remember(slot, st.poison) end
  end
end

-- Full update (bags, gear, settings changed)
function Bar:Update()
  if not holder then return end
  readStates()
  applySecure()
  for _, slot in ipairs(FPO.SLOTS) do paint(buttons[slot]) end
end

-- Once a second: countdowns, glow, alerts. In combat only visuals change.
function Bar:Tick()
  if not holder then return end
  local old = {}
  for slot, st in pairs(states) do old[slot] = st end
  readStates()
  FPO:CheckAlerts(states)
  local secure = false
  for _, slot in ipairs(FPO.SLOTS) do
    local st, o = states[slot], old[slot] or {}
    if st.weapon ~= o.weapon or st.has ~= o.has or st.poison ~= o.poison then secure = true end
    paint(buttons[slot])
  end
  if secure then applySecure() end
end

function Bar:EnterCombat()
  -- Last moment before the lockdown: close the menu (it holds secure buttons)
  if menu and menu:IsShown() then menu:Hide() end
end

function Bar:AfterCombat()
  if pending or Bar.positionPending then Bar:Update() end
end

---------------------------------------------------------------------------
-- Edit Mode and /fpo move
---------------------------------------------------------------------------

local function enterEdit()
  if not holder or InCombatLockdown() then return end
  editing = true
  hideMenu()
  overlay:Show()
  Bar:Update()
end

local function exitEdit()
  if not holder or not editing then return end
  editing = false
  overlay:Hide()
  holder:StopMovingOrSizing()
  if not InCombatLockdown() then savePosition() end
  Bar:Update()
end

function Bar:ToggleMove()
  if not holder then return end
  if InCombatLockdown() then FPO:Print("can't move the bar in combat."); return end
  if editing then
    exitEdit(); FPO:Print("bar locked.")
  else
    enterEdit(); FPO:Print("drag the box, then /fpo move again to lock.")
  end
end

---------------------------------------------------------------------------
-- Build (from Core on PLAYER_LOGIN, rogues only)
---------------------------------------------------------------------------

function Bar:Build()
  holder = CreateFrame("Frame", "ForeverPoisonsBar", UIParent, "BackdropTemplate")
  holder:SetFrameStrata("MEDIUM")
  holder:SetClampedToScreen(true)
  holder:SetMovable(true)
  holder:SetSize(PAD * 2 + SIZE * 2 + GAP, PAD * 2 + SIZE + TIME_H)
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

  for _, slot in ipairs(FPO.SLOTS) do buttons[slot] = makeButton(slot) end
  buildMenu()

  -- Edit Mode box: blue, above the buttons, takes the drag
  overlay = CreateFrame("Frame", nil, holder, "BackdropTemplate")
  overlay:SetPoint("TOPLEFT", -3, 3); overlay:SetPoint("BOTTOMRIGHT", 3, -3)
  overlay:SetFrameLevel(holder:GetFrameLevel() + 20)
  if overlay.SetBackdrop then
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    overlay:SetBackdropColor(0.1, 0.45, 0.85, 0.25)
    overlay:SetBackdropBorderColor(0.3, 0.65, 1, 0.9)
  end
  overlay:EnableMouse(true)
  overlay:RegisterForDrag("LeftButton")
  overlay:SetScript("OnDragStart", function() if not InCombatLockdown() then holder:StartMoving() end end)
  overlay:SetScript("OnDragStop", function()
    holder:StopMovingOrSizing()
    if not InCombatLockdown() then savePosition() end
  end)
  local lbl = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lbl:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
  lbl:SetText("Forever Poisons")
  overlay:Hide()

  holder:Hide()
  Bar:ApplyPosition()

  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Bar)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Bar)
  end
  FPO:OnSetting("showBar", function() Bar:Update() end)
  FPO:OnSetting("lowMinutes", function() Bar:Update() end)
  FPO:OnSetting("lowCharges", function() Bar:Update() end)
  Bar:Update()
end
