-- Forever Mage: the travel popup and the minimap button
--
-- A small movable box of teleport and portal buttons for your faction's
-- cities, with your rune counts. Spells you know are clickable; ones you
-- haven't learned are greyed with "learn at N" (or "at your trainer" once
-- you're the level). Opened by the minimap button, a key binding
-- (Key Bindings > AddOns > Forever Mage) or /fmage travel.
--
-- Every city button is a SecureActionButton (type "spell"), so the popup is
-- protected: it can't open, close or move in combat, and which spells are
-- clickable is only updated out of combat (queued for PLAYER_REGEN_ENABLED).
-- Rune counts and the duo glow update any time.
--
-- Positioning: joins Blizzard's Edit Mode, with /fmage move as a fallback.
-- The minimap button is dragged around the minimap's edge.

local ADDON, ns = ...
local FMG = ns.FMG
local safe = FMG.safe

local Travel = {}
FMG.Travel = Travel

local W, PAD, ROW_H, PORTAL_H = 210, 8, 26, 22
local THEME = {
  bg     = { 0.086, 0.10, 0.14, 0.95 },
  border = { 0.24, 0.29, 0.43, 0.95 },
  dim    = { 0.60, 0.65, 0.77 },
  blue   = { 0.56, 0.71, 1.0 },
  grey   = { 0.49, 0.53, 0.65 },
}

local popup, overlay, mini
local teleports, portals = {}, {}   -- buttons
local editing = false
local pending = false

---------------------------------------------------------------------------
-- Which cities
---------------------------------------------------------------------------

function FMG:Faction()
  local f = safe(UnitFactionGroup and UnitFactionGroup("player"))
  if f == "Alliance" then return "Alliance" end
  return "Horde"
end

