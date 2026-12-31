-- Forever Auctions: the drawer on the auction house's right edge
--   Text box (Enter searches), Search / Stop, presets (+ Save; right-click
--   one of yours to remove it), a progress bar, then the matches: icon,
--   name, cheapest buyout each, how many are up and the matching line.
--   Click a match: Blizzard's own search looks it up. Shift-click: link it
--   in chat. The little tab on the edge opens and closes the drawer.

local ADDON, ns = ...
local FA = ns.FA
local safe = FA.safe

local UI = {}
FA.UI = UI

local W, ROW_H, PAD = 300, 54, 10
local C = { bg = { 0.063, 0.075, 0.10, 0.97 }, edge = { 0.5, 0.83, 0.42 }, dim = { 0.55, 0.58, 0.66 }, gold = { 0.91, 0.76, 0.48 } }

local drawer, tab, box, status, bar, barFill, scroll, child, empty
local chips, rows = {}, {}

local function qualityHex(q)
  if C_Item and C_Item.GetItemQualityColor then
    local ok, _, _, _, hex = pcall(C_Item.GetItemQualityColor, q)
    if ok and hex then return hex end
  end
  if GetItemQualityColor then
    local ok, _, _, _, hex = pcall(GetItemQualityColor, q)
    if ok and hex then return hex end
  end
  return "ffffffff"
end

local function backdrop(f, edgeColor)
  if not f.SetBackdrop then return end
  f:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                  edgeSize = 12, insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  f:SetBackdropColor(C.bg[1], C.bg[2], C.bg[3], C.bg[4])
  local e = edgeColor or C.edge
  f:SetBackdropBorderColor(e[1], e[2], e[3], 1)
end

---------------------------------------------------------------------------
-- Presets
---------------------------------------------------------------------------

local function layoutChips()
  for _, c in ipairs(chips) do c:Hide() end
  local list = FA:Presets()
  list[#list + 1] = { label = "+ Save", save = true }
  local x, y, cur = 0, 0, FA.Clean(box:GetText())
  for i, p in ipairs(list) do
    local c = chips[i]
    if not c then
      c = CreateFrame("Button", nil, drawer, "BackdropTemplate")
      c:SetHeight(18)
      c.text = c:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
      c.text:SetPoint("CENTER")
      c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      c:SetScript("OnClick", function(self, button)
        local pr = self.preset
        if pr.save then
          FA:SavePreset(box:GetText()); layoutChips(); return
        end
        if button == "RightButton" then
          if pr.mine then FA:RemovePreset(pr.text); layoutChips() end
          return
        end
        box:SetText(pr.text)
        UI:Search(pr.text)
      end)
      c:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.preset.save then GameTooltip:SetText("Save what's in the Text box as a preset")
        else
          GameTooltip:SetText("Search: " .. self.preset.text)
          if self.preset.mine then GameTooltip:AddLine("Right-click: remove", 0.66, 0.6, 0.48) end
        end
        GameTooltip:Show()
      end)
      c:SetScript("OnLeave", function() GameTooltip:Hide() end)
      chips[i] = c
    end
    c.preset = p
    c.text:SetText(p.label)
    local w = math.floor(c.text:GetStringWidth() + 16)
    c:SetWidth(w)
    if x + w > W - PAD * 2 then x, y = 0, y + 22 end
    c:ClearAllPoints()
    c:SetPoint("TOPLEFT", drawer, "TOPLEFT", PAD + x, -78 - y)
    if c.SetBackdrop then
      c:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
      local on = not p.save and p.text == cur
      c:SetBackdropColor(on and 0.18 or 0.09, on and 0.3 or 0.1, on and 0.16 or 0.14, 1)
      local e = on and C.edge or { 0.2, 0.24, 0.33 }
      c:SetBackdropBorderColor(e[1], e[2], e[3], 1)
    end
    c.text:SetTextColor(p.save and C.gold[1] or 0.85, p.save and C.gold[2] or 0.88, p.save and C.gold[3] or 0.92)
    c:Show()
    x = x + w + 5
  end
  UI.chipsBottom = 78 + y + 22
end

---------------------------------------------------------------------------
-- Matches
---------------------------------------------------------------------------

