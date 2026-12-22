-- Forever Mage: the mage bar
-- Two icons that stay on screen, like the poison bar:
--
--   Travel (left)        rune count on it. Click: a row of city icons pops
--                        up (teleports, and portals from level 40). Click a
--                        city to cast it; unlearned ones are grey.
--   Food & water (right) water count big, bread count in the corner.
--     Left-click   eat and drink: your best conjured water and food at once.
--                  Full mana = only eat, full health = only drink. With no
--                  conjured food or water in your bags it conjures instead.
--     Shift-click  conjure one (whichever is furthest below its top-up target)
--     Right-click  open the Mage Kit window
--     Glows when your duo partner asks for water, or you're running low.
--   Mana gem (third, once you know Conjure Mana Agate)
--     Left-click   use your best gem (works in combat; the macro lists every
--                  gem you hold, best first, so the next click after the
--                  cooldown uses the next one). No gem: conjures one.
--     Shift-click  conjure the best gem you know and don't carry
--     Shows the 2 minute cooldown and how many gems you carry.
--
-- Both buttons with spells or macros are SecureActionButtons, so a click
-- casts or uses items without the addon calling anything protected. Their
-- spell or macro, and the popup row, only change out of combat (you can't
-- eat, drink or teleport in a fight anyway); counts and the glow update any
-- time. Positioning: joins Blizzard's Edit Mode, with /fmage move as a
-- fallback.

local ADDON, ns = ...
local FMG = ns.FMG
local safe = FMG.safe

local Bar = {}
FMG.Bar = Bar

local SIZE, GAP, PAD = 36, 6, 6
local CITY = 30
local THEME = {
  bg     = { 0.086, 0.10, 0.14, 0.85 },
  border = { 0.24, 0.29, 0.43, 0.95 },
  blue   = { 0.56, 0.71, 1.0 },
  gold   = { 0.91, 0.76, 0.48 },
}
local ORANGE = { 1, 0.6, 0.25 }

local holder, overlay, flyout
local travelBtn, foodBtn, gemBtn
local cities = {}       -- flyout buttons: 1-3 teleports, 4-6 portals
local editing = false
local pending = false
local food = {}         -- latest FoodState()
local gems = {}         -- latest GemState()

---------------------------------------------------------------------------
-- What left-click eats and drinks (pure logic, tested)
---------------------------------------------------------------------------

-- Highest-rank conjured water or food in your bags (any rank, even ones you
-- were traded). Returns the rank row and its count, or nil.
function FMG:BestInBags(kind, count)
  count = count or function(id) return FMG:BagCount(id) end
  local list = kind == "water" and FMG.WATER or FMG.FOOD
  for i = #list, 1, -1 do
    local n = count(list[i].item)
    if n > 0 then return list[i], n end
  end
end

local function full(cur, max)
  cur, max = tonumber(safe(cur)), tonumber(safe(max))
  return cur ~= nil and max ~= nil and max > 0 and cur >= max
end

-- Health and mana right now: hpFull, manaFull (false when unreadable)
function FMG:FullNow()
  local hp = full(UnitHealth and UnitHealth("player"), UnitHealthMax and UnitHealthMax("player"))
  local mp = full(UnitPower and UnitPower("player", 0), UnitPowerMax and UnitPowerMax("player", 0))
  return hp, mp
end

