-- Forever Totems: minimap button (Options > "Show the minimap button")
-- Left-click: options. Right-click: open or close every totem list (out
-- of combat). Drag it around the minimap's edge.

local ADDON, ns = ...
local FTO = ns.FTO

local Mini = {}
FTO.Minimap = Mini
local mini

function Mini:Place()
  if not mini then return end
  local a = math.rad(FTO:DB().minimapAngle or 220)
  local r = ((Minimap and Minimap:GetWidth()) or 140) / 2 + 10
  mini:ClearAllPoints()
  mini:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * r, math.sin(a) * r)
end

function Mini:Build()
  if not Minimap then return end
  mini = CreateFrame("Button", "ForeverTotemsMinimapButton", Minimap)
  mini:SetSize(31, 31)
  mini:SetFrameStrata("MEDIUM")
  mini:SetFrameLevel((Minimap:GetFrameLevel() or 1) + 8)
  mini:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  mini:RegisterForDrag("LeftButton")
  mini:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
  local icon = mini:CreateTexture(nil, "BACKGROUND")
  icon:SetSize(20, 20)
  icon:SetPoint("TOPLEFT", 7, -5)
  icon:SetTexture(FTO:SpellIcon(FTO.RECALL))
  icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  local border = mini:CreateTexture(nil, "OVERLAY")
  border:SetSize(53, 53)
  border:SetPoint("TOPLEFT")
  border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
  mini:SetScript("OnClick", function(_, button)
    if button == "RightButton" then
      if InCombatLockdown() then FTO:Print("use your totems' own buttons in combat."); return end
      local t = FTO.Layouts:Toggler()
      if t then t:Click() end
    else
      FTO.Options:Toggle()
    end
  end)
  mini:SetScript("OnDragStart", function(self)
    self:SetScript("OnUpdate", function()
      local mx, my = Minimap:GetCenter()
      local cx, cy = GetCursorPosition()
      local s = Minimap:GetEffectiveScale() or 1
      if not mx or not cx then return end
      FTO:DB().minimapAngle = math.deg(math.atan2(cy / s - my, cx / s - mx))
      Mini:Place()
    end)
  end)
  mini:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
  mini:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_LEFT")
    GameTooltip:SetText("Forever Totems", 1, 1, 1)
    GameTooltip:AddLine("Left-click: options", 0.5, 0.83, 0.42)
    GameTooltip:AddLine("Right-click: open or close every totem", 0.5, 0.83, 0.42)
    GameTooltip:AddLine("Drag to move around the minimap", 0.66, 0.6, 0.48)
    GameTooltip:Show()
  end)
  mini:SetScript("OnLeave", function() GameTooltip:Hide() end)
  Mini:Place()
  mini:SetShown(FTO:GetSetting("minimap") and true or false)
  FTO:OnSetting("minimap", function(v) mini:SetShown(v and true or false) end)
end