local function getRow(i)
  if rows[i] then return rows[i] end
  local r = CreateFrame("Button", nil, child, "BackdropTemplate")
  r:SetSize(W - PAD * 2 - 22, ROW_H - 4)
  r:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
  if r.SetBackdrop then
    r:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    r:SetBackdropColor(0.08, 0.094, 0.13, 1)
    r:SetBackdropBorderColor(0.15, 0.17, 0.25, 1)
  end
  r:RegisterForClicks("LeftButtonUp")
  r:SetHighlightTexture("Interface\\Buttons\\UI-Listbox-Highlight2", "ADD")
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(30, 30); r.icon:SetPoint("TOPLEFT", 5, -5)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = r:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 7, 0); r.name:SetJustifyH("LEFT")
  r.price = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.price:SetPoint("TOPRIGHT", -6, -5)
  r.name:SetPoint("RIGHT", r.price, "LEFT", -4, 0)
  r.meta = r:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  r.meta:SetPoint("TOPLEFT", r.name, "BOTTOMLEFT", 0, -1); r.meta:SetJustifyH("LEFT")
  r.line = r:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  r.line:SetPoint("TOPLEFT", r.meta, "BOTTOMLEFT", 0, -2)
  r.line:SetPoint("RIGHT", r, "RIGHT", -6, 0)
  r.line:SetJustifyH("LEFT"); r.line:SetMaxLines(1)
  r.line:SetTextColor(C.edge[1], C.edge[2], C.edge[3])
  r:SetScript("OnClick", function(self)
    local m = self.m
    if not m then return end
    if IsShiftKeyDown() and m.link then
      if ChatEdit_InsertLink then ChatEdit_InsertLink(m.link) end
      return
    end
    FA.Scan:ShowInBlizzard(m)
  end)
  r:SetScript("OnEnter", function(self)
    local m = self.m
    if not m then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if m.link then pcall(GameTooltip.SetHyperlink, GameTooltip, m.link)
    elseif m.id then pcall(GameTooltip.SetItemByID, GameTooltip, m.id) end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Click: look it up in Blizzard's list to buy it", 0.5, 0.83, 0.42)
    if m.link then GameTooltip:AddLine("Shift-click: link it in chat", 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  rows[i] = r
  return r
end

local function drawMatches(list)
  for i, m in ipairs(list) do
    local r = getRow(i)
    r.m = m
    r.icon:SetTexture(m.icon or 134400)
    r.name:SetText(("|c%s%s|r"):format(qualityHex(m.quality or 1), m.name or "?"))
    r.price:SetText(FA.Money(m.unit))
    local meta = {}
    if m.level and m.level > 1 then meta[#meta + 1] = "Lvl " .. m.level end
    meta[#meta + 1] = (m.count or 1) .. " up"
    if (m.auctions or 1) > 1 then meta[#meta + 1] = m.auctions .. " auctions" end
    r.meta:SetText(table.concat(meta, " · "))
    r.line:SetText(m.line or "")
    r:Show()
  end
  for i = #list + 1, #rows do rows[i]:Hide(); rows[i].m = nil end
  child:SetHeight(math.max(1, #list * ROW_H))
end

---------------------------------------------------------------------------
-- Refresh
---------------------------------------------------------------------------

function UI:Refresh()
  if not drawer then return end
  local s = FA.Scan:State()
  local last = s or FA.Scan.last
  layoutChips()
  scroll:ClearAllPoints()
  local top = UI.chipsBottom + 34
  scroll:SetPoint("TOPLEFT", drawer, "TOPLEFT", PAD, -top)
  scroll:SetPoint("BOTTOMRIGHT", drawer, "BOTTOMRIGHT", -PAD - 22, PAD)
  status:ClearAllPoints(); status:SetPoint("TOPLEFT", drawer, "TOPLEFT", PAD, -(UI.chipsBottom + 4))
  bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", drawer, "TOPLEFT", PAD, -(UI.chipsBottom + 20))
  UI.hint:SetText((last and last.base and last.base.fromBlizzard) and "|cff7fd36b+ your Blizzard filters|r" or "narrows Blizzard's search")
  if s then
    local frac = s.kind == "classic" and (s.page / math.max(1, s.pages)) or (s.total > 0 and 0.5 or 0.1)
    barFill:SetWidth(math.max(1, (W - PAD * 2) * math.min(1, frac)))
    bar:Show(); barFill:Show()
    status:SetText(("Reading tooltips%s · %d read · %d match"):format(
      s.kind == "classic" and (" · page %d of %d"):format(math.min(s.page + 1, s.pages), s.pages) or "", s.read, #s.matches))
    UI.stop:SetText("Stop")
  else
    bar:Hide(); barFill:Hide()
    UI.stop:SetText("Search")
    if last then
      local why = last.why == "done" and "" or (" (" .. tostring(last.why) .. ")")
      status:SetText(("%d read · %d match \"%s\"%s"):format(last.read, #last.matches, last.text, why))
    else
      status:SetText("Type what the tooltip should say, press Enter.")
    end
  end
  local list = last and last.matches or {}
  drawMatches(list)
  empty:SetShown(last ~= nil and last.done == true and #list == 0)
end

function UI:Search(text)
  text = text or box:GetText()
  if drawer and not drawer:IsShown() then UI:SetOpen(true) end
  if box and box:GetText() ~= text then box:SetText(text) end
  if FA.Scan:Start(text) and box then box:ClearFocus() end
end

---------------------------------------------------------------------------
-- Build and attach
---------------------------------------------------------------------------

function UI:SetOpen(open)
  FA:DB().open = open and true or false
  if not drawer then return end
  drawer:SetShown(open and FA.Scan:Frame() ~= nil and FA.Scan:Frame():IsShown())
  tab.text:SetText(open and "<" or "Text >")
end

local function build()
  drawer = CreateFrame("Frame", "ForeverAuctionsDrawer", UIParent, "BackdropTemplate")
  drawer:SetWidth(W)
  drawer:SetFrameStrata("HIGH")
  drawer:EnableMouse(true)
  backdrop(drawer)
  drawer:Hide()

  local title = drawer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", PAD, -PAD)
  title:SetText("Text matches")
  title:SetTextColor(C.gold[1], C.gold[2], C.gold[3])
  local hint = drawer:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  UI.hint = hint
  hint:SetPoint("TOPRIGHT", -PAD, -PAD - 2)
  hint:SetText("narrows Blizzard's search")

  box = CreateFrame("EditBox", "ForeverAuctionsText", drawer, "InputBoxTemplate")
  box:SetSize(W - PAD * 2 - 78, 20)
  box:SetPoint("TOPLEFT", PAD + 6, -36)
  box:SetAutoFocus(false)
  box:SetText(FA:DB().last or "")
  box:SetScript("OnEnterPressed", function(self) UI:Search(self:GetText()) end)
  box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  box:SetScript("OnTextChanged", function() if drawer:IsShown() then layoutChips() end end)
  local lbl = drawer:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lbl:SetPoint("BOTTOMLEFT", box, "TOPLEFT", -4, 2)
  lbl:SetText("Text")
  lbl:SetTextColor(C.edge[1], C.edge[2], C.edge[3])

  UI.stop = CreateFrame("Button", nil, drawer, "UIPanelButtonTemplate")
  UI.stop:SetSize(68, 22)
  UI.stop:SetPoint("LEFT", box, "RIGHT", 6, 0)
  UI.stop:SetScript("OnClick", function()
    if FA.Scan:Running() then FA.Scan:Stop() else UI:Search(box:GetText()) end
  end)

  status = drawer:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  status:SetWidth(W - PAD * 2); status:SetJustifyH("LEFT")
  bar = drawer:CreateTexture(nil, "ARTWORK")
  bar:SetSize(W - PAD * 2, 5)
  bar:SetColorTexture(0.15, 0.17, 0.25, 1)
  barFill = drawer:CreateTexture(nil, "OVERLAY")
  barFill:SetPoint("TOPLEFT", bar, "TOPLEFT")
  barFill:SetHeight(5)
  barFill:SetColorTexture(C.edge[1], C.edge[2], C.edge[3], 1)

  scroll = CreateFrame("ScrollFrame", "ForeverAuctionsScroll", drawer, "UIPanelScrollFrameTemplate")
  child = CreateFrame("Frame", nil, scroll)
  child:SetSize(W - PAD * 2 - 22, 1)
  scroll:SetScrollChild(child)
  empty = drawer:CreateFontString(nil, "OVERLAY", "GameFontDisable")
  empty:SetPoint("TOP", scroll, "TOP", 10, -20)
  empty:SetWidth(W - PAD * 4)
  empty:SetText("No matches. Try a shorter word, or pick a wider category in Blizzard's list.")
  empty:Hide()

  tab = CreateFrame("Button", "ForeverAuctionsTab", UIParent, "BackdropTemplate")
  tab:SetSize(46, 22)
  tab:SetFrameStrata("HIGH")
  backdrop(tab)
  tab.text = tab:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tab.text:SetPoint("CENTER")
  tab:SetScript("OnClick", function() UI:SetOpen(not FA:DB().open) end)
  tab:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText("Forever Auctions")
    GameTooltip:AddLine("Search by what the tooltip says", 0.5, 0.83, 0.42)
    GameTooltip:Show()
  end)
  tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
  tab:Hide()
end

local function attach()
  local ah = FA.Scan:Frame()
  if not ah then return end
  if not drawer then build() end
  drawer:ClearAllPoints()
  drawer:SetPoint("TOPLEFT", ah, "TOPRIGHT", -2, -12)
  drawer:SetPoint("BOTTOMLEFT", ah, "BOTTOMRIGHT", -2, 12)
  tab:Show()
  UI:SetOpen(FA:DB().open)
  UI:Refresh()
end

-- re-anchor the tab when the drawer opens or closes
local oldSetOpen = UI.SetOpen
function UI:SetOpen(open)
  oldSetOpen(self, open)
  if not tab then return end
  local ah = FA.Scan:Frame()
  tab:ClearAllPoints()
  if open and drawer:IsShown() then tab:SetPoint("TOPLEFT", drawer, "TOPRIGHT", -3, -PAD)
  elseif ah then tab:SetPoint("TOPLEFT", ah, "TOPRIGHT", -2, -12) end
  if open then UI:Refresh() end
end

FA:On("AUCTION_HOUSE_CLOSED", function()
  if drawer then drawer:Hide(); tab:Hide() end
end)

FA:On("AUCTION_HOUSE_SHOW", function()
  -- Blizzard's frame may still be loading; try for a moment
  local tries = 0
  local function go()
    tries = tries + 1
    if FA.Scan:Kind() then FA:Try("attach", attach)
    elseif tries < 10 then C_Timer.After(0.2, go) end
  end
  C_Timer.After(0.05, go)
end)
