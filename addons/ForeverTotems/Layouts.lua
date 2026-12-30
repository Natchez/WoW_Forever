-- Forever Totems: the three layouts
--
--   Bar         Earth, Fire, Water, Air (your set), Drop set, Totemic Recall
--               and an arrow. The arrow opens a column above each slot with
--               every totem of that element (or keep them open in Options).
--   Ring        One button. Click it: a ring opens around it, your set on the
--               inside, every totem on the outside, an element per quarter.
--               Right-click it: drop your set (one totem per press).
--   Totem pole  A carved pole: Drop set on top, then Air, Fire, Water and
--               Earth, Totemic Recall at the roots. Each totem's spirit bar
--               drains as it runs out. Mouse wheel on a totem swaps it for
--               the next one of its element; right-click opens them all in a
--               row. When every element you have is down the pole
--               lights up.
--
-- Everywhere: click a totem to cast it, Shift-click a totem in a list (also in combat) to
-- make it that element's set totem. Totems that are down show their time
-- left; a totem that dies or runs out in combat flashes red.
--
-- Casting buttons are SecureActionButtons; the lists open and close through
-- secure handlers, so they work in combat. What's in them only changes out
-- of combat. Positioning: Edit Mode, or /ftotem move.

local ADDON, ns = ...
local FTO = ns.FTO
local safe = FTO.safe
local Keys = FTO.Keys

local Layouts = {}
FTO.Layouts = Layouts

local THEME = {
  bg     = { 0.086, 0.10, 0.14, 0.85 },
  border = { 0.24, 0.29, 0.43, 0.95 },
  gold   = { 0.91, 0.76, 0.48 },
  wood   = { 0.36, 0.23, 0.13 },
  woodHi = { 0.52, 0.34, 0.19 },
}
local SLOT, SMALL, GAP, PAD = 36, 30, 5, 7
local EDGE = "Interface\\Tooltips\\UI-Tooltip-Border" -- rounded corners
local INSET = 3 -- icon inset inside the rounded edge
local COLBASE = PAD + 5 -- first totem in a bar column: its panel sits 1px above the bar

