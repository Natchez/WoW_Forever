-- Forever Totems: hotkeys
-- A hidden secure button per totem, per set slot (Earth, Fire, Water, Air
-- of your current set), plus Drop set, Totemic Recall, Totemic Call and
-- "open the totems". Each has a line in Key Bindings > AddOns > Forever
-- Totems (Bindings.xml), and /ftotem keys binds them the quick way: hover a
-- totem on screen and press a key.
--
-- The visible buttons carry .bindCmd, the binding command of the hidden
-- button they stand for, so a key bound while hovering the Fire slot of the
-- bar follows your set (it casts whatever your Fire totem is), and one
-- bound on Magma in the totem list always casts Magma.

local ADDON, ns = ...
local FTO = ns.FTO
local safe = FTO.safe

local Keys = {}
FTO.Keys = Keys

BINDING_HEADER_FOREVERTOTEMS = "Forever Totems"
_G["BINDING_NAME_CLICK ForeverTotemsDrop:LeftButton"] = "Drop your totem set (press once per totem)"
_G["BINDING_NAME_CLICK ForeverTotemsOpen:LeftButton"] = "Open / close every totem"
_G["BINDING_NAME_CLICK ForeverTotemsRecall:LeftButton"] = "Totemic Recall"
_G["BINDING_NAME_CLICK ForeverTotemsCall:LeftButton"] = "Totemic Call"
for i, e in ipairs(FTO.ELEMENTS) do
  _G["BINDING_NAME_CLICK ForeverTotemsSet" .. i .. ":LeftButton"] = "Your " .. e.name .. " totem (from your set)"
end
for i, t in ipairs(FTO.TOTEMS) do
  _G["BINDING_NAME_CLICK ForeverTotemsKey" .. i .. ":LeftButton"] = t.name
end

local buttons = {} -- name -> button

function Keys.Cmd(name) return "CLICK " .. name .. ":LeftButton" end
function Keys.TotemCmd(t) return Keys.Cmd("ForeverTotemsKey" .. t.index) end
function Keys.SetCmd(el) return Keys.Cmd("ForeverTotemsSet" .. FTO.byElement[el].index) end
Keys.DROP, Keys.OPEN = Keys.Cmd("ForeverTotemsDrop"), Keys.Cmd("ForeverTotemsOpen")
Keys.RECALL, Keys.CALL = Keys.Cmd("ForeverTotemsRecall"), Keys.Cmd("ForeverTotemsCall")

local function hidden(name)
  local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
  b:SetSize(1, 1)
  b:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -50, 50)
  b:SetAlpha(0)
  b:EnableMouse(false)
  b:RegisterForClicks("AnyUp", "AnyDown")
  buttons[name] = b
  return b
end

local function setSpell(b, spell)
  if b.spellFor == spell then return end
  b:SetAttribute("type", spell and "spell" or nil)
  b:SetAttribute("spell", spell)
  b.spellFor = spell
end

function Keys:Build()
  for _, t in ipairs(FTO.TOTEMS) do hidden("ForeverTotemsKey" .. t.index) end
  for i = 1, #FTO.ELEMENTS do hidden("ForeverTotemsSet" .. i) end
  hidden("ForeverTotemsRecall"); hidden("ForeverTotemsCall")
  local drop = hidden("ForeverTotemsDrop")
  drop:SetAttribute("type", "macro")
  local open = hidden("ForeverTotemsOpen")
  open:SetAttribute("type", "click")
  FTO:OnChanged(function() Keys:Update() end)
  Keys:BuildCatcher()
end

-- Spells and macros of the hidden buttons (out of combat)
function Keys:Update()
  if InCombatLockdown() then return end
  for _, t in ipairs(FTO.TOTEMS) do
    setSpell(buttons["ForeverTotemsKey" .. t.index], FTO:Known(t) and FTO:SpellName(t) or nil)
  end
  for i, e in ipairs(FTO.ELEMENTS) do
    local t = FTO:SetTotem(e.key)
    setSpell(buttons["ForeverTotemsSet" .. i], t and FTO:SpellName(t) or nil)
  end
  setSpell(buttons.ForeverTotemsRecall, FTO:Known(FTO.RECALL) and FTO:SpellName(FTO.RECALL) or nil)
  setSpell(buttons.ForeverTotemsCall, FTO:Known(FTO.CALL) and FTO:SpellName(FTO.CALL) or nil)
  buttons.ForeverTotemsDrop:SetAttribute("macrotext", FTO:DropMacro())
  buttons.ForeverTotemsOpen:SetAttribute("clickbutton", FTO.Layouts and FTO.Layouts:Toggler() or nil)
