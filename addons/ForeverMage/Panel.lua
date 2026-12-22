-- Forever Mage: the /fmage window ("Mage Kit · <character>")
--   Conjure:  water and food, each the highest rank you know: icon, name,
--             rank, "next rank at N" and how many are in your bags. A
--             "Top up to 20 / 20" button casts the conjure spell for
--             whichever is further below its target, one cast per click, and
--             a "Trade 10 + 10 to target" button opens a trade with your
--             target and puts the water and food in it.
--   Reagents: the reagents you restock (turned on in Options) with a -/+ keep
--             amount; the rest in a "Just counting" row; one line saying what
--             a reagent vendor would sell you and the cost; a Restock button.
--   Options:  the gear button.
--
-- The top-up button is a SecureActionButton (type "spell"), which makes this
-- whole window protected: it can't open, close, move or resize in combat, and
-- the button's spell only changes out of combat (queued for
-- PLAYER_REGEN_ENABLED). Text, counts and the glow update any time.

local ADDON, ns = ...
local FMG = ns.FMG
local safe = FMG.safe

local Panel = {}
FMG.Panel = Panel

local W = 380
local ROW_H, CARD_H = 26, 38
local CONJURE_TOP = -44
local REAGENT_TOP = CONJURE_TOP - 16 - CARD_H * 2 - 6 - 28 - 8
local THEME = {
  bg     = { 0.086, 0.10, 0.14, 0.95 },
  border = { 0.24, 0.29, 0.43, 0.95 },
  gold   = { 0.91, 0.76, 0.48 },
  dim    = { 0.60, 0.65, 0.77 },
  blue   = { 0.56, 0.71, 1.0 },
  warn   = { 0.94, 0.72, 0.40 },
}

local frame, mainPage, optionsPage, topUp, tradeBtn
local cards, rows, countIcons, optionRows = {}, {}, {}, {}
local view = { tab = "main" }
local autoOpened, docked = false, false
local pending = false      -- secure changes waiting for combat to end
local sizePending = nil    -- height waiting for combat to end
local state = {}           -- latest conjure states (water, food, pick)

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

-- A pulsing blue border, for the duo glow
local function addGlow(owner, w, h)
  local g = owner:CreateTexture(nil, "OVERLAY")
  g:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  g:SetBlendMode("ADD")
  g:SetVertexColor(THEME.blue[1], THEME.blue[2], THEME.blue[3])
  g:SetPoint("TOPLEFT", -w, h); g:SetPoint("BOTTOMRIGHT", w, -h)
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
-- Position
---------------------------------------------------------------------------

local function applyPoint()
  if InCombatLockdown() then return end
  local p = FMG:DB().panelPoint
  frame:ClearAllPoints()
  if p then frame:SetPoint(p[1], UIParent, p[3], p[4], p[5])
  else frame:SetPoint("CENTER", UIParent, "CENTER", 0, 60) end
end

local function savePoint()
  local p, _, rp, x, y = frame:GetPoint(1)
  if not p then return end
  FMG:DB().panelPoint = { p, "UIParent", rp, math.floor(x + 0.5), math.floor(y + 0.5) }
end

---------------------------------------------------------------------------
-- Conjure section (fixed layout: the secure button never moves)
---------------------------------------------------------------------------