-- A rounded frame (backdrop) that answers SetColorTexture / SetVertexColor
-- like the flat textures it replaced
local function rounded(parent, edgeSize, bg)
  local f = CreateFrame("Frame", nil, parent, "BackdropTemplate")
  if f.SetBackdrop then
    f:SetBackdrop({ bgFile = bg and "Interface\\Buttons\\WHITE8x8" or nil, edgeFile = EDGE, edgeSize = edgeSize,
                    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  end
  function f:SetColorTexture(r, g, b, a) if self.SetBackdropBorderColor then self:SetBackdropBorderColor(r, g, b, a or 1) end end
  f.SetVertexColor = f.SetColorTexture
  function f:SetFill(r, g, b, a) if self.SetBackdropColor then self:SetBackdropColor(r, g, b, a or 1) end end
  return f
end
Layouts.Rounded = rounded

local holder, overlay
local views = {}      -- bar, ring, pole: { frame, Layout(), toggler, size() }
local all = {}        -- every button that shows a totem
local editing, binding, pending = false, false, false

---------------------------------------------------------------------------
-- Buttons
---------------------------------------------------------------------------

-- An element shows only once you know one of its totems
local function shown(el)
  return FTO:SetTotem(el) ~= nil
end

-- The totems to pick from for an element: every one but your set totem,
-- which already sits on the slot
local function picks(el, unl)
  local set, out = FTO:SetTotem(el), {}
  for _, x in ipairs(FTO:Totems(el, unl)) do
    if x.t ~= set then out[#out + 1] = x end
  end
  return out
end

local function elColor(el)
  local e = FTO.byElement[el]
  return e and e.color or THEME.border
end

local function newButton(name, parent, size, secure)
  local b = CreateFrame("Button", name, parent, secure ~= false and "SecureActionButtonTemplate" or nil)
  b:SetSize(size, size)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.back = b:CreateTexture(nil, "BACKGROUND")
  b.back:SetPoint("TOPLEFT", 2, -2); b.back:SetPoint("BOTTOMRIGHT", -2, 2)
  b.back:SetColorTexture(0.05, 0.06, 0.08, 0.9)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", INSET, -INSET); b.icon:SetPoint("BOTTOMRIGHT", -INSET, INSET)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
  local hl = b:GetHighlightTexture()
  if hl then hl:ClearAllPoints(); hl:SetPoint("TOPLEFT", INSET, -INSET); hl:SetPoint("BOTTOMRIGHT", -INSET, INSET) end
  b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cd:SetPoint("TOPLEFT", INSET, -INSET); b.cd:SetPoint("BOTTOMRIGHT", -INSET, INSET)
  b.edge = rounded(b, size >= SLOT and 12 or 10)
  b.edge:SetAllPoints()
  b.edge:SetFrameLevel(b.cd:GetFrameLevel() + 1)
  b.edge:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 1)
  -- text sits above the edge
  b.text = CreateFrame("Frame", nil, b)
  b.text:SetAllPoints()
  b.text:SetFrameLevel(b.edge:GetFrameLevel() + 1)
  if b.cd.SetHideCountdownNumbers then b.cd:SetHideCountdownNumbers(true) end
  b.key = b.text:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmallGray")
  b.key:SetPoint("TOPRIGHT", -4, -4)
  b.time = b.text:CreateFontString(nil, "OVERLAY", size >= SLOT and "NumberFontNormal" or "NumberFontNormalSmall")
  b.time:SetPoint("BOTTOM", 0, 4)
  -- time-left bar along the bottom edge
  b.bar = b:CreateTexture(nil, "OVERLAY")
  b.bar:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", INSET, -3)
  b.bar:SetHeight(2)
  b.bar:Hide()
  -- glow while its totem is down; red flash when one dies in combat
  b.glow = rounded(b, 14)
  b.glow:SetPoint("TOPLEFT", -4, 4); b.glow:SetPoint("BOTTOMRIGHT", 4, -4)
  b.glow:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
  b.glow:SetAlpha(0)
  b.flash = b:CreateTexture(nil, "OVERLAY", nil, 2)
  b.flash:SetPoint("TOPLEFT", INSET, -INSET); b.flash:SetPoint("BOTTOMRIGHT", -INSET, INSET)
  b.flash:SetColorTexture(1, 0.2, 0.15, 0.6)
  b.flash:SetAlpha(0)
  local ag = b.flash:CreateAnimationGroup()
  local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.25); a1:SetOrder(1)
  local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(0.35); a2:SetOrder(2)
  ag:SetLooping("REPEAT")
  b.flashAnim = ag
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  all[#all + 1] = b
  return b
end

local function setColor(b, el)
  local c = elColor(el)
  b.edge:SetColorTexture(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 1)
  b.bar:SetColorTexture(c[1], c[2], c[3], 1)
  b.glow:SetVertexColor(c[1], c[2], c[3])
end

local function setSpell(b, spell)
  if b.spellFor == spell then return end
  b:SetAttribute("type1", spell and "spell" or nil)
  b:SetAttribute("spell1", spell)
  b.spellFor = spell
end

local function tooltip(self)
  if editing then return end
  GameTooltip:SetOwner(self, "ANCHOR_TOP")
  local t = self.totem
  if t then
    local id = FTO:Known(t) or t.ranks[1]
    if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, id)
    else GameTooltip:SetText(t.name, 1, 1, 1) end
    if not FTO:Known(t) then
      GameTooltip:AddLine(t.talent and "A talent" or ("Learned at level %d"):format(t.lv), 1, 0.42, 0.42)
    end
    local a = FTO:IsDown(t)
    if a and a.left then GameTooltip:AddLine(("Down: %s left"):format(FTO.Clock(a.left)), 0.5, 0.83, 0.42) end
  elseif self.tip then
    GameTooltip:SetText(self.tip[1], 1, 1, 1)
  end
  for i = 2, #(self.tip or {}) do GameTooltip:AddLine(self.tip[i], 0.66, 0.6, 0.48) end
  if self.pick and t and FTO:Known(t) and FTO:SetTotem(t.el) ~= t then
    GameTooltip:AddLine(("Shift-click: make it your %s totem"):format(FTO.byElement[t.el].name), 0.66, 0.6, 0.48)
  end
  local k = Keys.KeyFor(self.bindCmd)
  if k then GameTooltip:AddLine("Key: " .. k, 0.5, 0.71, 1) end
  if binding then GameTooltip:AddLine("Press a key to bind it here. Backspace clears.", 0.5, 0.71, 1) end
  GameTooltip:Show()
end

-- Put a totem on a button (out of combat). opts: set = true for a set slot
-- (its key follows your set), pick = true lets Shift-click pick it.
local function assign(b, t, opts)
  opts = opts or {}
  b.totem, b.el, b.set, b.pick = t, t and t.el or opts.el, opts.set, opts.pick
  if not t then
    setSpell(b, nil)
    b.icon:SetTexture(nil)
    b.bindCmd = opts.set and opts.el and Keys.SetCmd(opts.el) or nil
    b.bindLabel = opts.el and ("your " .. FTO.byElement[opts.el].name .. " totem") or nil
    setColor(b, opts.el)
    b.icon:SetColorTexture(0.1, 0.1, 0.12, 0.8)
    return
  end
  local known = FTO:Known(t)
  setSpell(b, known and FTO:SpellName(t) or nil)
  b:SetAttribute("ftel", opts.pick and FTO.byElement[t.el].index or nil)
  if opts.pick then
    b:SetAttribute("shift-type1", "macro")
    b:SetAttribute("shift-macrotext1", "/stopmacro")
  end
  b.icon:SetTexture(FTO:SpellIcon(t))
  b.icon:SetDesaturated(not known)
  b.icon:SetAlpha(known and 1 or 0.4)
  setColor(b, t.el)
  if opts.set then
    b.bindCmd, b.bindLabel = Keys.SetCmd(t.el), "your " .. FTO.byElement[t.el].name .. " totem"
  else
    b.bindCmd, b.bindLabel = Keys.TotemCmd(t), t.name
  end
end

local function onPostClick(self, button, down)
  if down or editing then return end
  if self.pick and self.totem and IsShiftKeyDown() and button == "LeftButton" then
    if InCombatLockdown() then
      if Layouts.picker and FTO:Known(self.totem) then Layouts:PickedInCombat(self.totem) end
      return
    end
    if FTO:Known(self.totem) then
      FTO:PickSetTotem(self.totem)
      FTO:Print(("%s is your %s totem now."):format(self.totem.name, FTO.byElement[self.totem.el].name))
    end
  end
end

local function totemButton(name, parent, size)
  local b = newButton(name, parent, size)
  b:SetScript("OnEnter", tooltip)
  b:SetScript("PostClick", onPostClick)
  return b
end

-- Tool buttons: Drop set (macro) and Totemic Recall / Call (spells)
local function dropButton(name, parent, size)
  local b = newButton(name, parent, size)
  b:SetAttribute("type1", "macro")
  b.icon:SetColorTexture(0.07, 0.08, 0.11, 1)
  b.minis = {}
  for i = 1, #FTO.ELEMENTS do
    local m = b:CreateTexture(nil, "ARTWORK", nil, 1)
    m:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    b.minis[i] = m
  end
  b.edge:SetColorTexture(THEME.gold[1], THEME.gold[2], THEME.gold[3], 1)
  b.bindCmd, b.bindLabel = Keys.DROP, "Drop set"
  b.tip = { "Drop set", "Click once per totem: Earth, Fire, Water, Air.", "Starts over after 10 seconds." }
  b:SetScript("OnEnter", tooltip)
  return b
end

-- Fill the Drop set button with your set's icons: 2x2 on a square button,
-- a row of four on a wide one. Elements you don't have show their colour.
local function updateDrop(b)
  local w, h = b:GetWidth(), b:GetHeight()
  local inner = INSET + 1
  local cols = (w >= h * 2) and 4 or 2
  local rows = math.ceil(#FTO.ELEMENTS / cols)
  local cw = (w - inner * 2 - (cols - 1)) / cols
  local ch = (h - inner * 2 - (rows - 1)) / rows
  for i, e in ipairs(FTO.ELEMENTS) do
    local m = b.minis[i]
    local c, r = (i - 1) % cols, math.floor((i - 1) / cols)
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", b, "TOPLEFT", inner + c * (cw + 1), -inner - r * (ch + 1))
    m:SetSize(cw, ch)
    local t = FTO:SetTotem(e.key)
    if t then
      m:SetTexture(FTO:SpellIcon(t)); m:SetVertexColor(1, 1, 1); m:SetAlpha(1)
    else
      m:SetColorTexture(e.color[1], e.color[2], e.color[3], 0.25)
    end
  end
end

local function toolButton(name, parent, size, tool, cmd)
  local b = newButton(name, parent, size)
  b.tool, b.bindCmd, b.bindLabel = tool, cmd, tool.name
  b:SetScript("OnEnter", function(self)
    if editing then return end
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    local id = FTO:Known(tool) or tool.ranks[1]
    if GameTooltip.SetSpellByID then pcall(GameTooltip.SetSpellByID, GameTooltip, id) else GameTooltip:SetText(tool.name) end
    local k = Keys.KeyFor(self.bindCmd)
    if k then GameTooltip:AddLine("Key: " .. k, 0.5, 0.71, 1) end
    GameTooltip:Show()
  end)
  return b
end

local function updateTool(b)
  local known = FTO:Known(b.tool)
  setSpell(b, known and FTO:SpellName(b.tool) or nil)
  b.icon:SetTexture(FTO:SpellIcon(b.tool))
  return known
end

-- A frame that secure handlers may show and hide in combat
local function popFrame(name, parent)
  local f = CreateFrame("Frame", name, parent, "SecureHandlerBaseTemplate")
  f:SetSize(1, 1)
  f:Hide()
  return f
end

-- Hidden secure button that toggles pops: refs[1] toggles; with `others`
-- they're hidden first (one row open at a time). all = true toggles every
-- ref together.
local function toggler(name, parent, pops, opts)
  local t = CreateFrame("Button", name, parent, "SecureHandlerClickTemplate")
  t:SetSize(1, 1)
  for i, p in ipairs(pops) do t:SetFrameRef("p" .. i, p) end
  t:SetAttribute("n", #pops)
  if opts and opts.together then
    t:SetAttribute("_onclick", [[
      local n = self:GetAttribute("n")
      local open = false
      for i = 1, n do if self:GetFrameRef("p" .. i):IsShown() then open = true end end
      for i = 1, n do local p = self:GetFrameRef("p" .. i); if open then p:Hide() else p:Show() end end
    ]])
  else
    t:SetAttribute("_onclick", [[
      local p = self:GetFrameRef("p1")
      local wasOpen = p:IsShown()
      local n = self:GetAttribute("n")
      for i = 2, n do self:GetFrameRef("p" .. i):Hide() end
      if wasOpen then p:Hide() else p:Show() end
    ]])
  end
  return t
end

-- A pool of totem buttons for lists
local function pool(prefix, parent, size)
  local list = {}
  return function(i)
    if not list[i] then
      list[i] = totemButton(prefix .. i, parent, size)
      Layouts:WrapPick(list[i])
    end
    return list[i]
  end, list
end

local function hideRest(list, from)
  for i = from, #list do
    local b = list[i]
    b.totem, b.bindCmd = nil, nil
    setSpell(b, nil)
    b:Hide()
  end
end

---------------------------------------------------------------------------
-- Bar
---------------------------------------------------------------------------

local function buildBar()
  local v = { name = "bar" }
  local f = CreateFrame("Frame", "ForeverTotemsBar", holder)
  f:SetAllPoints()
  v.frame = f
  v.slots = {}
  for i, e in ipairs(FTO.ELEMENTS) do
    local b = totemButton("ForeverTotemsBarSlot" .. i, f, SLOT)
    b:SetPoint("BOTTOMLEFT", PAD + (i - 1) * (SLOT + GAP), PAD)
    v.slots[i] = b
  end
  v.drop = dropButton("ForeverTotemsBarDrop", f, SLOT)
  v.drop:SetPoint("BOTTOMLEFT", v.slots[4], "BOTTOMRIGHT", GAP * 2, 0)
  v.recall = toolButton("ForeverTotemsBarRecall", f, SLOT, FTO.RECALL, Keys.RECALL)
  v.recall:SetPoint("BOTTOMLEFT", v.drop, "BOTTOMRIGHT", GAP, 0)
  v.cols = popFrame("ForeverTotemsBarColumns", f)
  v.cols:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, PAD + SLOT)
  v.get, v.list = pool("ForeverTotemsBarList", v.cols, SMALL)
  v.colBg = {}
  for i = 1, #FTO.ELEMENTS do
    local p = rounded(v.cols, 10, true)
    p:SetFill(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
    p:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.9)
    p:SetFrameLevel(math.max(0, v.cols:GetFrameLevel() - 1))
    p:Hide()
    v.colBg[i] = p
  end
  v.toggle = toggler("ForeverTotemsBarToggle", f, { v.cols })
  -- the visible arrow clicks the toggler
  v.arrow = newButton("ForeverTotemsBarArrow", f, 18)
  v.arrow:SetSize(18, SLOT)
  v.arrow.icon:ClearAllPoints(); v.arrow.icon:SetPoint("CENTER"); v.arrow.icon:SetSize(14, 14)
  v.divider = f:CreateTexture(nil, "ARTWORK")
  v.divider:SetSize(1, SLOT - 8)
  v.divider:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.8)
  v.arrow:SetAttribute("type1", "click")
  v.arrow:SetAttribute("clickbutton1", v.toggle)
  v.arrow.icon:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
  v.arrow.icon:SetTexCoord(0, 1, 0, 1)
  v.arrow.bindCmd, v.arrow.bindLabel = Keys.OPEN, "Open / close every totem"
  v.arrow.tip = { "Every totem", "Opens and closes a column of every totem above each slot." }
  v.arrow:SetScript("OnEnter", tooltip)

  function v.Layout()
    local unl = FTO:GetSetting("unlearned")
    local n, tallest = 0, 0
    local col, last = 0, nil
    for i, e in ipairs(FTO.ELEMENTS) do
      local slot = v.slots[i]
      if shown(e.key) then
        assign(slot, FTO:SetTotem(e.key), { set = true, el = e.key })
        slot:ClearAllPoints()
        slot:SetPoint("BOTTOMLEFT", PAD + col * (SLOT + GAP), PAD)
        slot:Show()
        local list = picks(e.key, unl)
        tallest = math.max(tallest, #list)
        local p = v.colBg[i]
        p:ClearAllPoints()
        p:SetPoint("BOTTOMLEFT", v.cols, "BOTTOMLEFT", PAD + col * (SLOT + GAP) + (SLOT - SMALL) / 2 - 4, COLBASE - 4)
        p:SetSize(SMALL + 8, #list * (SMALL + GAP) - GAP + 8)
        p:SetShown(#list > 0)
        for r, x in ipairs(list) do
          n = n + 1
          local b = v.get(n)
          assign(b, x.t, { pick = true })
          b:ClearAllPoints()
          b:SetPoint("BOTTOMLEFT", v.cols, "BOTTOMLEFT", PAD + col * (SLOT + GAP) + (SLOT - SMALL) / 2, COLBASE + (r - 1) * (SMALL + GAP))
          b:Show()
        end
        col, last = col + 1, slot
      else
        slot:Hide()
        v.colBg[i]:Hide()
      end
    end
    hideRest(v.list, n + 1)
    v.drop:ClearAllPoints()
    -- divider between your totems and the tools
    local x = PAD + col * (SLOT + GAP) + GAP
    v.divider:ClearAllPoints()
    v.divider:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x - GAP - 1, PAD + 4)
    v.divider:SetShown(col > 0)
    v.drop:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x, PAD)
    x = x + SLOT
    local hasRecall = updateTool(v.recall)
    v.recall:SetShown(hasRecall and true or false)
    if hasRecall then
      v.recall:ClearAllPoints()
      v.recall:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x + GAP, PAD)
      x = x + GAP + SLOT
    end
    local open = FTO:GetSetting("barOpen")
    v.arrow:ClearAllPoints()
    v.arrow:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", x + GAP, PAD)
    v.arrow:SetShown(not open)
    if not open then x = x + GAP + 18 end
    v.drop:SetAttribute("macrotext1", FTO:DropMacro())
    updateDrop(v.drop)
    if open then v.cols:Show() end
    v.width = x + PAD
    v.height = PAD * 2 + SLOT
    v.colsHeight = tallest * (SMALL + GAP)
  end
  function v.Size() return v.width or 200, v.height or 48 end
  v.toggler = v.toggle
  v.pops = { v.cols }
  v.setButtons = v.slots
  return v
end

---------------------------------------------------------------------------
-- Ring
---------------------------------------------------------------------------

local R1, R2, RINNER, ROUTER, RCENTER = 52, 104, 32, 26, 40
local RING_CLOCKWISE = { "air", "fire", "earth", "water" } -- from the top, clockwise

local function buildRing()
  local v = { name = "ring" }
  local size = (R2 + ROUTER) * 2 + 8
  local f = CreateFrame("Frame", "ForeverTotemsRing", holder)
  f:SetAllPoints()
  v.frame = f
  v.ring = popFrame("ForeverTotemsRingPop", f)
  v.ring:SetAllPoints(f)
  -- the ring track: dotted circles, the outer one in each element's colour
  v.dots = {}
  local function track(r, step, sz, colorFor, keep)
    for deg = 0, 359, step do
      local d = v.ring:CreateTexture(nil, "BACKGROUND")
      if keep then v.dots[#v.dots + 1] = { tex = d, deg = deg } end
      d:SetSize(sz, sz)
      local a = math.rad(deg)
      d:SetPoint("CENTER", f, "CENTER", r * math.cos(a), r * math.sin(a))
      local c = colorFor(deg)
      d:SetColorTexture(c[1], c[2], c[3], c[4])
    end
  end
  track(R2, 4, 3, function(deg)
    local best, bd = nil, 999
    for _, e in ipairs(FTO.ELEMENTS) do
      local dd = math.abs(((deg - e.angle + 180) % 360) - 180)
      if dd < bd then best, bd = e, dd end
    end
    local c = best.color
    return { c[1], c[2], c[3], 0.75 }
  end, true)
  track(R1, 6, 3, function() return { THEME.gold[1], THEME.gold[2], THEME.gold[3], 0.6 } end)
  v.inner = {}
  for i, e in ipairs(FTO.ELEMENTS) do
    local b = totemButton("ForeverTotemsRingSet" .. i, v.ring, RINNER)
    local a = math.rad(e.angle)
    b:SetPoint("CENTER", f, "CENTER", R1 * math.cos(a), R1 * math.sin(a))
    v.inner[i] = b
  end
  v.recall = toolButton("ForeverTotemsRingRecall", v.ring, 22, FTO.RECALL, Keys.RECALL)
  v.recall:SetPoint("CENTER", f, "CENTER", R1 * 0.72, R1 * 0.72)
  v.call = toolButton("ForeverTotemsRingCall", v.ring, 22, FTO.CALL, Keys.CALL)
  v.call:SetPoint("CENTER", f, "CENTER", -R1 * 0.72, R1 * 0.72)
  v.get, v.list = pool("ForeverTotemsRingList", v.ring, ROUTER)
  v.toggle = toggler("ForeverTotemsRingToggle", f, { v.ring })
  v.center = newButton("ForeverTotemsRingCenter", f, RCENTER)
  v.center:SetPoint("CENTER")
  v.center:SetAttribute("type1", "click")
  v.center:SetAttribute("clickbutton1", v.toggle)
  v.center:SetAttribute("type2", "macro")
  v.center.icon:SetTexture(FTO:SpellIcon(FTO.RECALL))
  v.center.label = v.center:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  v.center.label:SetPoint("BOTTOM", v.center, "BOTTOM", 0, 2)
  v.center.label:SetText("totems")
  v.center.edge:SetColorTexture(THEME.gold[1], THEME.gold[2], THEME.gold[3], 1)
  v.center.bindCmd, v.center.bindLabel = Keys.OPEN, "the totem ring"
  v.center.tip = { "Totem ring", "Click: open or close the ring.", "Right-click: drop your set (once per totem)." }
  v.center:SetScript("OnEnter", tooltip)

  function v.Layout()
    local unl = FTO:GetSetting("unlearned")
    for i, e in ipairs(FTO.ELEMENTS) do
      local set = FTO:SetTotem(e.key)
      assign(v.inner[i], set, { set = true, el = e.key })
      v.inner[i]:SetShown(set ~= nil)
    end
    -- every other totem evenly around the outer ring, clockwise from the
    -- top, each element's group centred on its own side
    local groups, total = {}, 0
    for _, el in ipairs(RING_CLOCKWISE) do
      local list = shown(el) and picks(el, unl) or {}
      groups[#groups + 1] = { el = el, list = list }
      total = total + #list
    end
    local n = 0
    if total > 0 then
      local step = 360 / total
      local first
      for _, g in ipairs(groups) do if #g.list > 0 then first = g; break end end
      local start = FTO.byElement[first.el].angle + (#first.list - 1) / 2 * step
      local placed = {}
      for _, g in ipairs(groups) do
        for _, x in ipairs(g.list) do
          local b = v.get(n + 1)
          assign(b, x.t, { pick = true })
          placed[#placed + 1] = { deg = start - n * step, el = g.el }
          local a = math.rad(start - n * step)
          b:ClearAllPoints()
          b:SetPoint("CENTER", f, "CENTER", R2 * math.cos(a), R2 * math.sin(a))
          b:Show()
          n = n + 1
        end
      end
      -- colour the outer track by the totem nearest each dot
      for _, d in ipairs(v.dots) do
        local best, bd = nil, 999
        for _, p in ipairs(placed) do
          local dd = math.abs(((d.deg - p.deg + 180) % 360) - 180)
          if dd < bd then best, bd = p, dd end
        end
        local c = elColor(best.el)
        d.tex:SetColorTexture(c[1], c[2], c[3], 0.75)
      end
    end
    hideRest(v.list, n + 1)
    v.recall:SetShown(updateTool(v.recall) and true or false)
    v.call:SetShown(updateTool(v.call) and true or false)
    v.center:SetAttribute("macrotext2", FTO:DropMacro())
    if FTO:GetSetting("ringOpen") then v.ring:Show() end
  end
  function v.Size() return size, size end
  v.toggler = v.toggle
  v.pops = { v.ring }
  v.setButtons = v.inner
  return v
end

---------------------------------------------------------------------------
-- Totem pole
---------------------------------------------------------------------------

local POLE_ORDER = { "air", "fire", "water", "earth" } -- top to bottom
local SEG = SLOT

local function buildPole()
  local v = { name = "pole" }
  local f = CreateFrame("Frame", "ForeverTotemsPole", holder)
  f:SetAllPoints()
  v.frame = f
  -- the same dark rounded panel as the bar, standing up
  v.panel = rounded(f, 12, true)
  v.panel:SetAllPoints()
  v.panel:SetFrameLevel(math.max(0, f:GetFrameLevel() - 1))
  v.panel:SetFill(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
  v.panel:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.9)
  -- gold border that pulses when every element you have is down
  v.aura = rounded(f, 14)
  v.aura:SetPoint("TOPLEFT", -3, 3); v.aura:SetPoint("BOTTOMRIGHT", 3, -3)
  v.aura:SetColorTexture(THEME.gold[1], THEME.gold[2], THEME.gold[3], 1)
  v.aura:Hide()
  local ag = v.aura:CreateAnimationGroup()
  local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0.3); a1:SetToAlpha(1); a1:SetDuration(0.9); a1:SetOrder(1)
  local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0.3); a2:SetDuration(0.9); a2:SetOrder(2)
  ag:SetLooping("REPEAT")
  v.auraAnim = ag

  v.drop = dropButton("ForeverTotemsPoleDrop", f, SEG)
  v.div1 = f:CreateTexture(nil, "ARTWORK")
  v.div1:SetSize(SEG - 8, 1)
  v.div1:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.8)
  v.div2 = f:CreateTexture(nil, "ARTWORK")
  v.div2:SetSize(SEG - 8, 1)
  v.div2:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.8)

  v.segs, v.rows, v.rowBg, v.spirits = {}, {}, {}, {}
  local rows = {}
  for i in ipairs(POLE_ORDER) do
    local row = popFrame("ForeverTotemsPoleRow" .. i, f)
    row:SetSize(1, SMALL)
    local bg = rounded(row, 10, true)
    bg:SetFill(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
    bg:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.9)
    bg:SetFrameLevel(math.max(0, row:GetFrameLevel() - 1))
    rows[i], v.rows[i], v.rowBg[i] = row, row, bg
  end
  v.toggles = {}
  for i in ipairs(POLE_ORDER) do
    local refs = { rows[i] }
    for j = 1, #rows do if j ~= i then refs[#refs + 1] = rows[j] end end
    v.toggles[i] = toggler("ForeverTotemsPoleToggle" .. i, f, refs)
  end
  v.toggleAll = toggler("ForeverTotemsPoleToggleAll", f, rows, { together = true })

  for i, el in ipairs(POLE_ORDER) do
    local b = totemButton("ForeverTotemsPoleSeg" .. i, f, SEG)
    b:SetAttribute("type2", "click")
    b:SetAttribute("clickbutton2", v.toggles[i])
    b:EnableMouseWheel(true)
    b:SetScript("OnMouseWheel", function(_, delta)
      if InCombatLockdown() or editing then return end
      FTO:CycleSetTotem(el, delta > 0 and -1 or 1)
    end)
    b.tip = { nil }
    -- spirit bar beside the totem: drains as it runs out
    local c = elColor(el)
    local sp = f:CreateTexture(nil, "ARTWORK")
    sp:SetPoint("BOTTOMLEFT", b, "BOTTOMRIGHT", 3, INSET)
    sp:SetWidth(3)
    sp:SetColorTexture(c[1], c[2], c[3], 1)
    sp:Hide()
    v.spirits[i] = sp
    rows[i]:SetPoint("LEFT", b, "RIGHT", PAD + 6 + GAP + 4, 0)
    v.segs[i] = b
  end
  v.recall = toolButton("ForeverTotemsPoleRecall", f, SEG, FTO.RECALL, Keys.RECALL)
  v.call = toolButton("ForeverTotemsPoleCall", f, SEG, FTO.CALL, Keys.CALL)
  v.get, v.list = pool("ForeverTotemsPoleList", f, SMALL)

  function v.Layout()
    local unl = FTO:GetSetting("unlearned")
    local n, y = 0, PAD
    local function place(b)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
      y = y + SEG + GAP
    end
    local function divider(d)
      d:ClearAllPoints()
      d:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 4, -(y - 1))
      y = y + GAP
    end
    place(v.drop)
    divider(v.div1)
    for i, el in ipairs(POLE_ORDER) do
      local b = v.segs[i]
      local on = shown(el)
      b:SetShown(on)
      if not on then v.rows[i]:Hide(); v.spirits[i]:Hide() end
      if on then
        place(b)
        assign(b, FTO:SetTotem(el), { set = true, el = el })
        b.tip = { nil, "Mouse wheel: next " .. FTO.byElement[el].name .. " totem", "Right-click: all " .. FTO.byElement[el].name .. " totems" }
        local list = picks(el, unl)
        for j, x in ipairs(list) do
          n = n + 1
          local lb = v.get(n)
          lb:SetParent(v.rows[i])
          assign(lb, x.t, { pick = true })
          lb:ClearAllPoints()
          lb:SetPoint("LEFT", v.rows[i], "LEFT", (j - 1) * (SMALL + GAP), 0)
          lb:Show()
        end
        local bg = v.rowBg[i]
        bg:ClearAllPoints()
        bg:SetPoint("LEFT", v.rows[i], "LEFT", -4, 0)
        bg:SetSize(#list * (SMALL + GAP) - GAP + 8, SMALL + 8)
        bg:SetShown(#list > 0)
      end
    end
    hideRest(v.list, n + 1)
    local r1 = updateTool(v.recall) and true or false
    local r2 = updateTool(v.call) and true or false
    v.div2:SetShown(r1 or r2)
    if r1 or r2 then divider(v.div2) end
    v.recall:SetShown(r1); v.call:SetShown(r2)
    if r1 then place(v.recall) end
    if r2 then place(v.call) end
    v.drop:SetAttribute("macrotext1", FTO:DropMacro())
    updateDrop(v.drop)
    v.height = y - GAP + PAD
  end
  function v.Size() return PAD * 2 + SEG + 6, v.height or 220 end
  v.toggler = v.toggleAll
  v.pops = rows
  v.setButtons = v.segs
  return v
end

---------------------------------------------------------------------------
-- Showing the current layout
---------------------------------------------------------------------------

local function current() return views[FTO:GetSetting("layout")] or views.bar end

function Layouts:Toggler()
  local v = current()
  return v and v.toggler or nil
end

local function savePosition()
  local p, _, rp, x, y = holder:GetPoint()
  if p then FTO:DB().point = { p, "UIParent", rp, x, y } end
end

function Layouts:ApplyPosition()
  if not holder or InCombatLockdown() then return end
  local pt = FTO:DB().point
  holder:ClearAllPoints()
  holder:SetPoint(pt[1], UIParent, pt[3], pt[4], pt[5])
  holder:SetScale(FTO:GetSetting("scale") or 1)
end

-- Rebuild what's on the buttons (out of combat)
function Layouts:Layout()
  if not holder then return end
  if InCombatLockdown() then pending = true; return end
  pending = false
  local cur = current()
  for name, v in pairs(views) do
    if v ~= cur then
      v.frame:Hide()
      for _, p in ipairs(v.pops or {}) do p:Hide() end
    end
  end
  cur.Layout()
  Layouts.SyncPicker()
  cur.frame:Show()
  -- keep the middle where it was while the size changes
  local w, h = cur.Size()
  local cx, cy = holder:GetCenter()
  holder:SetSize(w, h)
  if cx and cy then
    holder:ClearAllPoints()
    holder:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx, cy)
    savePosition()
  end
  if binding then for _, p in ipairs(cur.pops or {}) do p:Show() end end
  holder:Show()
  Layouts:Hotkeys()
  Layouts:Tick()
end

function Layouts:Hotkeys()
  local show = FTO:GetSetting("hotkeys")
  for _, b in ipairs(all) do
    local k = show and Keys.KeyFor(b.bindCmd)
    b.key:SetText(k and Keys.Short(k) or "")
  end
end

-- Timers, glows, cooldowns (any time, also in combat)
function Layouts:Tick()
  if not holder or not holder:IsShown() then return end
  local timers = FTO:GetSetting("timers")
  local downs = {}
  for _, e in ipairs(FTO.ELEMENTS) do downs[e.key] = FTO:Active(e.key) end
  for _, b in ipairs(all) do
    if b:IsVisible() and b.totem then
      local a = downs[b.totem.el]
      -- only when this button's own totem is the one down (a newer totem of
      -- the same element replaces it)
      local mine = a and FTO:IsDown(b.totem) or nil
      if mine and mine.left and timers then
        b.time:SetText(FTO.Clock(mine.left))
        local frac = (mine.duration and mine.duration > 0) and math.max(0, math.min(1, mine.left / mine.duration)) or 0
        b.bar:SetWidth(math.max(1, (b:GetWidth() - INSET * 2) * frac))
        b.bar:Show()
      else
        b.time:SetText(""); b.bar:Hide()
      end
      b.glow:SetAlpha(mine and 0.9 or 0)
      local s, d = FTO:Cooldown(b.totem)
      if d and d > 1.6 then b.cd:SetCooldown(s, d) else b.cd:Clear() end
    end
  end
  -- totem pole: spirit bars and the aura
  local pole = views.pole
  if pole and pole.frame:IsShown() then
    local up, want = 0, 0
    for i, el in ipairs(POLE_ORDER) do
      local a, sp = downs[el], pole.spirits[i]
      if FTO:SetTotem(el) then want = want + 1 end
      if a then up = up + 1 end
      if a and a.left and a.duration and a.duration > 0 then
        sp:SetHeight(math.max(1, (SEG - INSET * 2) * math.min(1, a.left / a.duration)))
        sp:Show()
      else
        sp:Hide()
      end
    end
    local awake = want > 0 and up >= want -- every element you have is down
    pole.aura:SetShown(awake)
    if awake and not pole.auraAnim:IsPlaying() then pole.auraAnim:Play()
    elseif not awake then pole.auraAnim:Stop() end
  end