-- Teleports or portals for your faction, each with known / locked state
function FMG:TravelList(list, level, known)
  level = level or FMG:Level()
  known = known or function(id) return FMG:Known(id) end
  local out, faction = {}, FMG:Faction()
  for _, t in ipairs(list) do
    if t.faction == faction then
      out[#out + 1] = { t = t, known = known(t.spell) and true or false, canLearn = level >= t.level }
    end
  end
  return out
end

-- Right-hand text of a city button
function FMG:TravelNote(e, isPortal)
  if e.known then return "" end -- casting takes 10 sec; nothing an addon can do makes it instant
  if e.canLearn then return "at your trainer" end
  return ("learn at %d"):format(e.t.level)
end

---------------------------------------------------------------------------
-- Glow
---------------------------------------------------------------------------

local function addGlow(owner, pad)
  local g = owner:CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  g:SetBlendMode("ADD")
  g:SetVertexColor(THEME.blue[1], THEME.blue[2], THEME.blue[3])
  g:SetPoint("TOPLEFT", -pad, pad); g:SetPoint("BOTTOMRIGHT", pad, -pad)
  g:SetAlpha(0)
  local ag = g:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(0.2); a:SetToAlpha(0.95); a:SetDuration(0.7)
  owner.glow, owner.pulse = g, ag
end

local function setGlow(owner, on)
  if not owner or not owner.pulse then return end
  if on then
    if not owner.pulse:IsPlaying() then owner.pulse:Play() end
  else
    owner.pulse:Stop(); owner.glow:SetAlpha(0)
  end
end

---------------------------------------------------------------------------
-- Position (saved in UIParent units, like the poison bar)
---------------------------------------------------------------------------

function Travel:ApplyPosition()
  if mini then Travel:PlaceMinimap() end
  if not popup then return end
  if InCombatLockdown() then pending = true; Travel.positionPending = true; return end
  Travel.positionPending = false
  local p = FMG:DB().point
  popup:ClearAllPoints()
  if p[3] == "BOTTOMLEFT" then
    popup:SetPoint("CENTER", UIParent, "BOTTOMLEFT", p[4], p[5])
  else
    popup:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  end
end

local function savePosition()
  local cx, cy = popup:GetCenter()
  if not cx or not cy then return end
  FMG:DB().point = { "CENTER", "UIParent", "BOTTOMLEFT", math.floor(cx + 0.5), math.floor(cy + 0.5) }
  Travel:ApplyPosition()
end

---------------------------------------------------------------------------
-- City buttons
---------------------------------------------------------------------------

local function makeCity(name, isPortal)
  local b = CreateFrame("Button", name, popup, "SecureActionButtonTemplate")
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.isPortal = isPortal
  local bg = b:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0.12, 0.145, 0.21, 0.95)
  b.bg = bg
  b:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
  if isPortal then
    b:SetSize((W - PAD * 2 - 8) / 3, PORTAL_H)
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.name:SetPoint("CENTER")
    b.name:SetWidth((W - PAD * 2 - 8) / 3 - 4); b.name:SetWordWrap(false)
  else
    b:SetSize(W - PAD * 2, ROW_H)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(ROW_H - 6, ROW_H - 6)
    b.icon:SetPoint("LEFT", 3, 0)
    b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    b.note = b:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    b.note:SetPoint("RIGHT", -6, 0)
    b.note:SetTextColor(THEME.dim[1], THEME.dim[2], THEME.dim[3])
    b.name = b:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    b.name:SetPoint("LEFT", b.icon, "RIGHT", 6, 0)
    b.name:SetPoint("RIGHT", b.note, "LEFT", -4, 0)
    b.name:SetJustifyH("LEFT"); b.name:SetWordWrap(false)
  end
  b:SetScript("OnEnter", function(self)
    if editing or not self.e then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, self.e.t.spell)
    else GameTooltip:SetText(FMG:SpellName(self.e.t.spell, self.e.t.city), 1, 1, 1) end
    if not self.e.known then GameTooltip:AddLine(FMG:TravelNote(self.e, isPortal), 1, 0.42, 0.42) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Close after a cast starts (out of combat; a protected box can't hide in it)
  b:SetScript("PostClick", function(self, _, down)
    if down or editing or not self.spellFor then return end
    if not InCombatLockdown() then popup:Hide() end
  end)
  return b
end

local function setSpell(b, spell)
  if b.spellFor == spell then return end
  b:SetAttribute("type", spell and "spell" or nil)
  b:SetAttribute("spell", spell)
  b.spellFor = spell
end

---------------------------------------------------------------------------
-- Update: secure part out of combat, paint any time
---------------------------------------------------------------------------

local lists = {}

function Travel:ApplySecure()
  if not popup then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  if Travel.positionPending then Travel:ApplyPosition() end
  lists.tele = FMG:TravelList(FMG.TELEPORTS)
  lists.portal = FMG:TravelList(FMG.PORTALS)
  for i, b in ipairs(teleports) do
    local e = lists.tele[i]
    b.e = e
    setSpell(b, (e and e.known and not editing) and e.t.spell or nil)
    b:SetShown(e ~= nil)
  end
  for i, b in ipairs(portals) do
    local e = lists.portal[i]
    b.e = e
    setSpell(b, (e and e.known and not editing) and e.t.spell or nil)
    b:SetShown(e ~= nil)
  end
end

local function paintCity(b)
  local e = b.e
  if not e then return end
  b.name:SetText(FMG:CityName(e.t))
  local on = e.known
  if b.icon then
    b.icon:SetTexture(FMG:SpellIcon(e.t.spell))
    b.icon:SetDesaturated(not on)
    b.note:SetText(FMG:TravelNote(e, false))
  end
  if on then b.name:SetTextColor(1, 1, 1); b.bg:SetColorTexture(0.12, 0.145, 0.21, 0.95)
  else b.name:SetTextColor(THEME.grey[1], THEME.grey[2], THEME.grey[3]); b.bg:SetColorTexture(0.10, 0.11, 0.15, 0.8) end
end

local function runes(n) return n == 1 and "1 rune" or ("%d runes"):format(n) end

function Travel:Paint()
  if mini then setGlow(mini, FMG:Glowing("travel")) end
  if not popup then return end
  local level = FMG:Level()
  popup.teleRunes:SetText(runes(FMG:BagCount(FMG.RUNE_TELEPORT)))
  if level < FMG.PORTAL_LEVEL then
    popup.portalRunes:SetText(("level %d"):format(FMG.PORTAL_LEVEL))
    popup.portalLabel:SetTextColor(THEME.grey[1], THEME.grey[2], THEME.grey[3])
  else
    popup.portalRunes:SetText(runes(FMG:BagCount(FMG.RUNE_PORTALS)))
    popup.portalLabel:SetTextColor(0.81, 0.88, 1)
  end
  for _, b in ipairs(teleports) do paintCity(b) end
  for _, b in ipairs(portals) do paintCity(b) end
  setGlow(popup, FMG:Glowing("travel"))
end

function Travel:Update()
  Travel:ApplySecure()
  Travel:Paint()
  if mini then
    local want = FMG:GetSetting("minimap") and true or false
    mini:SetShown(want)
  end
end

function Travel:AfterCombat()
  if pending or Travel.positionPending then Travel:Update() end
end

-- For tests
function Travel:Pending() return pending end
function Travel:Buttons() return teleports, portals end

---------------------------------------------------------------------------
-- Open and close
---------------------------------------------------------------------------

function Travel:Toggle()
  if not popup then return end
  if InCombatLockdown() then
    FMG:Print("the travel popup can't open or close in combat.")
    return
  end
  if popup:IsShown() and not editing then popup:Hide()
  else popup:Show(); Travel:Update() end
end

function Travel:IsShown() return popup and popup:IsShown() or false end

---------------------------------------------------------------------------
-- Minimap button: drag it around the minimap's edge
---------------------------------------------------------------------------

function Travel:PlaceMinimap()
  if not mini then return end
  local a = math.rad(FMG:DB().minimapAngle or FMG.DEFAULTS.minimapAngle)
  local r = ((Minimap and Minimap:GetWidth()) or 140) / 2 + 10
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap or UIParent, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

local function buildMinimap()
  if not Minimap then return end
  mini = CreateFrame("Button", "ForeverMageMinimapButton", Minimap)
  mini:SetSize(31, 31)
  mini:SetFrameStrata("MEDIUM")
  mini:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:RegisterForDrag("LeftButton")
  mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = mini:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("TOPLEFT", 7, -5)
  icon:SetTexture(FMG:SpellIcon(FMG:Faction() == "Alliance" and 3561 or 3567))
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = mini:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  addGlow(mini, 2)
  mini:SetScript("OnClick", function(_, button)
    if button == "RightButton" then FMG:TogglePanel() else Travel:Toggle() end
  end)
  mini:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale() or 1
      if not mx or not cx then return end
      FMG:DB().minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      Travel:PlaceMinimap()
    end)
  end)
  mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Forever Mage", 1, 1, 1)
    GameTooltip:AddLine("Left-click: teleports and portals", 0.5, 0.83, 0.42)
    GameTooltip:AddLine("Right-click: the Mage Kit window", 0.5, 0.83, 0.42)
    GameTooltip:AddLine("Drag to move around the minimap", 0.66, 0.6, 0.48)
    if FMG:Glowing("travel") then GameTooltip:AddLine("Your duo partner asked for a port", 0.56, 0.71, 1) end
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
  Travel:PlaceMinimap()
  mini:SetShown(FMG:GetSetting("minimap") and true or false)
