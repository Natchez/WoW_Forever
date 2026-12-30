-- Forever Totems: hiding Blizzard's own totem frames (Options)
-- The totem bar (MultiCastActionBarFrame) and the totem timers by your
-- portrait (TotemFrame). They're moved into a hidden frame out of combat
-- and put back where they were when the setting is turned off.

local ADDON, ns = ...
local FTO = ns.FTO

local Blizz = {}
FTO.Blizz = Blizz

local FRAMES = {
  hideBlizzBar = { "MultiCastActionBarFrame" },
  hideBlizzTimers = { "TotemFrame" },
}
local hidden, saved = nil, {}
local pending = false

local function apply()
  if InCombatLockdown() then pending = true; return end
  pending = false
  for key, names in pairs(FRAMES) do
    local hide = FTO:GetSetting(key)
    for _, name in ipairs(names) do
      local f = _G[name]
      if f and f.SetParent then
        if hide and f:GetParent() ~= hidden then
          saved[name] = saved[name] or f:GetParent() or UIParent
          f:SetParent(hidden)
        elseif not hide and saved[name] and f:GetParent() == hidden then
          f:SetParent(saved[name])
        end
      elseif hide and FTO.debug then
        FTO:Print("no frame called " .. name .. " on this client")
      end
    end
  end
end
Blizz.Apply = apply

function Blizz:Build()
  hidden = CreateFrame("Frame", nil, UIParent)
  hidden:Hide()
  for key in pairs(FRAMES) do FTO:OnSetting(key, apply) end
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "PLAYER_REGEN_ENABLED")
  pcall(ev.RegisterEvent, ev, "PLAYER_ENTERING_WORLD")
  ev:SetScript("OnEvent", function(_, e)
    if e == "PLAYER_REGEN_ENABLED" and not pending then return end
    FTO:Try("blizzard frames", apply)
  end)
  apply()
end