end

function Layouts:Flash(el)
  for _, b in ipairs(all) do
    if b.set and b.el == el and b:IsVisible() then
      b.flashAnim:Play()
      C_Timer.After(2.4, function() b.flashAnim:Stop(); b.flash:SetAlpha(0) end)
    end
  end
end

-- Bind mode: open every list so each totem can be hovered
function Layouts:BindMode(on)
  binding = on
  if InCombatLockdown() then return end
  local cur = current()
  for _, p in ipairs(cur.pops or {}) do
    if on then p:Show()
    elseif not ((cur.name == "bar" and FTO:GetSetting("barOpen")) or (cur.name == "ring" and FTO:GetSetting("ringOpen"))) then p:Hide() end
  end
  Layouts:Hotkeys()
end

---------------------------------------------------------------------------
-- Edit Mode and /ftotem move
---------------------------------------------------------------------------

local function enterEdit()
  if not holder or InCombatLockdown() then return end
  editing = true
  overlay:Show()
end

local function exitEdit()
  if not holder or not editing then return end
  editing = false
  overlay:Hide()
  holder:StopMovingOrSizing()
  if not InCombatLockdown() then savePosition() end
end

function Layouts:ToggleMove()
  if not holder then return end
  if InCombatLockdown() then FTO:Print("can't move the totems in combat."); return end
  if editing then exitEdit(); FTO:Print("locked.")
  else enterEdit(); FTO:Print("drag the totems, then /ftotem move again to lock.") end
