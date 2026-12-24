-- Forever Poisons: the /fpo window
--   Restock: each poison you know or carry, how many are in your bags, how
--            many to keep (- / + in steps of 5, 0 = off) and how many that
--            means making; the materials in your bags; one line saying what
--            it makes and what the materials cost; and one button that walks
--            through it: buy the materials at a vendor, then craft each batch.
--   Tabs:    your other rogues (their saved counts and targets) and Options.
--
-- No secure frames live here, so the window can open and close in combat.
-- Buying and crafting wait until the fight is over.

local ADDON, ns = ...
local FPO = ns.FPO
local safe = FPO.safe

local Panel = {}
FPO.Panel = Panel

local W = 380
local ROW_H, MAX_ROWS = 20, 14
local THEME = {
  bg     = { 0.12, 0.085, 0.055, 0.95 },
  border = { 0.66, 0.51, 0.31, 0.95 },
  gold   = { 0.91, 0.76, 0.48 },
  dim    = { 0.66, 0.6, 0.48 },
}

local frame
local view = { tab = "restock", key = nil } -- key = character shown
local rows, matIcons, tabs, optionRows = {}, {}, {}, {}
local restockPage, optionsPage
local autoOpened, docked = false, false

---------------------------------------------------------------------------
-- Small widgets
---------------------------------------------------------------------------

local function text(parent, font, r, g, b)
  local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
  if r then fs:SetTextColor(r, g, b) end
  return fs
end

local function smallButton(parent, label, w, h)
  local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
  b:SetSize(w or 20, h or 18)
  b:SetText(label)
  local fs = b:GetFontString()
  if fs then fs:SetFontObject("GameFontHighlightSmall") end
  return b
end

---------------------------------------------------------------------------
-- Position
---------------------------------------------------------------------------

local function applyPoint()
  local p = FPO:DB().panelPoint
  frame:ClearAllPoints()
  if p then frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
end

local function savePoint()
  local p, _, rp, x, y = frame:GetPoint(1)
  if not p then return end
  FPO:DB().panelPoint = { p, "UIParent", rp, math.floor(x + 0.5), math.floor(y + 0.5) }
end

---------------------------------------------------------------------------
-- Which character is shown
---------------------------------------------------------------------------

local function shownKey() return view.key or FPO.me end
local function isMe() return shownKey() == FPO.me end

local function counter()
  if isMe() then return function(id) return FPO:BagCount(id) end end
  local c = FPO:Char(shownKey())
  return function(id) return c.bags[id] or 0 end
end

---------------------------------------------------------------------------
-- Restock page
---------------------------------------------------------------------------

local function makeRow(i)
  local r = CreateFrame("Frame", nil, restockPage)
  r:SetSize(W - 24, ROW_H)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 4, ROW_H - 4)
  r.icon:SetPoint("LEFT", 0, 0)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = text(r)
  r.name:SetPoint("LEFT", r.icon, "RIGHT", 5, 0)
  r.name:SetWidth(140)
  r.name:SetJustifyH("LEFT")
  r.name:SetWordWrap(false)
  r.bags = r:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  r.bags:SetPoint("BOTTOMRIGHT", r.icon, "BOTTOMRIGHT", 2, -1)
  r.minus = smallButton(r, "-", 20, 18)
  r.minus:SetPoint("LEFT", 222, 0)
  r.keep = text(r)
  r.keep:SetPoint("LEFT", r.minus, "RIGHT", 0, 0); r.keep:SetWidth(30); r.keep:SetJustifyH("CENTER")
  r.plus = smallButton(r, "+", 20, 18)
  r.plus:SetPoint("LEFT", r.keep, "RIGHT", 0, 0)
  r.make = text(r)
  r.make:SetPoint("LEFT", r.plus, "RIGHT", 6, 0); r.make:SetWidth(46); r.make:SetJustifyH("CENTER")
  local function step(d)
    if not r.p then return end
    FPO:SetKeep(FPO:Char(shownKey()), r.p.item, d)
    Panel:Refresh()
  end
  r.minus:SetScript("OnClick", function() step(-1) end)
  r.plus:SetScript("OnClick", function() step(1) end)
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self)
    if not self.p then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.p.item)
    else GameTooltip:SetText(FPO:PoisonName(self.p), 1, 1, 1) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:Hide()
  return r
end