end

function Keys:Button(name) return buttons[name] end

-- "SHIFT-F" -> "sF", like the action bars
function Keys.Short(key)
  if not key then return "" end
  key = key:gsub("SHIFT%-", "s"):gsub("CTRL%-", "c"):gsub("ALT%-", "a")
  key = key:gsub("NUMPAD", "n"):gsub("BUTTON", "M"):gsub("MOUSEWHEELUP", "wU"):gsub("MOUSEWHEELDOWN", "wD")
  return key
end

function Keys.KeyFor(cmd)
  if not cmd or not GetBindingKey then return nil end
  local ok, k = pcall(GetBindingKey, cmd)
  return ok and safe(k) or nil
end

---------------------------------------------------------------------------
-- Bind mode: hover a totem, press a key. Esc finishes, Backspace clears.
---------------------------------------------------------------------------

local catcher, banner
local MODS = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, UNKNOWN = true }

local function hovered()
  local f
  if GetMouseFoci then local l = GetMouseFoci(); f = l and l[1] end
  if not f and GetMouseFocus then f = GetMouseFocus() end
  while f do
    if f.bindCmd then return f end
    f = f.GetParent and f:GetParent() or nil
  end
end

local function save()
  if SaveBindings then pcall(SaveBindings, (GetCurrentBindingSet and GetCurrentBindingSet()) or 1) end
end

-- Bind `key` (e.g. "SHIFT-Q") to a command, clearing its old keys first so
-- each totem has one key. Returns true when bound.
function Keys:Bind(cmd, key)
  if InCombatLockdown() or not cmd or not key then return false end
  local old = { GetBindingKey(cmd) }
  for _, k in ipairs(old) do if safe(k) then SetBinding(k) end end
  local ok = SetBinding(key, cmd)
  if ok == false then return false end
  save()
  return true
end

function Keys:Clear(cmd)
  if InCombatLockdown() or not cmd then return end
  for _, k in ipairs({ GetBindingKey(cmd) }) do if safe(k) then SetBinding(k) end end
  save()
end

function Keys:OnKey(key)
  if MODS[key] then return end
  if key == "ESCAPE" then Keys:ToggleBindMode(false); return end
  local b = hovered()
  if not b then return end
  if key == "BACKSPACE" or key == "DELETE" then
    Keys:Clear(b.bindCmd)
    FTO:Print(("cleared the key for %s."):format(b.bindLabel or "that"))
  else
    local full = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
    if Keys:Bind(b.bindCmd, full) then
      FTO:Print(("%s is now on %s."):format(b.bindLabel or "That", full))
    end
  end
  if FTO.Layouts then FTO.Layouts:Hotkeys() end
end

function Keys:BuildCatcher()
  catcher = CreateFrame("Frame", "ForeverTotemsBindCatcher", UIParent)
  catcher:SetAllPoints(UIParent)
  catcher:SetFrameStrata("DIALOG")
  catcher:EnableMouse(false)
  catcher:SetScript("OnKeyDown", function(_, key) FTO:Try("bind key", Keys.OnKey, Keys, key) end)
  banner = catcher:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  banner:SetPoint("TOP", 0, -120)
  banner:SetText("Forever Totems: hover a totem and press a key.  Backspace clears it.  Esc when done.")
  catcher:Hide()
end

function Keys:BindMode() return catcher and catcher:IsShown() end

function Keys:ToggleBindMode(on)
  if not catcher then return end
  if on == nil then on = not catcher:IsShown() end
  if on and InCombatLockdown() then FTO:Print("set keys after the fight."); return end
  if on then
    catcher:Show()
    catcher:EnableKeyboard(true)
    if catcher.SetPropagateKeyboardInput then pcall(catcher.SetPropagateKeyboardInput, catcher, false) end
    if FTO.Layouts then FTO.Layouts:BindMode(true) end
  else
    catcher:EnableKeyboard(false)
    catcher:Hide()
    if FTO.Layouts then FTO.Layouts:BindMode(false) end
    FTO:Print("keys saved. They're also under Key Bindings > AddOns > Forever Totems.")
  end
end

FTO:OnSetting("layout", function() Keys:Update() end)