end

function Layouts:Editing() return editing end

---------------------------------------------------------------------------
-- Picking a set totem in combat
-- WoW only lets secure snippets change buttons in a fight. Shift-clicking a
-- totem in a list runs this one: it puts that spell on every set button of
-- its element (bar, ring, pole and the hidden key button) and rebuilds the
-- Drop set macros. Lua then swaps the icons and saves the choice; the full
-- refresh happens after the fight.
---------------------------------------------------------------------------

local PICK_SNIPPET = [=[
  if down or button ~= "LeftButton" or not IsShiftKeyDown() then return end
  local el, spell = self:GetAttribute("ftel"), self:GetAttribute("spell1")
  if not el or not spell then return end
  owner:SetAttribute("name" .. el, spell)
  for n = 1, owner:GetAttribute("n" .. el) or 0 do
    local b = owner:GetFrameRef("s" .. el .. "_" .. n)
    if b then
      b:SetAttribute(owner:GetAttribute("st" .. el .. "_" .. n), "spell")
      b:SetAttribute(owner:GetAttribute("sa" .. el .. "_" .. n), spell)
    end
  end
  local m
  for i = 1, 4 do
    local nm = owner:GetAttribute("name" .. i)
    if nm then m = m and (m .. ", " .. nm) or nm end
  end
  if m then
    m = "/castsequence reset=10 " .. m
    for n = 1, owner:GetAttribute("nd") or 0 do
      local d = owner:GetFrameRef("d" .. n)
      if d then d:SetAttribute(owner:GetAttribute("da" .. n), m) end
    end
  end
]=]