local function makeMat(i)
  local m = CreateFrame("Frame", nil, restockPage)
  m:SetSize(40, 22)
  m.icon = m:CreateTexture(nil, "ARTWORK")
  m.icon:SetSize(18, 18)
  m.icon:SetPoint("LEFT")
  m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  m.count = text(m)
  m.count:SetPoint("LEFT", m.icon, "RIGHT", 2, 0)
  m:EnableMouse(true)
  m:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(FPO:ItemName(self.id), 1, 1, 1)
    if self.need then GameTooltip:AddLine(("Have %d, restock needs %d"):format(self.have, self.need), 1, 0.82, 0)
    else GameTooltip:AddLine(("Have %d"):format(self.have), 1, 0.82, 0) end
    local price, src = FPO:Price(self.id)
    if price then GameTooltip:AddLine(("%s each (%s)"):format(FPO:Money(price), src == "vendor" and "this vendor" or "last vendor seen"), 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function() GameTooltip:Hide() end)
  m:Hide()
  return m
end

local function buildRestock()
  restockPage = CreateFrame("Frame", nil, frame)
  restockPage:SetPoint("TOPLEFT", 12, -42)
  restockPage:SetPoint("BOTTOMRIGHT", -12, 10)

  local h = {}
  h.name = text(restockPage, "GameFontNormalSmall"); h.name:SetPoint("TOPLEFT", 0, 0); h.name:SetText("Restock targets")
  h.keep = text(restockPage, "GameFontNormalSmall"); h.keep:SetPoint("TOPLEFT", 222, 0); h.keep:SetWidth(70); h.keep:SetText("Keep")
  h.make = text(restockPage, "GameFontNormalSmall"); h.make:SetPoint("TOPLEFT", 298, 0); h.make:SetWidth(46); h.make:SetText("To make")

  for i = 1, MAX_ROWS do rows[i] = makeRow(i) end

  restockPage.empty = text(restockPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
  restockPage.empty:SetWidth(W - 24); restockPage.empty:SetJustifyH("LEFT")
  restockPage.empty:SetText("No poisons yet. Learn Poisons from your trainer at level 20; recipes show here once you know them or open your Poisons window.")

  restockPage.matLabel = text(restockPage, "GameFontNormalSmall")
  restockPage.matLabel:SetText("Materials in bags")
  for i = 1, #FPO.MATERIALS do matIcons[i] = makeMat(i) end

  restockPage.line = text(restockPage, "GameFontHighlight")
  restockPage.line:SetWidth(W - 24)
  restockPage.line:SetJustifyH("LEFT")
  restockPage.line:SetSpacing(2)

  local b = CreateFrame("Button", nil, restockPage, "UIPanelButtonTemplate")
  b:SetSize(240, 24)
  b:SetScript("OnClick", function()
    FPO:DoStep()
    Panel:Refresh()
  end)
  restockPage.step = b

  restockPage.note = text(restockPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
  restockPage.note:SetWidth(W - 24); restockPage.note:SetJustifyH("LEFT")
end

local function refreshRestock()
  local key = shownKey()
  local c = FPO:Char(key)
  local count = counter()
  local plan = FPO:Plan(c, count)
  local y = -16

  local makeBy = {}
  for _, m in ipairs(plan.makes) do makeBy[m.p] = m.n end
  for i = 1, MAX_ROWS do
    local r, d = rows[i], plan.rows[i]
    if d then
      r.p = d.p
      r.icon:SetTexture(FPO:ItemIcon(d.p.item))
      r.name:SetText(FPO:PoisonName(d.p))
      r.bags:SetText(d.have > 0 and d.have or "")
      r.keep:SetText(d.keep > 0 and d.keep or "off")
      if d.keep > 0 then r.keep:SetTextColor(1, 1, 1) else r.keep:SetTextColor(0.5, 0.5, 0.5) end
      r.minus:SetEnabled(d.keep > 0)
      if d.keep == 0 then r.make:SetText("-"); r.make:SetTextColor(0.5, 0.5, 0.5)
      elseif d.make <= 0 then r.make:SetText("full"); r.make:SetTextColor(0.5, 0.83, 0.42)
      else r.make:SetText(makeBy[d.p] or d.make); r.make:SetTextColor(1, 0.82, 0) end
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y)
      r:Show()
      y = y - ROW_H
    else
      r.p = nil
      r:Hide()
    end
  end
  if #plan.rows == 0 then
    restockPage.empty:ClearAllPoints(); restockPage.empty:SetPoint("TOPLEFT", 0, y - 2)
    restockPage.empty:Show()
    y = y - restockPage.empty:GetStringHeight() - 6
  else
    restockPage.empty:Hide()
  end

  -- Materials: what the plan needs, plus anything else in bags
  y = y - 8
  restockPage.matLabel:ClearAllPoints(); restockPage.matLabel:SetPoint("TOPLEFT", 0, y)
  y = y - 14
  local needBy = {}
  for _, m in ipairs(plan.mats) do needBy[m.id] = m end
  local x, shown = 0, 0
  for i, mat in ipairs(FPO.MATERIALS) do
    local w = matIcons[i]
    local have = count(mat.id)
    local need = needBy[mat.id]
    if have > 0 or need then
      w.id, w.have, w.need = mat.id, have, need and need.need or nil
      w.icon:SetTexture(FPO:ItemIcon(mat.id))
      if need then
        w.count:SetText(("%d/%d"):format(have, need.need))
        if need.short > 0 then w.count:SetTextColor(1, 0.42, 0.42) else w.count:SetTextColor(0.5, 0.83, 0.42) end
      else
        w.count:SetText(have); w.count:SetTextColor(1, 1, 1)
      end
      local width = 22 + (w.count:GetStringWidth() or 20) + 8
      if x + width > W - 24 then x = 0; y = y - 22 end
      w:SetWidth(width)
      w:ClearAllPoints(); w:SetPoint("TOPLEFT", x, y)
      w:Show()
      x = x + width
      shown = shown + 1
    else
      w.id = nil
      w:Hide()
    end
  end
  if shown == 0 then
    matIcons[1].id = nil
    restockPage.matLabel:SetText("Materials in bags: none")
  else
    restockPage.matLabel:SetText("Materials in bags")
    y = y - 22
  end

  -- The restock line
  y = y - 6
  restockPage.line:SetText(FPO:PlanText(plan))
  restockPage.line:ClearAllPoints(); restockPage.line:SetPoint("TOPLEFT", 0, y)
  y = y - restockPage.line:GetStringHeight() - 10

  -- The step button
  local b = restockPage.step
  b:ClearAllPoints(); b:SetPoint("TOPLEFT", 0, y)
  local note = ""
  if not isMe() then
    b:SetText(("Log in on %s to restock"):format(c.name or "?"))
    b:Disable()
    if c.seen then note = ("Counts as of %s."):format(date("%b %d %H:%M", c.seen)) end
  else
    local step = FPO:NextStep(plan)
    if step.kind == "buy" then
      b:SetText(("Buy materials (%s)"):format(FPO:Money(step.cost))); b:Enable()
      note = "Buys every missing material this vendor sells."
    elseif step.kind == "craft" then
      b:SetText(("Craft %d %s"):format(step.n, FPO:PoisonName(step.p))); b:Enable()
      note = "Crafts the whole batch. If you move or get interrupted, click again to carry on."
    elseif step.kind == "busy" then
      b:SetText(step.text); b:Disable()
    elseif step.kind == "wait" then
      b:SetText(step.text); b:Disable()
      note = "Short on materials. Poison vendors sell them; this window opens when you talk to one."
    else
      b:SetText("Done"); b:Disable()
    end
  end
  y = y - 28
  restockPage.note:SetText(note)
  restockPage.note:ClearAllPoints(); restockPage.note:SetPoint("TOPLEFT", 0, y)
  y = y - (note ~= "" and restockPage.note:GetStringHeight() + 4 or 0)
  return -y
end

---------------------------------------------------------------------------
-- Options page (built from FPO.SETTINGS)
---------------------------------------------------------------------------

local function choiceLabel(d, v)
  for _, c in ipairs(d.choices) do if c[1] == v then return c[2] end end
  return tostring(v)
end

local function buildOptions()
  optionsPage = CreateFrame("Frame", nil, frame)
  optionsPage:SetPoint("TOPLEFT", 12, -42)
  optionsPage:SetPoint("BOTTOMRIGHT", -12, 10)
  local y, group = 0, nil
  for _, d in ipairs(FPO.SETTINGS) do
    if d.group ~= group then
      group = d.group
      if y ~= 0 then y = y - 6 end
      local h = text(optionsPage, "GameFontNormal")
      h:SetPoint("TOPLEFT", 0, y)
      h:SetText(group)
      y = y - 20
    end
    local row = { def = d }
    if d.choices then
      row.label = text(optionsPage, "GameFontHighlightSmall")
      row.label:SetPoint("TOPLEFT", 4, y - 4)
      row.label:SetText(d.label)
      row.button = smallButton(optionsPage, "", 70, 20)
      row.button:SetPoint("TOPRIGHT", optionsPage, "TOPRIGHT", 0, y)
      row.button:SetScript("OnClick", function()
        local cur = FPO:GetSetting(d.key)
        local idx = 1
        for i, c in ipairs(d.choices) do if c[1] == cur then idx = i end end
        local nxt = d.choices[(idx % #d.choices) + 1][1]
        FPO:SetSetting(d.key, nxt)
        Panel:Refresh()
      end)
      y = y - 24
    else
      row.check = CreateFrame("CheckButton", nil, optionsPage, "UICheckButtonTemplate")
      row.check:SetSize(24, 24)
      row.check:SetPoint("TOPLEFT", 0, y + 2)
      row.label = text(optionsPage, "GameFontHighlightSmall")
      row.label:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
      row.label:SetText(d.label)
      row.check:SetScript("OnClick", function(self)
        FPO:SetSetting(d.key, self:GetChecked() and true or false)
        Panel:Refresh()
      end)
      y = y - 24
    end
    optionRows[#optionRows + 1] = row
  end
  -- Macros to show in the helper: one tick box per macro with conditions
  -- (filled in by refreshOptions, since macros change), then Fix keys
  optionsPage.macroTop = y - 6
  local mh = text(optionsPage, "GameFontNormal")
  mh:SetText("Macros in the helper")
  optionsPage.macroHead = mh
  optionsPage.macroRows = {}
  optionsPage.none = text(optionsPage, "GameFontHighlightSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  optionsPage.none:SetText("No macros with [conditions] yet.")
  optionsPage.fix = smallButton(optionsPage, "Fix Shift/Ctrl keys", 140, 20)
  optionsPage.fix:SetScript("OnClick", function() FPO:FixKeys(); Panel:Refresh() end)
  optionsPage.fix:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Fix Shift/Ctrl keys", 1, 1, 1)
    GameTooltip:AddLine("If Shift or Ctrl + your macro's key does something else (WoW binds Shift+1-6 to switching bars), this binds those keys to the macro instead.", 0.66, 0.6, 0.48, true)
    GameTooltip:Show()
  end)
  optionsPage.fix:SetScript("OnLeave", function() GameTooltip:Hide() end)
  optionsPage.hint = text(optionsPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
  optionsPage.hint:SetWidth(W - 24); optionsPage.hint:SetJustifyH("LEFT")
  optionsPage.hint:SetText("Move the bar and macro helper with Edit Mode or /fpo move. Feed alerts need Forever Metrics with its activity feed on; otherwise alerts go to chat.")
end

local function macroRow(i)
  local row = {}
  row.check = CreateFrame("CheckButton", nil, optionsPage, "UICheckButtonTemplate")
  row.check:SetSize(24, 24)
  row.label = text(optionsPage, "GameFontHighlightSmall")
  row.label:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
  row.check:SetScript("OnClick", function(self)
    if row.tagged then self:SetChecked(true); return end
    FPO:SetMacroPicked(row.name, self:GetChecked())
    Panel:Refresh()
  end)
  return row
end

-- The macro list and what follows it; returns the page height
local function refreshMacroList()
  local y = optionsPage.macroTop
  optionsPage.macroHead:ClearAllPoints(); optionsPage.macroHead:SetPoint("TOPLEFT", 0, y)
  y = y - 20
  local list = FPO.MacroChoices and FPO:MacroChoices() or {}
  for i = 1, math.max(#list, #optionsPage.macroRows) do
    local d, row = list[i], optionsPage.macroRows[i]
    if d then
      row = row or macroRow(i)
      optionsPage.macroRows[i] = row
      row.name, row.tagged = d.name, d.tagged
      row.label:SetText(d.tagged and (d.name .. "  |cff9a9a9a(#fpo in the macro)|r") or d.name)
      row.check:SetChecked(d.picked or d.tagged)
      row.check:ClearAllPoints(); row.check:SetPoint("TOPLEFT", 0, y + 2)
      row.check:Show(); row.label:Show()
      y = y - 24
    elseif row then
      row.check:Hide(); row.label:Hide()
    end
  end
  optionsPage.none:SetShown(#list == 0)
  if #list == 0 then
    optionsPage.none:ClearAllPoints(); optionsPage.none:SetPoint("TOPLEFT", 4, y)
    y = y - 18
  end
  optionsPage.fix:ClearAllPoints(); optionsPage.fix:SetPoint("TOPLEFT", 0, y - 2)
  y = y - 28
  optionsPage.hint:ClearAllPoints(); optionsPage.hint:SetPoint("TOPLEFT", 0, y - 4)
  return -(y - 4) + 40
end

local function refreshOptions()
  for _, row in ipairs(optionRows) do
    local v = FPO:GetSetting(row.def.key)
    if row.check then row.check:SetChecked(v and true or false)
    else row.button:SetText(choiceLabel(row.def, v)) end
  end
  return refreshMacroList()
end

---------------------------------------------------------------------------
-- Tabs: one per rogue, then Options
---------------------------------------------------------------------------

local function layoutGear()
  if frame.gear then
    if view.tab == "options" then frame.gear:LockHighlight() else frame.gear:UnlockHighlight() end
  end
end

---------------------------------------------------------------------------
-- Refresh, open, close
---------------------------------------------------------------------------

function Panel:Refresh()
  if not frame or not frame:IsShown() then return end
  local c = FPO:Char(shownKey())
  frame.title:SetText(("Poisons \194\183 %s"):format(c.name or "?"))
  if c.skill then
    frame.skill:SetText(("%s %d/%d"):format(FPO.PoisonsSkillName(), c.skill, c.skillMax or c.skill))
  else
    frame.skill:SetText("")
  end
  layoutGear()
  local h
  if view.tab == "options" then
    restockPage:Hide(); optionsPage:Show()
    h = refreshOptions()
  else
    optionsPage:Hide(); restockPage:Show()
    h = refreshRestock()
  end
  frame:SetHeight(math.max(140, 42 + h + 14))
end

local function build()
  frame = CreateFrame("Frame", "ForeverPoisonsPanel", UIParent, "BackdropTemplate")
  frame:SetSize(W, 300)
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) self:StartMoving() end)
  frame:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    docked = false
    savePoint()
  end)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 14,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
    frame:SetBackdropBorderColor(THEME.border[1], THEME.border[2], THEME.border[3], THEME.border[4])
  end
  frame.title = text(frame, "GameFontNormalLarge", THEME.gold[1], THEME.gold[2], THEME.gold[3])
  frame.title:SetPoint("TOPLEFT", 12, -12)
  frame.skill = text(frame, "GameFontHighlightSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)
  -- Gear: Options and back
  local gear = CreateFrame("Button", nil, frame)
  gear:SetSize(18, 18)
  gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
  gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  gear:SetScript("OnClick", function()
    view.tab = view.tab == "options" and "restock" or "options"
    view.key = FPO.me
    Panel:Refresh()
  end)
  gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(view.tab == "options" and "Back to poisons" or "Options", 1, 1, 1)
    GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.gear = gear
  frame.skill:SetPoint("RIGHT", gear, "LEFT", -6, 0)
  frame:SetScript("OnHide", function() autoOpened = false end)
  tinsert(UISpecialFrames, "ForeverPoisonsPanel")

  buildRestock()
  buildOptions()
  frame:Hide()
  applyPoint()
end

function Panel:Open(tab)
  if not frame then build() end
  view.tab = tab or "restock"
  if view.tab == "restock" then view.key = view.key or FPO.me end
  if not docked then applyPoint() end
  frame:Show()
  Panel:Refresh()
end

function Panel:Toggle()
  if frame and frame:IsShown() then frame:Hide() else Panel:Open("restock") end
end

-- A vendor selling poison materials opened: show the window beside it
function Panel:OpenAtVendor()
  if not frame then build() end
  local wasShown = frame:IsShown()
  local m = _G.MerchantFrame
  if m and m.IsShown and m:IsShown() then
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", m, "TOPRIGHT", 6, 0)
    docked = true
  end
  view.tab, view.key = "restock", FPO.me
  frame:Show()
  autoOpened = not wasShown
  Panel:Refresh()
end

function Panel:CloseFromVendor()
  if not frame then return end
  if autoOpened and frame:IsShown() then frame:Hide() end
  autoOpened = false
  if docked then
    docked = false
    applyPoint()
  end
end
