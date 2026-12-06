-- Forever Metrics: Quality of Life toggles (Leatrix-style)
-- Every feature here is off by default and toggled from the Settings tab
-- under "Quality of Life". To add one: add a setting in Core.lua's
-- FM.SETTINGS with group = "qol", then check FM:GetSetting(key) here.

local ADDON, ns = ...
local FM = ns.FM

local function say(msg) print("|cffe8c27aForever Metrics|r " .. msg) end

local function money(c)
  if GetCoinTextureString then return GetCoinTextureString(c) end
  return ("%dg %ds %dc"):format(math.floor(c / 10000), math.floor(c / 100) % 100, c % 100)
end

---------------------------------------------------------------------------
-- Container API (modern C_Container, with fallback for older clients)
---------------------------------------------------------------------------

local NUM_BAGS = NUM_BAG_SLOTS or 4

local function numSlots(bag)
  if C_Container and C_Container.GetContainerNumSlots then return C_Container.GetContainerNumSlots(bag) end
  return GetContainerNumSlots and GetContainerNumSlots(bag) or 0
end

-- Returns quality, stack count, locked, hasNoValue, itemLink
local function slotInfo(bag, slot)
  if C_Container and C_Container.GetContainerItemInfo then
    local i = C_Container.GetContainerItemInfo(bag, slot)
    if not i then return end
    return i.quality, i.stackCount, i.isLocked, i.hasNoValue, i.hyperlink
  end
  if GetContainerItemInfo then
    local _, count, locked, quality, _, _, link, _, noValue = GetContainerItemInfo(bag, slot)
    return quality, count, locked, noValue, link
  end
end

local function useItem(bag, slot)
  if C_Container and C_Container.UseContainerItem then return C_Container.UseContainerItem(bag, slot) end
  if UseContainerItem then return UseContainerItem(bag, slot) end
end

local function sellPrice(link)
  local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
  if not f or not link then return 0 end
  local ok, _, _, _, _, _, _, _, _, _, _, price = pcall(f, link)
  return ok and price or 0
end

---------------------------------------------------------------------------
-- Sell junk + auto repair (at merchants)
---------------------------------------------------------------------------

local selling

local function stopSelling()
  if selling then selling:Cancel(); selling = nil end
end

local function merchantOpen() return MerchantFrame and MerchantFrame:IsShown() end

