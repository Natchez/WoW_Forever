-- Forever Totems: the /ftotem window
-- Layout, size and switches from FTO.SETTINGS, your totem sets (Solo, Duo,
-- Dungeon) with a picker per element, and buttons for hotkeys and moving.

local ADDON, ns = ...
local FTO = ns.FTO

local Options = {}
FTO.Options = Options

local W, ROW = 360, 26
local win
local refreshers = {}

local function refresh()
  for _, fn in ipairs(refreshers) do FTO:Try("options refresh", fn) end
end

local function choiceLabel(s, v)
  for _, c in ipairs(s.choices) do if c[1] == v then return c[2] end end
  return tostring(v)
end

local function nextChoice(s, v)
  for i, c in ipairs(s.choices) do
    if c[1] == v then return s.choices[i % #s.choices + 1][1] end
  end
  return s.choices[1][1]
end

local function button(parent, text, w)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 120, 22)
  b:SetText(text)
  return b
end

local function build()
  win = CreateFrame("Frame", "ForeverTotemsOptions", UIParent, "BackdropTemplate")
  win:SetSize(W, 100)
  win:SetPoint("CENTER", 0, 80)
  win:SetFrameStrata("DIALOG")
  win:SetMovable(true); win:EnableMouse(true); win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  win:SetClampedToScreen(true)
  if win.SetBackdrop then
    win:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                      tile = true, tileSize = 16, edgeSize = 14, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
    win:SetBackdropColor(0.07, 0.08, 0.11, 0.96)
    win:SetBackdropBorderColor(0.3, 0.4, 0.6, 1)
  end
  tinsert(UISpecialFrames, "ForeverTotemsOptions")
  local title = win:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", 14, -12)
  title:SetText("Forever Totems")
  local close = CreateFrame("Button", nil, win, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)

  local y = -40
  local function section(text)
    local fs = win:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    fs:SetPoint("TOPLEFT", 14, y)
    fs:SetText(text)
    y = y - 22
  end

  -- Totem set: three set buttons, then a picker per element
  section("Totem set")
  local setBtns = {}
  for i, n in ipairs(FTO.SET_NAMES) do
    local b = button(win, n, 96)
    b:SetPoint("TOPLEFT", 14 + (i - 1) * 104, y)
    b:SetScript("OnClick", function() FTO:UseSet(n); refresh() end)
    setBtns[i] = b
  end
  table.insert(refreshers, function()
    local cur = FTO:Char().active
    for i, n in ipairs(FTO.SET_NAMES) do
      local fs = setBtns[i]:GetFontString()
      if fs then fs:SetTextColor(n == cur and 1 or 0.6, n == cur and 0.82 or 0.6, n == cur and 0 or 0.6) end
    end
  end)
  y = y - ROW - 4
  for _, e in ipairs(FTO.ELEMENTS) do
    local lbl = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("TOPLEFT", 18, y - 4)
    lbl:SetText(e.name)
    lbl:SetTextColor(e.color[1], e.color[2], e.color[3])
    local prev = button(win, "<", 24); prev:SetPoint("TOPLEFT", 84, y)
    local icon = win:CreateTexture(nil, "ARTWORK"); icon:SetSize(20, 20); icon:SetPoint("LEFT", prev, "RIGHT", 6, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local name = win:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0); name:SetWidth(170); name:SetJustifyH("LEFT")
    local nxt = button(win, ">", 24); nxt:SetPoint("TOPRIGHT", -14, y)
    prev:SetScript("OnClick", function() FTO:CycleSetTotem(e.key, -1); refresh() end)
    nxt:SetScript("OnClick", function() FTO:CycleSetTotem(e.key, 1); refresh() end)
    table.insert(refreshers, function()
      local t = FTO:SetTotem(e.key)
      icon:SetTexture(t and FTO:SpellIcon(t) or nil)
      name:SetText(t and t.short or ("none yet (first at level %d)"):format(e.key == "air" and 30 or 10))
    end)
    y = y - ROW
  end

  -- Settings
  y = y - 6
  section("Look")
  for _, s in ipairs(FTO.SETTINGS) do
    if s.choices then
      local lbl = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      lbl:SetPoint("TOPLEFT", 18, y - 4)
      lbl:SetText(s.label)
      local b = button(win, "", 130)
      b:SetPoint("TOPRIGHT", -14, y)
      b:SetScript("OnClick", function()
        if InCombatLockdown() then FTO:Print("change this after the fight."); return end
        FTO:SetSetting(s.key, nextChoice(s, FTO:GetSetting(s.key))); refresh()
      end)
      table.insert(refreshers, function() b:SetText(choiceLabel(s, FTO:GetSetting(s.key))) end)
      y = y - ROW
    else
      local cb = CreateFrame("CheckButton", nil, win, "UICheckButtonTemplate")
      cb:SetSize(24, 24)
      cb:SetPoint("TOPLEFT", 12, y)
      local lbl = win:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
      lbl:SetPoint("LEFT", cb, "RIGHT", 4, 0)
      lbl:SetWidth(W - 60); lbl:SetJustifyH("LEFT")
      lbl:SetText(s.label)
      cb:SetScript("OnClick", function(self)
        if InCombatLockdown() then self:SetChecked(FTO:GetSetting(s.key)); FTO:Print("change this after the fight."); return end
        FTO:SetSetting(s.key, self:GetChecked() and true or false)
      end)
      table.insert(refreshers, function() cb:SetChecked(FTO:GetSetting(s.key) and true or false) end)
      y = y - ROW + 2
      if s.hint then
        local h = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
        h:SetPoint("TOPLEFT", 40, y + 4)
        h:SetText(s.hint)
        y = y - 12
      end
    end
  end

  -- Buttons
  y = y - 8
  local keys = button(win, "Set hotkeys", 104)
  keys:SetPoint("TOPLEFT", 14, y)
  keys:SetScript("OnClick", function() win:Hide(); FTO.Keys:ToggleBindMode(true) end)
  local move = button(win, "Move", 104)
  move:SetPoint("LEFT", keys, "RIGHT", 8, 0)
  move:SetScript("OnClick", function() FTO.Layouts:ToggleMove() end)
  -- closing the options locks the totems again
  win:HookScript("OnHide", function()
    if FTO.Layouts:Editing() then FTO.Layouts:ToggleMove() end
  end)
  local reset = button(win, "Reset spot", 104)
  reset:SetPoint("LEFT", move, "RIGHT", 8, 0)
  reset:SetScript("OnClick", function() SlashCmdList.FOREVERTOTEMS("reset") end)
  y = y - 30
  local note = win:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  note:SetPoint("TOPLEFT", 14, y)
  note:SetWidth(W - 28); note:SetJustifyH("LEFT")
  note:SetText("Set hotkeys: hover any totem and press a key. A key on a set slot follows your set; a key on a totem in a list always casts that totem. Also under Key Bindings > AddOns.")
  y = y - 40
  win:SetHeight(-y + 8)
  FTO:OnChanged(function() if win:IsShown() then refresh() end end)
  win:SetScript("OnShow", refresh)
  win:Hide()
end

function Options:Toggle()
  if not win then build() end
  if win:IsShown() then win:Hide() else win:Show() end
end