function Layouts:WrapPick(b)
  if Layouts.picker and SecureHandlerWrapScript and not b.pickWrapped then
    pcall(SecureHandlerWrapScript, b, "OnClick", Layouts.picker, PICK_SNIPPET)
    b.pickWrapped = true
  end
end

local function buildPicker()
  if not SecureHandlerWrapScript then return end
  local h = CreateFrame("Frame", "ForeverTotemsPicker", UIParent, "SecureHandlerBaseTemplate")
  Layouts.picker = h
  local Keys = FTO.Keys
  local poleIndex = {}
  for j, el in ipairs(POLE_ORDER) do poleIndex[FTO.byElement[el].index] = j end
  for i = 1, #FTO.ELEMENTS do
    local refs = {
      { views.bar.slots[i], "type1", "spell1" },
      { views.ring.inner[i], "type1", "spell1" },
      { views.pole.segs[poleIndex[i]], "type1", "spell1" },
      { Keys and Keys:Button("ForeverTotemsSet" .. i), "type", "spell" },
    }
    local n = 0
    for _, r in ipairs(refs) do
      if r[1] then
        n = n + 1
        h:SetFrameRef("s" .. i .. "_" .. n, r[1])
        h:SetAttribute("st" .. i .. "_" .. n, r[2])
        h:SetAttribute("sa" .. i .. "_" .. n, r[3])
      end
    end
    h:SetAttribute("n" .. i, n)
  end
  local drops = {
    { views.bar.drop, "macrotext1" }, { views.pole.drop, "macrotext1" },
    { views.ring.center, "macrotext2" }, { Keys and Keys:Button("ForeverTotemsDrop"), "macrotext" },
  }
  local n = 0
  for _, d in ipairs(drops) do
    if d[1] then
      n = n + 1
      h:SetFrameRef("d" .. n, d[1])
      h:SetAttribute("da" .. n, d[2])
    end
  end
  h:SetAttribute("nd", n)