end

---------------------------------------------------------------------------
-- Edit Mode and /fmage move
---------------------------------------------------------------------------

local function enterEdit()
  if not popup or InCombatLockdown() then return end
  editing = true
  overlay:Show()
  popup:Show()
  Travel:Update()
end

local function exitEdit()
  if not popup or not editing then return end
  editing = false
  overlay:Hide()
  popup:StopMovingOrSizing()
  if not InCombatLockdown() then
    savePosition()
    popup:Hide()
  end
  Travel:Update()
end

function Travel:ToggleMove()
  if not popup then return end
  if InCombatLockdown() then FMG:Print("can't move the travel popup in combat."); return end
  if editing then
    exitEdit(); FMG:Print("travel popup locked.")
  else
    enterEdit(); FMG:Print("drag the box, then /fmage move again to lock.")
  end
end

---------------------------------------------------------------------------
-- Build (from Core on PLAYER_LOGIN, mages only)
---------------------------------------------------------------------------

function Travel:Build()
  popup = CreateFrame("Frame", "ForeverMageTravel", UIParent, "BackdropTemplate")
  popup:SetFrameStrata("DIALOG")
  popup:SetClampedToScreen(true)
  popup:SetMovable(true)
  popup:EnableMouse(true)
  popup:RegisterForDrag("LeftButton")
  popup:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
  popup:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    if not InCombatLockdown() then savePosition() end
  end)
  if popup.SetBackdrop then
    popup:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    popup:SetBackdropColor(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
    popup:SetBackdropBorderColor(THEME.border[1], THEME.border[2], THEME.border[3], THEME.border[4])
  end
  addGlow(popup, 6)

  local title = popup:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", PAD, -PAD)
  title:SetText("Mage Kit")
  local close = CreateFrame("Button", nil, popup, "UIPanelCloseButton")
  close:SetSize(22, 22)
  close:SetPoint("TOPRIGHT", 1, 1)
  close:SetScript("OnClick", function() Travel:Toggle() end)

  local y = -PAD - 18
  local tl = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tl:SetPoint("TOPLEFT", PAD, y); tl:SetText("Teleport"); tl:SetTextColor(0.81, 0.88, 1)
  popup.teleRunes = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  popup.teleRunes:SetPoint("TOPRIGHT", -PAD, y)
  popup.teleRunes:SetTextColor(THEME.dim[1], THEME.dim[2], THEME.dim[3])
  y = y - 14
  for i = 1, 3 do
    local b = makeCity("ForeverMageTeleport" .. i, false)
    b:SetPoint("TOPLEFT", PAD, y)
    teleports[i] = b
    y = y - ROW_H - 3
  end
  y = y - 4
  popup.portalLabel = popup:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  popup.portalLabel:SetPoint("TOPLEFT", PAD, y); popup.portalLabel:SetText("Portal")
  popup.portalRunes = popup:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  popup.portalRunes:SetPoint("TOPRIGHT", -PAD, y)
  popup.portalRunes:SetTextColor(THEME.dim[1], THEME.dim[2], THEME.dim[3])
  y = y - 14
  for i = 1, 3 do
    local b = makeCity("ForeverMagePortal" .. i, true)
    b:SetPoint("TOPLEFT", PAD + (i - 1) * ((W - PAD * 2 - 8) / 3 + 4), y)
    portals[i] = b
  end
  y = y - PORTAL_H - PAD
  popup:SetSize(W, -y)

  -- Edit Mode box: blue, above the buttons, takes the drag
  overlay = CreateFrame("Frame", nil, popup, "BackdropTemplate")
  overlay:SetPoint("TOPLEFT", -3, 3); overlay:SetPoint("BOTTOMRIGHT", 3, -3)
  overlay:SetFrameLevel((popup:GetFrameLevel() or 1) + 20)
  if overlay.SetBackdrop then
    overlay:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 2 })
    overlay:SetBackdropColor(0.1, 0.45, 0.85, 0.25)
    overlay:SetBackdropBorderColor(0.3, 0.65, 1, 0.9)
  end
  overlay:EnableMouse(true)
  overlay:RegisterForDrag("LeftButton")
  overlay:SetScript("OnDragStart", function() if not InCombatLockdown() then popup:StartMoving() end end)
  overlay:SetScript("OnDragStop", function()
    popup:StopMovingOrSizing()
    if not InCombatLockdown() then savePosition() end
  end)
  local lbl = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lbl:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
  lbl:SetText("Forever Mage travel")
  overlay:Hide()

  popup:Hide()
  Travel:ApplyPosition()
  buildMinimap()

  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Travel)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Travel)
  end
  FMG:OnSetting("minimap", function() Travel:Update() end)
  Travel:Update()
end