-- The left-click macro. Drinks when mana isn't full, eats when health isn't;
-- when both are full (or neither can be used) it does both. nil when there's
-- nothing conjured in your bags.
function FMG:EatMacro(water, foodRow, hpFull, manaFull)
  local wantWater, wantFood = not manaFull, not hpFull
  if not (wantWater and water) and not (wantFood and foodRow) then wantWater, wantFood = true, true end
  local lines = {}
  if wantWater and water then lines[#lines + 1] = ("/use item:%d"):format(water.item) end
  if wantFood and foodRow then lines[#lines + 1] = ("/use item:%d"):format(foodRow.item) end
  if #lines == 0 then return nil end
  return table.concat(lines, "\n")
end

-- Everything the food button needs: what it shows and what each click does
function FMG:FoodState(hpFull, manaFull)
  local w, f = FMG:Conjure("water"), FMG:Conjure("food")
  local water, nw = FMG:BestInBags("water")
  local bread, nf = FMG:BestInBags("food")
  local st = { w = w, f = f, water = water, bread = bread, nWater = nw or 0, nFood = nf or 0 }
  st.macro = FMG:EatMacro(water, bread, hpFull, manaFull)
  -- Conjure: the top-up pick, else whichever you have none of, else water
  local pick = FMG:TopUpPick(w, f)
  if not pick then
    if not water and w.best then pick = w
    elseif not bread and f.best then pick = f
    elseif w.best then pick = w end
  end
  st.conjure = pick and pick.best and pick.best.spell or nil
  st.conjureKind = pick and pick.kind
  local limit = FMG:GetSetting("lowWater") or 0
  st.low = limit > 0 and ((w.best and st.nWater < limit) or (f.best and st.nFood < limit)) and true or false
  return st
end

-- Mana gems: which you carry (best first), the best you know, the best you
-- know but don't carry, and what each click does.
function FMG:GemState(known, count)
  known = known or function(id) return FMG:Known(id) end
  count = count or function(id) return FMG:BagCount(id) end
  local st = { held = {} }
  for i = #FMG.GEMS, 1, -1 do
    local g = FMG.GEMS[i]
    local has = count(g.item) > 0
    if has then st.held[#st.held + 1] = g end
    if known(g.spell) then
      st.best = st.best or g
      if not has and not st.missing then st.missing = g end
    end
  end
  st.known = st.best ~= nil
  if #st.held > 0 then
    local lines = {}
    for _, g in ipairs(st.held) do lines[#lines + 1] = ("/use item:%d"):format(g.item) end
    st.macro = table.concat(lines, "\n")
  end
  st.conjure = st.missing and st.missing.spell or nil
  return st
end

---------------------------------------------------------------------------
-- Position (saved in UIParent units)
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
  local p = FMG:DB().barPoint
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
  FMG:DB().barPoint = { "CENTER", "UIParent", "BOTTOMLEFT", math.floor(cx * rel + 0.5), math.floor(cy * rel + 0.5) }
  Bar:ApplyPosition()
end

---------------------------------------------------------------------------
-- Pieces
---------------------------------------------------------------------------

local function addGlow(b, size)
  b.glow = b:CreateTexture(nil, "OVERLAY")
  b.glow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
  b.glow:SetBlendMode("ADD")
  b.glow:SetSize(size * 1.9, size * 1.9)
  b.glow:SetPoint("CENTER")
  b.glow:SetAlpha(0)
  local ag = b.glow:CreateAnimationGroup()
  ag:SetLooping("BOUNCE")
  local a = ag:CreateAnimation("Alpha")
  a:SetFromAlpha(0.25); a:SetToAlpha(0.95); a:SetDuration(0.8)
  if a.SetSmoothing then a:SetSmoothing("IN_OUT") end
  b.pulse = ag
end

local function setGlow(b, color)
  if color then
    b.glow:SetVertexColor(color[1], color[2], color[3])
    if not b.pulse:IsPlaying() then b.pulse:Play() end
  else
    b.pulse:Stop(); b.glow:SetAlpha(0)
  end
end

local function makeIcon(name, parent, size, secure)
  local b = CreateFrame("Button", name, parent, secure and "SecureActionButtonTemplate" or nil)
  b:SetSize(size, size)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.edge = b:CreateTexture(nil, "BACKGROUND")
  b.edge:SetPoint("TOPLEFT", -1, 1); b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
  b.edge:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.95)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
  b.count:SetPoint("BOTTOMRIGHT", -2, 2)
  addGlow(b, size)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

---------------------------------------------------------------------------
-- The travel row
---------------------------------------------------------------------------

local function hideFlyout()
  if flyout and flyout:IsShown() and not InCombatLockdown() then flyout:Hide() end
end

local function setSpell(b, spell)
  if b.spellFor == spell then return end
  b:SetAttribute("type", spell and "spell" or nil)
  b:SetAttribute("spell", spell)
  b.spellFor = spell
end

local function cityTooltip(self)
  if not self.e then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, self.e.t.spell)
  else GameTooltip:SetText(FMG:SpellName(self.e.t.spell, self.e.t.city), 1, 1, 1) end
  if not self.e.known then GameTooltip:AddLine(FMG:TravelNote(self.e), 1, 0.42, 0.42) end
  GameTooltip:Show()
end

-- Fill and place the row (out of combat). Teleports on top, portals under
-- them once you're level 40.
local function layoutFlyout()
  local tele = FMG:TravelList(FMG.TELEPORTS)
  local port = FMG:Level() >= FMG.PORTAL_LEVEL and FMG:TravelList(FMG.PORTALS) or {}
  local rows = { tele, port }
  local cols, nrows = 0, 0
  for r, list in ipairs(rows) do
    if #list > 0 then nrows = nrows + 1 end
    cols = math.max(cols, #list)
    for i = 1, 3 do
      local b, e = cities[(r - 1) * 3 + i], list[i]
      b.e = e
      if e then
        setSpell(b, e.known and e.t.spell or nil)
        b.icon:SetTexture(FMG:SpellIcon(e.t.spell))
        b.icon:SetDesaturated(not e.known)
        b.icon:SetAlpha(e.known and 1 or 0.45)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", flyout, "TOPLEFT", PAD + (i - 1) * (CITY + 4), -PAD - (nrows - 1) * (CITY + 4))
        b:Show()
      else
        setSpell(b, nil)
        b:Hide()
      end
    end
  end
  flyout.note:SetShown(#port == 0 and FMG:Level() < FMG.PORTAL_LEVEL)
  local h = PAD * 2 + nrows * CITY + math.max(nrows - 1, 0) * 4
  if flyout.note:IsShown() then
    flyout.note:ClearAllPoints()
    flyout.note:SetPoint("TOP", flyout, "TOP", 0, -h + PAD - 2)
    h = h + 12
  end
  flyout:SetSize(math.max(PAD * 2 + cols * CITY + math.max(cols - 1, 0) * 4, 110), h)
end

local function openFlyout()
  if InCombatLockdown() then FMG:Print("the travel row can't open in combat."); return end
  if flyout:IsShown() then flyout:Hide(); return end
  layoutFlyout()
  flyout:ClearAllPoints()
  local _, y = holder:GetCenter()
  if y and y > UIParent:GetHeight() / 2 then
    flyout:SetPoint("TOPLEFT", holder, "BOTTOMLEFT", 0, -4)
  else
    flyout:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 4)
  end
  flyout:Show()
end

local function buildFlyout()
  flyout = CreateFrame("Frame", "ForeverMageBarTravel", UIParent, "BackdropTemplate")
  flyout:SetFrameStrata("DIALOG")
  flyout:SetClampedToScreen(true)
  flyout:EnableMouse(true)
  if flyout.SetBackdrop then
    flyout:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    flyout:SetBackdropColor(0.05, 0.06, 0.08, 0.95)
    flyout:SetBackdropBorderColor(THEME.gold[1], THEME.gold[2], THEME.gold[3], 1)
  end
  for i = 1, 6 do
    local b = makeIcon("ForeverMageBarCity" .. i, flyout, CITY, true)
    b.count:Hide()
    b:SetScript("OnEnter", cityTooltip)
    b:SetScript("PostClick", function(self, _, down)
      if down or not self.spellFor then return end
      hideFlyout()
    end)
    b:Hide()
    cities[i] = b
  end
  flyout.note = flyout:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
  flyout.note:SetText(("Portals at level %d"):format(FMG.PORTAL_LEVEL))
  -- Closes when the mouse has been away for a few seconds, or with Escape
  local away = 0
  flyout:SetScript("OnUpdate", function(self, elapsed)
    local over = self:IsMouseOver(8, -8, -8, 8) or (holder and holder:IsMouseOver())
    away = over and 0 or (away + elapsed)
    if away > 3 then away = 0; hideFlyout() end
  end)
  flyout:SetScript("OnShow", function() away = 0 end)
  tinsert(UISpecialFrames, "ForeverMageBarTravel")
  flyout:Hide()
end

---------------------------------------------------------------------------
-- Tooltips
---------------------------------------------------------------------------

local GREEN, DIM, RED = { 0.5, 0.83, 0.42 }, { 0.66, 0.6, 0.48 }, { 1, 0.42, 0.42 }
local function line(text, c) GameTooltip:AddLine(text, c[1], c[2], c[3]) end

local function travelTooltip(self)
  if editing then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Teleports and portals", 1, 1, 1)
  line(("Rune of Teleportation: %d"):format(FMG:BagCount(FMG.RUNE_TELEPORT)), { 1, 0.82, 0 })
  if FMG:Level() >= FMG.PORTAL_LEVEL then
    line(("Rune of Portals: %d"):format(FMG:BagCount(FMG.RUNE_PORTALS)), { 1, 0.82, 0 })
  end
  line("Click: choose a city", GREEN)
  if FMG:Glowing("travel") then line("Your duo partner asked for a port", THEME.blue) end
  GameTooltip:Show()
end

local function foodTooltip(self)
  if editing then return end
  local st = food
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Food & water", 1, 1, 1)
  if st.water then line(("%s: %d"):format(FMG:ItemName(st.water.item, st.water.en), st.nWater), { 1, 0.82, 0 }) end
  if st.bread then line(("%s: %d"):format(FMG:ItemName(st.bread.item, st.bread.en), st.nFood), { 1, 0.82, 0 }) end
  if InCombatLockdown() then
    line("Eating, drinking and conjuring wait until the fight is over", RED)
  elseif st.macro then
    local drinks = st.water and st.macro:find("item:" .. st.water.item, 1, true)
    local eats = st.bread and st.macro:find("item:" .. st.bread.item, 1, true)
    line(("Left-click: %s"):format((drinks and eats) and "eat and drink" or (drinks and "drink" or "eat")), GREEN)
  elseif st.conjure then
    line("Left-click: conjure (none in your bags)", GREEN)
  end
  if st.conjure and st.macro then line("Shift-click: conjure one", GREEN) end
  line("Right-click: open the Mage Kit window", DIM)
  if FMG:Glowing("conjure") then line("Your duo partner asked for water", ORANGE) end
  GameTooltip:Show()
end

local function gemCooldown(item)
  local fn = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
  if not fn or not item then return 0, 0 end
  local ok, start, dur = pcall(fn, item)
  start, dur = ok and tonumber(safe(start)) or 0, ok and tonumber(safe(dur)) or 0
  return start, dur
end

local function gemTooltip(self)
  if editing then return end
  local st = gems
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  GameTooltip:SetText("Mana gem", 1, 1, 1)
  for _, g in ipairs(st.held or {}) do line(FMG:ItemName(g.item, g.en), { 1, 0.82, 0 }) end
  local start, dur = gemCooldown(st.held and st.held[1] and st.held[1].item)
  if dur > 1.5 then
    line(("Ready in %d sec"):format(math.ceil(start + dur - GetTime())), RED)
  end
  if st.macro then
    line("Left-click: use the best gem", GREEN)
    if st.conjure and not InCombatLockdown() then
      line(("Shift-click: conjure %s"):format(FMG:ItemName(st.missing.item, st.missing.en)), GREEN)
    end
  elseif st.conjure then
    if InCombatLockdown() then line("Conjuring waits until the fight is over", RED)
    else line(("Left-click: conjure %s"):format(FMG:ItemName(st.missing.item, st.missing.en)), GREEN) end
  end
  GameTooltip:Show()
end

---------------------------------------------------------------------------
-- Update: secure part out of combat, paint any time
---------------------------------------------------------------------------

local function wanted() return editing or FMG:GetSetting("showBar") end

local function applySecure()
  if not holder then return end
  -- Counts for the icon are read any time; the clicks only change out of combat
  local hp, mp = FMG:FullNow()
  food = FMG:FoodState(hp, mp)
  if InCombatLockdown() then pending = true; return end
  pending = false
  if Bar.positionPending then Bar:ApplyPosition() end
  local key = editing and "edit" or ((food.macro or "") .. "|" .. tostring(food.conjure))
  if foodBtn.secureFor ~= key then
    foodBtn.secureFor = key
    foodBtn:SetAttribute("type", nil)
    if editing then
      foodBtn:SetAttribute("type1", nil); foodBtn:SetAttribute("macrotext1", nil); foodBtn:SetAttribute("spell1", nil)
    elseif food.macro then
      foodBtn:SetAttribute("type1", "macro"); foodBtn:SetAttribute("macrotext1", food.macro); foodBtn:SetAttribute("spell1", nil)
    else
      foodBtn:SetAttribute("type1", food.conjure and "spell" or nil); foodBtn:SetAttribute("spell1", food.conjure); foodBtn:SetAttribute("macrotext1", nil)
    end
    local sc = (not editing) and food.conjure or nil
    foodBtn:SetAttribute("shift-type1", sc and "spell" or nil)
    foodBtn:SetAttribute("shift-spell1", sc)
  end
  -- Mana gem: shown once you know a gem spell (or carry one)
  gems = FMG:GemState()
  local gkey = editing and "edit" or ((gems.macro or "") .. "|" .. tostring(gems.conjure))
  if gemBtn.secureFor ~= gkey then
    gemBtn.secureFor = gkey
    gemBtn:SetAttribute("type", nil)
    if editing then
      gemBtn:SetAttribute("type1", nil); gemBtn:SetAttribute("macrotext1", nil); gemBtn:SetAttribute("spell1", nil)
    elseif gems.macro then
      gemBtn:SetAttribute("type1", "macro"); gemBtn:SetAttribute("macrotext1", gems.macro); gemBtn:SetAttribute("spell1", nil)
    else
      gemBtn:SetAttribute("type1", gems.conjure and "spell" or nil); gemBtn:SetAttribute("spell1", gems.conjure); gemBtn:SetAttribute("macrotext1", nil)
    end
    local sc = (not editing and gems.macro) and gems.conjure or nil
    gemBtn:SetAttribute("shift-type1", sc and "spell" or nil)
    gemBtn:SetAttribute("shift-spell1", sc)
  end
  local showGem = editing or gems.known or #gems.held > 0
  gemBtn:SetShown(showGem)
  local n = showGem and 3 or 2
  holder:SetSize(PAD * 2 + SIZE * n + GAP * (n - 1), PAD * 2 + SIZE)
  if wanted() then holder:Show() else holder:Hide(); hideFlyout() end
  if flyout:IsShown() then layoutFlyout() end
end

local function paintGem()
  local st = gems
  local g = (st.held and st.held[1]) or st.best or FMG.GEMS[1]
  gemBtn.icon:SetTexture(FMG:ItemIcon(g.item))
  local none = not editing and #(st.held or {}) == 0
  gemBtn.icon:SetDesaturated(none)
  gemBtn.icon:SetAlpha(none and 0.6 or 1)
  local n = editing and 2 or #(st.held or {})
  gemBtn.count:SetText(n > 1 and n or "")
  local start, dur = gemCooldown(not editing and st.held and st.held[1] and st.held[1].item)
  if dur > 1.5 and gemBtn.cd.SetCooldown then gemBtn.cd:SetCooldown(start, dur)
  elseif gemBtn.cd.Clear then gemBtn.cd:Clear() end
end

local function paint()
  if not holder then return end
  paintGem()
  -- Travel: faction capital icon, rune count, blue glow when asked for a port
  travelBtn.icon:SetTexture(FMG:SpellIcon(FMG:Faction() == "Alliance" and 3561 or 3567))
  travelBtn.count:SetText(editing and "4" or FMG:BagCount(FMG.RUNE_TELEPORT))
  setGlow(travelBtn, (not editing and FMG:Glowing("travel")) and THEME.blue or nil)
  -- Food & water
  local st = food
  local water = st.water or (st.w and st.w.best) or FMG.WATER[1]
  local bread = st.bread or (st.f and st.f.best) or FMG.FOOD[1]
  foodBtn.icon:SetTexture(FMG:ItemIcon(water.item))
  foodBtn.icon:SetDesaturated(not editing and st.nWater == 0 and st.nFood == 0)
  foodBtn.mini:SetTexture(FMG:ItemIcon(bread.item))
  foodBtn.count:SetText(editing and "20" or (st.nWater or 0))
  foodBtn.miniCount:SetText(editing and "20" or (st.nFood or 0))
  local asked = FMG:Glowing("conjure")
  setGlow(foodBtn, (not editing and (asked or st.low)) and ORANGE or nil)
  if st.low and not asked then foodBtn.count:SetTextColor(ORANGE[1], ORANGE[2], ORANGE[3])
  else foodBtn.count:SetTextColor(1, 1, 1) end
end

function Bar:Update()
  if not holder then return end
  applySecure()
  paint()
end

-- Twice a second out of combat: health and mana change what left-click
-- eats. Only touches the button when the macro would change.
function Bar:Tick()
  if not holder or InCombatLockdown() or not holder:IsShown() then return end
  local hp, mp = FMG:FullNow()
  local macro = FMG:EatMacro(food.water, food.bread, hp, mp)
  if macro ~= food.macro then Bar:Update() end
end

function Bar:EnterCombat()
  if flyout and flyout:IsShown() then flyout:Hide() end
end

function Bar:AfterCombat()
  Bar:Update()
end

-- For tests
function Bar:Buttons() return travelBtn, foodBtn, cities, flyout, gemBtn end
function Bar:Gems() return gems end
function Bar:State() return food end
function Bar:OpenTravel() openFlyout() end

---------------------------------------------------------------------------
-- Edit Mode and /fmage move
---------------------------------------------------------------------------

local function enterEdit()
  if not holder or InCombatLockdown() then return end
  editing = true
  hideFlyout()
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
  if InCombatLockdown() then FMG:Print("can't move the bar in combat."); return end
  if editing then exitEdit(); FMG:Print("bar locked.")
  else enterEdit(); FMG:Print("drag the bar, then /fmage move again to lock.") end
end

function Bar:Editing() return editing end

---------------------------------------------------------------------------
-- Build (from Core on PLAYER_LOGIN, mages only)
---------------------------------------------------------------------------

function Bar:Build()
  holder = CreateFrame("Frame", "ForeverMageBar", UIParent, "BackdropTemplate")
  holder:SetFrameStrata("MEDIUM")
  holder:SetClampedToScreen(true)
  holder:SetMovable(true)
  holder:SetSize(PAD * 2 + SIZE * 2 + GAP, PAD * 2 + SIZE)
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

  -- Travel: a plain button (the city icons in its row are the secure ones)
  travelBtn = makeIcon("ForeverMageBarTravelButton", holder, SIZE, false)
  travelBtn:SetPoint("TOPLEFT", PAD, -PAD)
  travelBtn:SetScript("OnClick", function(_, _, down)
    if down or editing then return end
    openFlyout()
  end)
  travelBtn:RegisterForClicks("AnyUp")
  travelBtn:SetScript("OnEnter", travelTooltip)

  -- Food & water: secure; left = eat/drink (or conjure), shift-left =
  -- conjure, right = the window (no secure action, so PostClick opens it)
  foodBtn = makeIcon("ForeverMageBarFood", holder, SIZE, true)
  foodBtn:SetPoint("TOPLEFT", travelBtn, "TOPRIGHT", GAP, 0)
  foodBtn.mini = foodBtn:CreateTexture(nil, "OVERLAY")
  foodBtn.mini:SetSize(15, 15)
  foodBtn.mini:SetPoint("TOPLEFT", 1, -1)
  foodBtn.mini:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  foodBtn.miniCount = foodBtn:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
  foodBtn.miniCount:SetPoint("TOPLEFT", foodBtn.mini, "BOTTOMLEFT", 0, -1)
  foodBtn:SetScript("PostClick", function(_, button, down)
    if down or editing then return end
    if button == "RightButton" then FMG:TogglePanel() end
  end)
  foodBtn:SetScript("OnEnter", foodTooltip)

  -- Mana gem: secure; left = use (or conjure), shift-left = conjure
  gemBtn = makeIcon("ForeverMageBarGem", holder, SIZE, true)
  gemBtn:SetPoint("TOPLEFT", foodBtn, "TOPRIGHT", GAP, 0)
  gemBtn.cd = CreateFrame("Cooldown", nil, gemBtn, "CooldownFrameTemplate")
  gemBtn.cd:SetAllPoints()
  gemBtn:SetScript("OnEnter", gemTooltip)
  gemBtn:Hide()

  buildFlyout()

  -- Edit Mode box: blue, above the buttons, takes the drag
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
  overlay:SetScript("OnDragStop", function()
    holder:StopMovingOrSizing()
    if not InCombatLockdown() then savePosition() end
  end)
  local lbl = overlay:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  lbl:SetPoint("BOTTOM", overlay, "TOP", 0, 2)
  lbl:SetText("Forever Mage")
  overlay:Hide()

  holder:Hide()
  Bar:ApplyPosition()

  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Bar)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Bar)
  end
  FMG:OnSetting("showBar", function() Bar:Update() end)
  FMG:OnSetting("lowWater", function() Bar:Update() end)
  C_Timer.NewTicker(0.5, function() FMG:Try("bar tick", Bar.Tick, Bar) end)
  Bar:Update()
end