-- Started only from MERCHANT_SHOW. Greys are collected first, then sold a
-- few per tick so the server keeps up. It stops at once if the merchant
-- closes, a sale errors, or a slot no longer holds the grey item it had
-- (bags moved), so it can never use or equip anything else.
local function sellJunk()
  if selling then return end
  local queue, total = {}, 0
  for bag = 0, NUM_BAGS do
    for slot = 1, numSlots(bag) do
      local quality, count, locked, noValue, link = slotInfo(bag, slot)
      if quality == 0 and not locked and not noValue and link then
        queue[#queue + 1] = { bag, slot, link }
        total = total + (tonumber(sellPrice(link)) or 0) * (count or 1)
      end
    end
  end
  if #queue == 0 then return end
  local i, n = 0, #queue
  selling = C_Timer.NewTicker(0.15, function()
    local ok, err = pcall(function()
      if not merchantOpen() then stopSelling(); return end
      for _ = 1, 4 do
        i = i + 1
        local q = queue[i]
        if not q then
          stopSelling()
          say(("sold %d grey %s for %s."):format(n, n == 1 and "item" or "items", money(total)))
          return
        end
        local quality, _, locked, _, link = slotInfo(q[1], q[2])
        if quality ~= 0 or link ~= q[3] then stopSelling(); return end -- bags changed
        if not locked then
          local used, uerr = pcall(useItem, q[1], q[2])
          if not used then stopSelling(); FM:Err("sell junk", uerr); return end
        end
      end
    end)
    if not ok then stopSelling(); FM:Err("sell junk", err) end
  end)
end

local function autoRepair()
  if not (CanMerchantRepair and CanMerchantRepair()) then return end
  local cost, can = GetRepairAllCost()
  if not can or not cost or cost <= 0 then return end
  if GetMoney() < cost then
    say(("can't afford repairs (%s)."):format(money(cost)))
    return
  end
  RepairAllItems()
  say(("repaired your gear for %s."):format(money(cost)))
end

---------------------------------------------------------------------------
-- Faster auto loot: takes everything at once instead of slot by slot.
-- Follows your Auto Loot game setting (and the modifier key that flips it).
---------------------------------------------------------------------------

local lastLoot = 0
local function fastLoot()
  if GetTime() - lastLoot < 0.3 then return end
  lastLoot = GetTime()
  local auto = GetCVarBool and GetCVarBool("autoLootDefault")
  if IsModifiedClick and IsModifiedClick("AUTOLOOTTOGGLE") then auto = not auto end
  if not auto then return end
  for slot = GetNumLootItems(), 1, -1 do LootSlot(slot) end
end

---------------------------------------------------------------------------
-- Hide chat background: sets each chat window's background opacity to 0
-- using Blizzard's own chat-window setting, and remembers what it was so
-- turning the toggle off puts it back.
---------------------------------------------------------------------------

local function applyChatBg()
  if not FCF_SetWindowAlpha then return end
  local hide = FM:GetSetting("hideChatBg")
  local db = FM:DB()
  if not hide and not (db.chatAlpha and next(db.chatAlpha)) then return end -- nothing to restore
  db.chatAlpha = db.chatAlpha or {}
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf then
      if hide then
        if db.chatAlpha[i] == nil and FCF_GetChatWindowInfo then
          local _, _, _, _, _, alpha = FCF_GetChatWindowInfo(i)
          db.chatAlpha[i] = alpha or DEFAULT_CHATFRAME_ALPHA or 0.25
        end
        FCF_SetWindowAlpha(cf, 0)
      elseif db.chatAlpha[i] ~= nil then
        FCF_SetWindowAlpha(cf, db.chatAlpha[i])
        db.chatAlpha[i] = nil
      end
    end
  end
end

---------------------------------------------------------------------------
-- Hide chat buttons: the menu, channel, voice and social buttons, each chat
-- window's scroll buttons/bar, and the combat log filter bar. The tabs stay.
-- Done with alpha + mouse (never Hide) so Blizzard's own show/hide logic and
-- protected UI are untouched; a SetAlpha hook stops chat fading bringing
-- them back.
---------------------------------------------------------------------------

local CHAT_GLOBAL_BUTTONS = {
  "ChatFrameMenuButton", "ChatFrameChannelButton", "ChatFrameToggleVoiceDeafenButton",
  "ChatFrameToggleVoiceMuteButton", "QuickJoinToastButton", "FriendsMicroButton",
  "TextToSpeechButtonFrame", "CombatLogQuickButtonFrame_Custom",
}

local hookedChat = {}
local chatButtonsHidden = false -- we've hidden them this session
local chatButtonsPending = false -- a change waits for the end of combat

local function setMouse(f, on)
  if InCombatLockdown() then return end
  pcall(f.EnableMouse, f, on)
  for _, child in ipairs({ f:GetChildren() }) do
    pcall(child.EnableMouse, child, on)
    for _, gc in ipairs({ child:GetChildren() }) do pcall(gc.EnableMouse, gc, on) end
  end
end

local function chatButtonFrames()
  local list = {}
  for _, name in ipairs(CHAT_GLOBAL_BUTTONS) do
    if _G[name] then list[#list + 1] = _G[name] end
  end
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf then
      for _, f in ipairs({ _G["ChatFrame" .. i .. "ButtonFrame"], cf.buttonFrame, cf.ScrollToBottomButton, cf.ScrollBar }) do
        if f and f.SetAlpha then list[#list + 1] = f end
      end
    end
  end
  return list
end

local function applyChatButtons()
  local hide = FM:GetSetting("hideChatButtons") and true or false
  if not hide and not chatButtonsHidden then return end -- never touched: leave them alone
  if InCombatLockdown() then chatButtonsPending = true; return end -- after the fight
  chatButtonsPending = false
  chatButtonsHidden = hide
  for _, f in ipairs(chatButtonFrames()) do
    if hide and not hookedChat[f] then
      hookedChat[f] = true
      -- chat fades its buttons back in on hover; keep them invisible
      hooksecurefunc(f, "SetAlpha", function(self, a)
        if FM:GetSetting("hideChatButtons") and a and a > 0 then self:SetAlpha(0) end
      end)
    end
    if hide then
      f:SetAlpha(0)
      setMouse(f, false)
    elseif f:GetAlpha() == 0 then
      f:SetAlpha(1)
      setMouse(f, true)
    end
  end
end

---------------------------------------------------------------------------
-- Hide chat until used: fades every chat window, the tab dock and the chat
-- buttons to fully transparent, and back in while the mouse is over a chat
-- window (or its tabs) or you're typing. Only alpha changes, so links stay
-- clickable and nothing protected is touched. Blizzard's own hover fade sets
-- alpha on some of these too; a SetAlpha hook caps them at ours.
---------------------------------------------------------------------------

local idle = { alpha = 1, frames = {}, hooked = {}, lastUsed = 0, ticker = nil, setting = false }
local IDLE_HOLD, IDLE_STEP = 1.5, 0.12  -- seconds shown after you stop; alpha change per tick

local function insideDock(f)
  local p = f:GetParent()
  for _ = 1, 6 do
    if not p then return false end
    if p == GeneralDockManager then return true end
    p = p:GetParent()
  end
  return false
end

local function idleFrames()
  local list, seen = {}, {}
  local function add(f)
    if f and f.SetAlpha and not seen[f] then seen[f] = true; list[#list + 1] = f end
  end
  add(GeneralDockManager)
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf then
      add(cf)
      local tab = _G["ChatFrame" .. i .. "Tab"]
      -- docked tabs fade with the dock; undocked windows' tabs need their own
      if tab and not insideDock(tab) then add(tab) end
      add(_G["ChatFrame" .. i .. "ButtonFrame"] or cf.buttonFrame)
    end
  end
  for _, name in ipairs(CHAT_GLOBAL_BUTTONS) do add(_G[name]) end
  return list
end

local function setIdleAlpha(f, a)
  idle.setting = true
  pcall(f.SetAlpha, f, a)
  idle.setting = false
end

-- Forever has no global MouseIsOver; frames have IsMouseOver(top, bottom, left, right)
local function over(f, top, bottom, left, right)
  if f.IsMouseOver then return f:IsMouseOver(top, bottom, left, right) end
  if MouseIsOver then return MouseIsOver(f, top, bottom, left, right) end
  return false
end

local function chatInUse()
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local eb = _G["ChatFrame" .. i .. "EditBox"]
    if eb and eb.HasFocus and eb:HasFocus() then return true end
    local cf = _G["ChatFrame" .. i]
    -- the tab row sits just above the window, the edit box just below it
    if cf and cf:IsShown() and over(cf, 32, -32, -4, 4) then return true end
  end
  if GeneralDockManager and GeneralDockManager:IsShown() and over(GeneralDockManager) then return true end
  return false
end

local function idleTick()
  local now = GetTime()
  if chatInUse() then idle.lastUsed = now end
  local target = (now - idle.lastUsed < IDLE_HOLD) and 1 or 0
  if idle.alpha == target then return end
  if target > idle.alpha then idle.alpha = math.min(1, idle.alpha + IDLE_STEP * 2)
  else idle.alpha = math.max(0, idle.alpha - IDLE_STEP) end
  for _, f in ipairs(idle.frames) do setIdleAlpha(f, idle.alpha) end
end

local function applyChatIdle()
  local on = FM:GetSetting("hideChatIdle")
  if on then
    idle.frames = idleFrames()
    for _, f in ipairs(idle.frames) do
      if not idle.hooked[f] then
        idle.hooked[f] = true
        hooksecurefunc(f, "SetAlpha", function(self, a)
          if idle.setting or not FM:GetSetting("hideChatIdle") then return end
          if a and a > idle.alpha then setIdleAlpha(self, idle.alpha) end
        end)
      end
    end
    if not idle.ticker then
      idle.lastUsed = GetTime()
      local fails = 0
      idle.ticker = C_Timer.NewTicker(0.05, function()
        local ok, err = pcall(idleTick)
        if ok then fails = 0; return end
        FM:Err("chat", err)
        fails = fails + 1
        -- something is broken for good: stop the 20-a-second timer and show chat again
        if fails >= 20 and idle.ticker then
          idle.ticker:Cancel(); idle.ticker = nil
          idle.alpha = 1
          for _, f in ipairs(idle.frames) do setIdleAlpha(f, 1) end
          FM:Err("chat", "hide chat until used stopped after repeated errors; /reload to retry")
        end
      end)
    end
  elseif idle.ticker then
    idle.ticker:Cancel(); idle.ticker = nil
    idle.alpha = 1
    for _, f in ipairs(idle.frames) do setIdleAlpha(f, 1) end
    -- buttons the other toggle hides go back to hidden
    pcall(applyChatButtons)
  end
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------

local ev = CreateFrame("Frame")
local H = {}

function H.PLAYER_LOGIN()
  -- chat windows finish setting themselves up just after login
  C_Timer.After(2, function() pcall(applyChatBg); pcall(applyChatButtons); pcall(applyChatIdle) end)
  FM:OnSetting("hideChatBg", function() pcall(applyChatBg) end)
  FM:OnSetting("hideChatIdle", function() pcall(applyChatIdle) end)
  FM:OnSetting("hideChatButtons", function() pcall(applyChatButtons) end)
  -- new chat windows (and ones that were closed) get the same treatment
  if FCF_OpenNewWindow then
    hooksecurefunc("FCF_OpenNewWindow", function()
      if not (FM:GetSetting("hideChatBg") or FM:GetSetting("hideChatButtons") or FM:GetSetting("hideChatIdle")) then return end
      C_Timer.After(0.2, function() pcall(applyChatBg); pcall(applyChatButtons); pcall(applyChatIdle) end)
    end)
  end
end

function H.PLAYER_REGEN_ENABLED()
  -- mouse changes skipped during combat get finished afterwards
  if chatButtonsPending then pcall(applyChatButtons) end
end

function H.MERCHANT_SHOW()
  if FM:GetSetting("autoRepair") then autoRepair() end
  if FM:GetSetting("sellJunk") then sellJunk() end
end

function H.MERCHANT_CLOSED() stopSelling() end

function H.LOOT_READY()
  if FM:GetSetting("fastLoot") then fastLoot() end
end
H.LOOT_OPENED = H.LOOT_READY -- older clients without LOOT_READY

-- CancelDuel() alone: the game then sends DUEL_FINISHED, and Blizzard's own
-- UI closes its duel popup. We never touch the popup (that taints it).
function H.DUEL_REQUESTED(who)
  if not FM:GetSetting("declineDuels") or not CancelDuel then return end
  CancelDuel()
  if issecretvalue and issecretvalue(who) then who = nil end
  say(("declined a duel from %s."):format(type(who) == "string" and who or "someone"))
end

ev:SetScript("OnEvent", function(_, event, ...)
  local ok, err = pcall(H[event], ...)
  if not ok then FM:Err("QoL", event, err) end
end)
for event in pairs(H) do pcall(ev.RegisterEvent, ev, event) end