end

-- Out of combat: tell the snippet what your set is now
function Layouts.SyncPicker()
  local h = Layouts.picker
  if not h then return end
  for i, e in ipairs(FTO.ELEMENTS) do
    local t = FTO:SetTotem(e.key)
    h:SetAttribute("name" .. i, t and FTO:SpellName(t) or nil)
  end
end

-- After the snippet ran in combat: icons and the saved set
function Layouts:PickedInCombat(t)
  FTO:Set()[t.el] = t.name
  local icon = FTO:SpellIcon(t)
  for _, b in ipairs(all) do
    if b.set and b.el == t.el then
      b.totem = t
      b.icon:SetTexture(icon); b.icon:SetDesaturated(false); b.icon:SetAlpha(1)
    end
  end
  FTO:Print(("%s is your %s totem now."):format(t.name, FTO.byElement[t.el].name))
  FTO:Changed() -- the rest refreshes after the fight
end

---------------------------------------------------------------------------
-- Build (from Core on PLAYER_LOGIN, shamans only)
---------------------------------------------------------------------------

function Layouts:Build()
  holder = CreateFrame("Frame", "ForeverTotemsFrame", UIParent)
  holder:SetFrameStrata("MEDIUM")
  holder:SetClampedToScreen(true)
  holder:SetMovable(true)
  holder:SetSize(200, 48)
  Layouts:ApplyPosition()

  views.bar = buildBar()
  views.ring = buildRing()
  views.pole = buildPole()
  FTO:Try("picker", buildPicker)
  -- plain panel behind the bar only (the ring and pole draw their own)
  local bg = rounded(views.bar.frame, 12, true)
  bg:SetPoint("BOTTOMLEFT"); bg:SetPoint("BOTTOMRIGHT")
  bg:SetHeight(PAD * 2 + SLOT)
  bg:SetFrameLevel(math.max(0, views.bar.frame:GetFrameLevel() - 1))
  bg:SetFill(THEME.bg[1], THEME.bg[2], THEME.bg[3], THEME.bg[4])
  bg:SetColorTexture(THEME.border[1], THEME.border[2], THEME.border[3], 0.9)

  overlay = CreateFrame("Frame", nil, holder, "BackdropTemplate")
  overlay:SetPoint("TOPLEFT", -3, 3); overlay:SetPoint("BOTTOMRIGHT", 3, -3)
  overlay:SetFrameLevel((holder:GetFrameLevel() or 1) + 40)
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
  lbl:SetText("Forever Totems")
  overlay:Hide()

  if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("EditMode.Enter", enterEdit, Layouts)
    EventRegistry:RegisterCallback("EditMode.Exit", exitEdit, Layouts)
  end
  FTO:OnChanged(function() Layouts:Layout() end)
  for _, key in ipairs({ "layout", "unlearned", "barOpen", "ringOpen" }) do
    FTO:OnSetting(key, function()
      if InCombatLockdown() then pending = true; return end
      -- closing "keep open" closes the list too
      for _, v in pairs(views) do for _, p in ipairs(v.pops or {}) do p:Hide() end end
      Layouts:Layout()
    end)
  end
  FTO:OnSetting("scale", function() Layouts:ApplyPosition() end)
  FTO:OnSetting("hotkeys", function() Layouts:Hotkeys() end)
  FTO:OnSetting("timers", function() Layouts:Tick() end)
  C_Timer.NewTicker(0.25, function() FTO:Try("tick", Layouts.Tick, Layouts) end)
end
