-- Forever Metrics: gold on all characters
-- Each character's gold is saved when you log in and whenever it changes.
-- Hover your backpack (or the gold in your bags) to see every character's
-- gold and the total; /fm gold prints the same list. The Home > Details
-- page lists it too.

local ADDON, ns = ...
local FM = ns.FM

local function money(c)
  if GetCoinTextureString then return GetCoinTextureString(c) end
  return ("%dg %ds %dc"):format(c / 10000, (c / 100) % 100, c % 100)
end

-- { {name, money, class, current}, ... } richest first, and the total
local function goldList()
  local out, total = {}, 0
  for key, c in pairs(FM:DB().chars or {}) do
    if type(c) == "table" and c.money then
      out[#out + 1] = { name = c.name or key, money = c.money, class = c.class, me = key == FM:CharKey() }
      total = total + c.money
    end
  end
  table.sort(out, function(a, b) return a.money > b.money end)
  return out, total
end
FM.GoldList = goldList -- for the stand-in test

local function nameColor(e)
  local col = e.class and RAID_CLASS_COLORS and RAID_CLASS_COLORS[e.class]
  return col and ("|c%s%s|r"):format(col.colorStr or "ffffffff", e.name) or e.name
end

local function addLines(tip)
  if not FM:GetSetting("goldTip") then return end
  local list, total = goldList()
  if #list < 2 then return end
  tip:AddLine(" ")
  tip:AddDoubleLine("|cffe8c27aGold on all characters|r", money(total), 1, 1, 1, 1, 1, 1)
  for _, e in ipairs(list) do
    tip:AddDoubleLine("  " .. nameColor(e) .. (e.me and " |cffa8977a(you)|r" or ""), money(e.money), 1, 1, 1, 1, 1, 1)
  end
  tip:Show()
end

local function hook(frame)
  if frame and frame.HookScript and not frame.__fmGold then
    frame.__fmGold = true
    frame:HookScript("OnEnter", function(self)
      -- some of these frames don't open a tooltip themselves
      if not GameTooltip:IsOwned(self) then
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText(MONEY or "Gold")
      end
      local ok, err = pcall(addLines, GameTooltip)
      if not ok then FM:Err("gold tooltip", err) end
    end)
    frame:HookScript("OnLeave", function(self) if GameTooltip:IsOwned(self) then GameTooltip:Hide() end end)
  end
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", FM:Wrap("gold", function()
  hook(MainMenuBarBackpackButton)
  hook(ContainerFrame1MoneyFrame)
  hook(ContainerFrameCombinedBags and ContainerFrameCombinedBags.MoneyFrame)
end))
pcall(ev.RegisterEvent, ev, "PLAYER_LOGIN")

function FM:GoldCommand()
  local list, total = goldList()
  print("|cffe8c27aForever Metrics|r gold on all characters: " .. money(total))
  for _, e in ipairs(list) do print("  " .. nameColor(e) .. "  " .. money(e.money)) end
  if #list == 0 then print("  Nothing saved yet: log in on each character once.") end
end