local function makeCard(i)
  local c = CreateFrame("Frame", nil, mainPage)
  c:SetSize(W - 24, CARD_H - 4)
  c:SetPoint("TOPLEFT", 0, (CONJURE_TOP + 44) - 16 - (i - 1) * CARD_H)
  local bg = c:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(); bg:SetColorTexture(0.12, 0.145, 0.21, 0.9)
  c.icon = c:CreateTexture(nil, "ARTWORK")
  c.icon:SetSize(28, 28)
  c.icon:SetPoint("LEFT", 4, 0)
  c.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  c.count = text(c, "GameFontNormalLarge", 1, 1, 1)
  c.count:SetPoint("RIGHT", -8, 0)
  c.name = text(c, "GameFontHighlight")
  c.name:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 8, 0)
  c.name:SetPoint("RIGHT", c.count, "LEFT", -6, 0)
  c.name:SetJustifyH("LEFT"); c.name:SetWordWrap(false)
  c.rank = text(c, "GameFontHighlightSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  c.rank:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 8, 0)
  c.rank:SetPoint("RIGHT", c.count, "LEFT", -6, 0)
  c.rank:SetJustifyH("LEFT"); c.rank:SetWordWrap(false)
  addGlow(c, 4, 4)
  c:EnableMouse(true)
  c:SetScript("OnEnter", function(self)
    local st = self.st
    if not st then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if st.best and GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, st.best.item)
    else GameTooltip:SetText(FMG:ConjureName(st), 1, 1, 1) end
    if st.target > 0 then GameTooltip:AddLine(("Top up target: %d (Options)"):format(st.target), 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  c:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return c
end

local function buildConjure()
  local h = text(mainPage, "GameFontNormalSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  h:SetPoint("TOPLEFT", 0, 0); h:SetText("CONJURE")
  cards.water = makeCard(1)
  cards.food = makeCard(2)

  local y = -16 - CARD_H * 2 - 6
  topUp = CreateFrame("Button", "ForeverMageTopUp", mainPage, "SecureActionButtonTemplate,UIPanelButtonTemplate")
  topUp:SetSize(180, 24)
  topUp:SetPoint("TOPLEFT", 0, y)
  topUp:RegisterForClicks("AnyUp", "AnyDown")
  addGlow(topUp, 6, 6)
  topUp:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local pick = state.pick
    if pick then
      GameTooltip:SetText(("Cast %s"):format(FMG:SpellName(pick.best.spell, FMG.CONJURE_EN[pick.kind])), 1, 1, 1)
      GameTooltip:AddLine("One cast per click, whichever is lower.", 0.66, 0.6, 0.48)
    else
      GameTooltip:SetText("Water and food are at their targets", 1, 1, 1)
    end
    if InCombatLockdown() then GameTooltip:AddLine("Changes to this button wait until the fight is over.", 1, 0.42, 0.42) end
    GameTooltip:Show()
  end)
  topUp:SetScript("OnLeave", function() GameTooltip:Hide() end)

  tradeBtn = CreateFrame("Button", nil, mainPage, "UIPanelButtonTemplate")
  tradeBtn:SetSize(186, 24)
  tradeBtn:SetPoint("TOPLEFT", topUp, "TOPRIGHT", 8, 0)
  tradeBtn:SetText(("Trade %d + %d to target"):format(FMG.TRADE_EACH, FMG.TRADE_EACH))
  tradeBtn:SetScript("OnClick", function() FMG:StartTrade() end)
  tradeBtn:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Trade water and food", 1, 1, 1)
    local ok, why = FMG:CanTradeTarget()
    if ok then
      GameTooltip:AddLine(("Opens a trade with your target and puts up to %d water and %d food in it."):format(FMG.TRADE_EACH, FMG.TRADE_EACH), 0.66, 0.6, 0.48, true)
    else
      GameTooltip:AddLine(why, 1, 0.42, 0.42)
    end
    GameTooltip:Show()
  end)
  tradeBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function paintCard(c, st)
  c.st = st
  c.icon:SetTexture(st.best and FMG:ItemIcon(st.best.item) or FMG:SpellIcon(st.next and st.next.spell or 5504))
  c.icon:SetDesaturated(not st.best)
  c.name:SetText(FMG:ConjureName(st))
  c.rank:SetText(FMG:RankText(st))
  c.count:SetText(st.best and st.have or "")
  if st.best and st.target > 0 and st.have < st.target then c.count:SetTextColor(THEME.warn[1], THEME.warn[2], THEME.warn[3])
  else c.count:SetTextColor(1, 1, 1) end
end

local function topUpLabel(w, f)
  if not w.best and not f.best then return "No conjure spells yet" end
  if not state.pick then return "Water and food are full" end
  return ("Top up to %d / %d"):format(w.target, f.target)
end

-- The secure part of the top-up button: which spell a click casts. Out of
-- combat only; in combat it waits.
function Panel:ApplySecure()
  if not topUp then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  local w, f = FMG:Conjure("water"), FMG:Conjure("food")
  local pick = FMG:TopUpPick(w, f)
  state.w, state.f, state.pick = w, f, pick
  local spell = pick and pick.best.spell or nil
  if topUp.spellFor ~= spell then
    topUp:SetAttribute("type", spell and "spell" or nil)
    topUp:SetAttribute("spell", spell)
    topUp.spellFor = spell
  end
  topUp:SetEnabled(spell ~= nil)
  topUp:SetText(topUpLabel(w, f))
end

-- For tests and /fmage debug
function Panel:TopUpSpell() return topUp and topUp:GetAttribute("spell") end

local function refreshConjure()
  local w, f = FMG:Conjure("water"), FMG:Conjure("food")
  paintCard(cards.water, w)
  paintCard(cards.food, f)
  if InCombatLockdown() then
    -- Keep the button's label in step with what it actually casts
    pending = true
  else
    Panel:ApplySecure()
  end
  local glow = FMG:Glowing("conjure")
  setGlow(topUp, glow); setGlow(cards.water, glow); setGlow(cards.food, glow)
  local canTrade = FMG:CanTradeTarget()
  tradeBtn:SetEnabled(canTrade and (w.have > 0 or f.have > 0) and not InCombatLockdown())
end

---------------------------------------------------------------------------
-- Reagent section
---------------------------------------------------------------------------

local reagentPage

local function makeRow(i)
  local r = CreateFrame("Frame", nil, reagentPage)
  r:SetSize(W - 24, ROW_H)
  r.icon = r:CreateTexture(nil, "ARTWORK")
  r.icon:SetSize(ROW_H - 4, ROW_H - 4)
  r.icon:SetPoint("LEFT", 0, 0)
  r.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  r.name = text(r, "GameFontHighlightSmall")
  r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 6, 1)
  r.name:SetWidth(170); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false)
  r.use = text(r, "GameFontDisableSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  r.use:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 6, -1)
  r.use:SetWidth(170); r.use:SetJustifyH("LEFT"); r.use:SetWordWrap(false)
  r.have = text(r, "GameFontHighlight")
  r.have:SetPoint("LEFT", 200, 0); r.have:SetWidth(40); r.have:SetJustifyH("RIGHT")
  r.minus = smallButton(r, "-", 22, 20)
  r.minus:SetPoint("LEFT", 262, 0)
  r.keep = text(r, "GameFontHighlight")
  r.keep:SetPoint("LEFT", r.minus, "RIGHT", 0, 0); r.keep:SetWidth(38); r.keep:SetJustifyH("CENTER")
  r.plus = smallButton(r, "+", 22, 20)
  r.plus:SetPoint("LEFT", r.keep, "RIGHT", 0, 0)
  local function step(d)
    if not r.id then return end
    FMG:SetKeep(FMG:Char(), r.id, d)
    Panel:Refresh()
  end
  r.minus:SetScript("OnClick", function() step(-1) end)
  r.plus:SetScript("OnClick", function() step(1) end)
  r:EnableMouse(true)
  r:SetScript("OnEnter", function(self)
    if not self.id then return end
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    if GameTooltip.SetItemByID then pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
    else GameTooltip:SetText(FMG:ItemName(self.id), 1, 1, 1) end
    local price, src = FMG:Price(self.id)
    if price then GameTooltip:AddLine(("%s each (%s)"):format(FMG:Money(price), src == "vendor" and "this vendor" or "last vendor seen"), 0.66, 0.6, 0.48) end
    GameTooltip:Show()
  end)
  r:SetScript("OnLeave", function() GameTooltip:Hide() end)
  r:Hide()
  return r
end

local function makeCountIcon(i)
  local m = CreateFrame("Frame", nil, reagentPage)
  m:SetSize(80, 22)
  m.icon = m:CreateTexture(nil, "ARTWORK")
  m.icon:SetSize(20, 20)
  m.icon:SetPoint("LEFT")
  m.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  m.count = m:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  m.count:SetPoint("BOTTOMRIGHT", m.icon, "BOTTOMRIGHT", 3, -2)
  m.name = text(m, "GameFontHighlightSmall")
  m.name:SetPoint("LEFT", m.icon, "RIGHT", 4, 0)
  m:EnableMouse(true)
  m:SetScript("OnEnter", function(self)
    if not self.row then return end
    local r = self.row.r
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(FMG:ItemName(r.id, r.en), 1, 1, 1)
    GameTooltip:AddLine(r.use, 0.66, 0.6, 0.48)
    GameTooltip:AddLine(("Have %d"):format(self.row.have), 1, 0.82, 0)
    if self.row.locked then GameTooltip:AddLine(("Needed from level %d"):format(r.level), 1, 0.42, 0.42)
    else GameTooltip:AddLine("Turn on Restock in Options to keep a number of it.", 0.66, 0.6, 0.48, true) end
    GameTooltip:Show()
  end)
  m:SetScript("OnLeave", function() GameTooltip:Hide() end)
  m:Hide()
  return m
end

local function buildReagents()
  reagentPage = CreateFrame("Frame", nil, mainPage)
  reagentPage:SetPoint("TOPLEFT", 0, REAGENT_TOP - CONJURE_TOP)
  reagentPage:SetSize(W - 24, 200)

  local h = text(reagentPage, "GameFontNormalSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  h:SetPoint("TOPLEFT", 0, 0); h:SetText("REAGENTS")
  reagentPage.cols = {}
  local c1 = text(reagentPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3]); c1:SetText("Restocking")
  local c2 = text(reagentPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3]); c2:SetText("Have"); c2:SetWidth(40); c2:SetJustifyH("RIGHT")
  local c3 = text(reagentPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3]); c3:SetText("Keep"); c3:SetWidth(82); c3:SetJustifyH("CENTER")
  reagentPage.cols = { c1, c2, c3 }

  for i = 1, #FMG.REAGENTS do rows[i] = makeRow(i) end
  for i = 1, #FMG.REAGENTS do countIcons[i] = makeCountIcon(i) end

  reagentPage.countLabel = text(reagentPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
  reagentPage.countLabel:SetText("Just counting")

  reagentPage.line = text(reagentPage, "GameFontHighlightSmall")
  reagentPage.line:SetWidth(W - 24 - 96)
  reagentPage.line:SetJustifyH("LEFT")
  reagentPage.line:SetSpacing(2)

  local b = smallButton(reagentPage, "Restock", 86, 24)
  b:SetScript("OnClick", function()
    FMG:BuyReagents()
    Panel:Refresh()
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText("Restock", 1, 1, 1)
    if FMG.merchant then GameTooltip:AddLine("Buys every reagent you're short of that this vendor sells.", 0.66, 0.6, 0.48, true)
    else GameTooltip:AddLine("Talk to a reagent vendor first.", 1, 0.42, 0.42) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  reagentPage.buy = b
end

-- Returns the section's height
local function refreshReagents()
  local plan = FMG:LivePlan()
  local y = -16
  local cols = reagentPage.cols
  if #plan.restock > 0 then
    cols[1]:ClearAllPoints(); cols[1]:SetPoint("TOPLEFT", 0, y)
    cols[2]:ClearAllPoints(); cols[2]:SetPoint("TOPLEFT", 200, y)
    cols[3]:ClearAllPoints(); cols[3]:SetPoint("TOPLEFT", 262, y)
    for _, c in ipairs(cols) do c:Show() end
    y = y - 14
  else
    for _, c in ipairs(cols) do c:Hide() end
  end

  for i, r in ipairs(rows) do
    local d = plan.restock[i]
    if d then
      r.id = d.r.id
      r.icon:SetTexture(FMG:ItemIcon(d.r.id))
      r.name:SetText(FMG:ItemName(d.r.id, d.r.en))
      r.use:SetText(d.r.use)
      r.have:SetText(d.have)
      if d.short > 0 then r.have:SetTextColor(THEME.warn[1], THEME.warn[2], THEME.warn[3]) else r.have:SetTextColor(1, 1, 1) end
      r.keep:SetText(d.keep > 0 and d.keep or "off")
      if d.keep > 0 then r.keep:SetTextColor(1, 1, 1) else r.keep:SetTextColor(0.5, 0.5, 0.5) end
      r.minus:SetEnabled(d.keep > 0)
      r.plus:SetEnabled(d.keep < FMG.KEEP_MAX)
      r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, y)
      r:Show()
      y = y - ROW_H
    else
      r.id = nil
      r:Hide()
    end
  end

  -- Just counting: everything not restocked (locked ones faded)
  if #plan.counting > 0 then
    y = y - 6
    reagentPage.countLabel:ClearAllPoints(); reagentPage.countLabel:SetPoint("TOPLEFT", 0, y - 5)
    reagentPage.countLabel:Show()
    local x = (reagentPage.countLabel:GetStringWidth() or 70) + 10
    for i, m in ipairs(countIcons) do
      local d = plan.counting[i]
      if d then
        m.row = d
        m.icon:SetTexture(FMG:ItemIcon(d.r.id))
        m.icon:SetDesaturated(d.locked)
        m.icon:SetAlpha(d.locked and 0.45 or 1)
        m.count:SetText(d.have)
        m.name:SetText(FMG:ItemName(d.r.id, d.r.en))
        if d.locked then m.name:SetTextColor(0.49, 0.53, 0.65) else m.name:SetTextColor(1, 1, 1) end
        local width = 24 + (m.name:GetStringWidth() or 60) + 12
        if x + width > W - 24 then x = 0; y = y - 24 end
        m:SetWidth(width)
        m:ClearAllPoints(); m:SetPoint("TOPLEFT", x, y)
        m:Show()
        x = x + width
      else
        m.row = nil
        m:Hide()
      end
    end
    y = y - 26
  else
    reagentPage.countLabel:Hide()
    for _, m in ipairs(countIcons) do m.row = nil; m:Hide() end
  end

  -- The restock line and button
  y = y - 6
  reagentPage.line:SetText(FMG:PlanText(plan))
  reagentPage.line:ClearAllPoints(); reagentPage.line:SetPoint("TOPLEFT", 0, y - 4)
  local b = reagentPage.buy
  b:ClearAllPoints(); b:SetPoint("TOPRIGHT", reagentPage, "TOPRIGHT", 0, y)
  local list = FMG.merchant and FMG:BuyList(plan) or {}
  b:SetEnabled(#list > 0 and GetTime() >= FMG.busyUntil)
  local lineH = reagentPage.line:GetStringHeight() or 12
  y = y - math.max(26, lineH + 8)
  return -y
end

---------------------------------------------------------------------------
-- Options page (built from FMG.SETTINGS)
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
  for _, d in ipairs(FMG.SETTINGS) do
    if d.group ~= group then
      group = d.group
      if y ~= 0 then y = y - 8 end
      local h = text(optionsPage, "GameFontNormal", THEME.gold[1], THEME.gold[2], THEME.gold[3])
      h:SetPoint("TOPLEFT", 0, y)
      h:SetText(group)
      y = y - 18
      if group == "Reagents" then
        local s = text(optionsPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
        s:SetPoint("TOPLEFT", 0, y); s:SetWidth(W - 24); s:SetJustifyH("LEFT")
        s:SetText("On: keep amount and vendor restock. Off: just an icon and a count.")
        y = y - 16
      end
    end
    local row = { def = d }
    if d.choices then
      row.label = text(optionsPage, "GameFontHighlightSmall")
      row.label:SetPoint("TOPLEFT", 4, y - 4)
      row.label:SetText(d.label)
      row.button = smallButton(optionsPage, "", 70, 20)
      row.button:SetPoint("TOPRIGHT", optionsPage, "TOPRIGHT", 0, y)
      row.button:SetScript("OnClick", function()
        local cur = FMG:GetSetting(d.key)
        local idx = 1
        for i, c in ipairs(d.choices) do if c[1] == cur then idx = i end end
        FMG:SetSetting(d.key, d.choices[(idx % #d.choices) + 1][1])
        Panel:Refresh()
      end)
      y = y - 24
    else
      row.check = CreateFrame("CheckButton", nil, optionsPage, "UICheckButtonTemplate")
      row.check:SetSize(24, 24)
      row.check:SetPoint("TOPLEFT", 0, y + 2)
      local x = 26
      if d.item then
        row.icon = optionsPage:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(18, 18)
        row.icon:SetPoint("LEFT", row.check, "RIGHT", 2, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        x = 48
      end
      row.label = text(optionsPage, "GameFontHighlightSmall")
      row.label:SetPoint("TOPLEFT", x, y - 2)
      row.label:SetText(d.label)
      row.check:SetScript("OnClick", function(self)
        FMG:SetSetting(d.key, self:GetChecked() and true or false)
        Panel:Refresh()
      end)
      if d.hint then
        row.hint = text(optionsPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
        row.hint:SetPoint("TOPLEFT", x, y - 15)
        row.hint:SetWidth(W - 24 - x); row.hint:SetJustifyH("LEFT")
        row.hint:SetText(d.hint)
        y = y - 16 - math.max(12, row.hint:GetStringHeight() or 12)
      else
        y = y - 24
      end
    end
    optionRows[#optionRows + 1] = row
  end
  local hint = text(optionsPage, nil, THEME.dim[1], THEME.dim[2], THEME.dim[3])
  hint:SetPoint("TOPLEFT", 0, y - 8)
  hint:SetWidth(W - 24); hint:SetJustifyH("LEFT")
  hint:SetText("Move the travel popup with Edit Mode or /fmage move. Set a key for it under Key Bindings > AddOns > Forever Mage.")
  optionsPage.height = -(y - 8) + 36
end

local function refreshOptions()
  local level = FMG:Level()
  for _, row in ipairs(optionRows) do
    local d = row.def
    local v = FMG:GetSetting(d.key)
    if row.check then
      if d.item then
        local r = FMG.byReagent[d.item]
        local locked = FMG:ReagentLocked(r, level)
        row.icon:SetTexture(FMG:ItemIcon(d.item))
        row.icon:SetDesaturated(locked)
        row.check:SetChecked((v and not locked) and true or false)
        row.check:SetEnabled(not locked)
        if locked then row.label:SetTextColor(0.49, 0.53, 0.65) else row.label:SetTextColor(1, 1, 1) end
      else
        row.check:SetChecked(v and true or false)
      end
    else
      row.button:SetText(choiceLabel(d, v))
    end
  end
  return optionsPage.height or 300
end

---------------------------------------------------------------------------
-- Refresh, open, close
---------------------------------------------------------------------------

local function setHeight(h)
  if InCombatLockdown() then sizePending = h; return end
  sizePending = nil
  frame:SetHeight(h)
end

function Panel:Refresh()
  if not frame or not frame:IsShown() then return end
  local c = FMG:Char()
  frame.title:SetText(("Mage Kit \194\183 %s"):format(c.name or "?"))
  frame.sub:SetText(("/fmage \194\183 level %d"):format(FMG:Level()))
  if view.tab == "options" then frame.gear:LockHighlight() else frame.gear:UnlockHighlight() end
  local h
  if view.tab == "options" then
    h = refreshOptions()
  else
    refreshConjure()
    h = (-REAGENT_TOP - 42) + refreshReagents()
  end
  setHeight(math.max(160, 42 + h + 14))
end

-- Switching pages hides the secure button: out of combat only
local function showTab(tab)
  if InCombatLockdown() then FMG:Print("Options open after the fight."); return false end
  view.tab = tab
  if tab == "options" then mainPage:Hide(); optionsPage:Show()
  else optionsPage:Hide(); mainPage:Show() end
  return true
end

local function build()
  frame = CreateFrame("Frame", "ForeverMagePanel", UIParent, "BackdropTemplate")
  frame:SetSize(W, 360)
  frame:SetFrameStrata("HIGH")
  frame:SetClampedToScreen(true)
  frame:SetMovable(true)
  frame:EnableMouse(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", function(self) if not InCombatLockdown() then self:StartMoving() end end)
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
  frame.title:SetPoint("TOPLEFT", 12, -10)
  frame.sub = text(frame, "GameFontHighlightSmall", THEME.dim[1], THEME.dim[2], THEME.dim[3])
  frame.sub:SetPoint("TOPLEFT", frame.title, "BOTTOMLEFT", 0, -2)
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 0, 0)
  close:SetScript("OnClick", function() Panel:Close() end)
  -- Gear: Options and back
  local gear = CreateFrame("Button", nil, frame)
  gear:SetSize(18, 18)
  gear:SetPoint("RIGHT", close, "LEFT", -2, 0)
  gear:SetNormalTexture("Interface\\Buttons\\UI-OptionsButton")
  gear:SetHighlightTexture("Interface\\Buttons\\UI-Common-MouseHilight", "ADD")
  gear:SetScript("OnClick", function()
    if showTab(view.tab == "options" and "main" or "options") then Panel:Refresh() end
  end)
  gear:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(view.tab == "options" and "Back to the kit" or "Options", 1, 1, 1)
    GameTooltip:Show()
  end)
  gear:SetScript("OnLeave", function() GameTooltip:Hide() end)
  frame.gear = gear
  frame:SetScript("OnHide", function() autoOpened = false end)
  tinsert(UISpecialFrames, "ForeverMagePanel")

  mainPage = CreateFrame("Frame", nil, frame)
  mainPage:SetPoint("TOPLEFT", 12, CONJURE_TOP)
  mainPage:SetPoint("BOTTOMRIGHT", -12, 10)
  buildConjure()
  buildReagents()
  buildOptions()
  optionsPage:Hide()
  frame:Hide()
  applyPoint()
end

local function combatSay()
  FMG:Print("the Mage Kit window can't open or close in combat.")
end

function Panel:Open(tab)
  if InCombatLockdown() then combatSay(); return end
  if not frame then build() end
  showTab(tab or "main")
  if not docked then applyPoint() end
  frame:Show()
  Panel:ApplySecure()
  Panel:Refresh()
end

function Panel:Close()
  if not frame or not frame:IsShown() then return end
  if InCombatLockdown() then combatSay(); return end
  frame:Hide()
end

function Panel:Toggle()
  if frame and frame:IsShown() then Panel:Close() else Panel:Open("main") end
end

function Panel:IsShown() return frame and frame:IsShown() or false end

-- A vendor selling a reagent you restock: show the window beside it
function Panel:OpenAtVendor()
  if InCombatLockdown() then return end
  if not frame then build() end
  local wasShown = frame:IsShown()
  local m = _G.MerchantFrame
  if m and m.IsShown and m:IsShown() then
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", m, "TOPRIGHT", 6, 0)
    docked = true
  end
  showTab("main")
  frame:Show()
  autoOpened = not wasShown
  Panel:ApplySecure()
  Panel:Refresh()
end

function Panel:CloseFromVendor()
  if not frame then return end
  if InCombatLockdown() then Panel.closeAfterCombat = autoOpened; return end
  if autoOpened and frame:IsShown() then frame:Hide() end
  autoOpened = false
  if docked then
    docked = false
    applyPoint()
  end
end

-- Escape can't hide a protected window in combat: drop it from the Escape
-- list for the fight, and put it back after.
local function setEscape(on)
  for i = #UISpecialFrames, 1, -1 do
    if UISpecialFrames[i] == "ForeverMagePanel" then table.remove(UISpecialFrames, i) end
  end
  if on then tinsert(UISpecialFrames, "ForeverMagePanel") end
end

function Panel:EnterCombat()
  if frame then setEscape(false) end
end

function Panel:AfterCombat()
  if not frame then return end
  setEscape(true)
  if Panel.closeAfterCombat then
    Panel.closeAfterCombat = nil
    Panel:CloseFromVendor()
  end
  if pending then Panel:ApplySecure() end
  if sizePending then setHeight(sizePending) end
  Panel:Refresh()
end

-- For tests
function Panel:Pending() return pending end
