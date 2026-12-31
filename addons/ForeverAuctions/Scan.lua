-- Forever Auctions: paging through the auction house and reading tooltips
-- Two auction houses are handled, whichever Forever shows:
--   classic  AuctionFrame: QueryAuctionItems page by page (50 a page),
--            AUCTION_ITEM_LIST_UPDATE, GetAuctionItemInfo / Link
--   modern   AuctionHouseFrame: C_AuctionHouse.SendBrowseQuery, then
--            RequestMoreBrowseResults until the list is full
-- The search starts from what Blizzard's own search bar holds (name, level,
-- category), so the Text filter narrows Blizzard's search.

local ADDON, ns = ...
local FA = ns.FA
local safe = FA.safe

local Scan = {}
FA.Scan = Scan

local PER_PAGE = 50
local scan -- the running scan, or nil

---------------------------------------------------------------------------
-- Blizzard's last search: every filter you set (name, levels, usable,
-- rarity, category) exactly as Blizzard sent it. The text search pages
-- through that same search, so your filters always apply.
---------------------------------------------------------------------------

local blizz = {}  -- classic = { args, n }, modern = query table
local ours = false -- true while we send our own query

local function pack(...) return { n = select("#", ...), ... } end

if QueryAuctionItems then
  hooksecurefunc("QueryAuctionItems", function(...)
    if ours then return end
    blizz.classic = pack(...)
  end)
end
if C_AuctionHouse and C_AuctionHouse.SendBrowseQuery then
  hooksecurefunc(C_AuctionHouse, "SendBrowseQuery", function(q)
    if ours or type(q) ~= "table" then return end
    local copy = {}
    for k, v in pairs(q) do copy[k] = v end
    blizz.modern = copy
  end)
end

function Scan:BlizzardSearch(kind) return blizz[kind] end

---------------------------------------------------------------------------
-- Tooltip lines of an item (link or item id)
---------------------------------------------------------------------------

local tip
local function hiddenTip()
  if not tip then
    tip = CreateFrame("GameTooltip", "ForeverAuctionsScanTip", nil, "GameTooltipTemplate")
  end
  tip:SetOwner(WorldFrame, "ANCHOR_NONE")
  return tip
end

function FA.TooltipLines(link, id)
  local lines = {}
  local data
  if C_TooltipInfo then
    if link and C_TooltipInfo.GetHyperlink then
      local ok, d = pcall(C_TooltipInfo.GetHyperlink, link)
      if ok then data = d end
    elseif id and C_TooltipInfo.GetItemByID then
      local ok, d = pcall(C_TooltipInfo.GetItemByID, id)
      if ok then data = d end
    end
  end
  if type(data) == "table" and type(data.lines) == "table" then
    for _, l in ipairs(data.lines) do
      local left, right = safe(l.leftText), safe(l.rightText)
      local s = (type(left) == "string" and left or "") .. ((type(right) == "string" and right ~= "") and ("  " .. right) or "")
      if s ~= "" then lines[#lines + 1] = s end
    end
    if #lines > 0 then return lines end
  end
  -- fallback: a hidden tooltip
  local t = hiddenTip()
  t:ClearLines()
  local ok = pcall(function()
    if link then t:SetHyperlink(link) elseif id then t:SetItemByID(id) end
  end)
  if not ok then return lines end
  for i = 1, t:NumLines() do
    local l = _G["ForeverAuctionsScanTipTextLeft" .. i]
    local r = _G["ForeverAuctionsScanTipTextRight" .. i]
    local left = l and safe(l:GetText())
    local right = r and r:IsShown() and safe(r:GetText())
    local s = (type(left) == "string" and left or "") .. ((type(right) == "string" and right ~= "") and ("  " .. right) or "")
    if s ~= "" then lines[#lines + 1] = s end
  end
  return lines
end

---------------------------------------------------------------------------
-- Which auction house is open
---------------------------------------------------------------------------

function Scan:Kind()
  if _G.AuctionFrame and _G.AuctionFrame:IsShown() and QueryAuctionItems then return "classic" end
  if _G.AuctionHouseFrame and _G.AuctionHouseFrame:IsShown() and C_AuctionHouse then return "modern" end
end

function Scan:Frame()
  local k = Scan:Kind()
  if k == "classic" then return _G.AuctionFrame end
  if k == "modern" then return _G.AuctionHouseFrame end
  return _G.AuctionFrame or _G.AuctionHouseFrame
end

function Scan:Running() return scan ~= nil end
function Scan:State() return scan end

---------------------------------------------------------------------------
-- Results: one row per item, cheapest buyout per item and how many are up
---------------------------------------------------------------------------

local function addMatch(key, m)
  local old = scan.byKey[key]
  if old then
    old.count = old.count + (m.count or 1)
    old.auctions = old.auctions + 1
    if m.unit and m.unit > 0 and (not old.unit or old.unit == 0 or m.unit < old.unit) then old.unit = m.unit end
    return
  end
  m.auctions = 1
  scan.byKey[key] = m
  scan.matches[#scan.matches + 1] = m
end

local function finish(why)
  if not scan then return end
  local s = scan
  s.done, s.why = true, why
  scan = nil
  Scan.last = s
  table.sort(s.matches, function(a, b)
    if (a.unit or 0) == 0 then return false end
    if (b.unit or 0) == 0 then return true end
    return a.unit < b.unit
  end)
  FA:Debug("scan done:", why, s.read, "read,", #s.matches, "match")
  if FA.UI then FA.UI:Refresh() end
end

function Scan:Stop()
  if scan then finish("stopped") end
end

local function changed() if FA.UI then FA.UI:Refresh() end end

---------------------------------------------------------------------------
-- Classic auction house
---------------------------------------------------------------------------

local function classicFilter()
  local b = _G.AuctionFrameBrowse
  local cats = _G.AuctionCategories
  if not b or not cats then return nil end
  local ci, si, ssi = b.selectedCategoryIndex, b.selectedSubCategoryIndex, b.selectedSubSubCategoryIndex
  local ok, f = pcall(function()
    if ci and si and ssi then return cats[ci].subCategories[si].subCategories[ssi].filters end
    if ci and si then return cats[ci].subCategories[si].filters end
    if ci then return cats[ci].filters end
  end)
  return ok and f or nil
end

local function boxText(name)
  local b = _G[name]
  local t = b and b.GetText and safe(b:GetText())
  return (type(t) == "string" and t) or ""
end

local function classicBase()
  local b = blizz.classic
  if b then return { args = b } end
  local minL, maxL = tonumber(boxText("BrowseMinLevel")), tonumber(boxText("BrowseMaxLevel"))
  local usable = _G.IsUsableCheckButton and _G.IsUsableCheckButton:GetChecked() and true or false
  return { name = boxText("BrowseName"), minL = minL, maxL = maxL, usable = usable, filter = classicFilter() }
end

local function classicQuery()
  local b = scan.base
  scan.waiting = true
  scan.askedAt = GetTime()
  local ok, err
  ours = true
  if b.args then
    -- Blizzard's own arguments, our page (argument 4), never "get all"
    local a = {}
    for i = 1, math.max(b.args.n, 9) do a[i] = b.args[i] end
    a[4], a[7] = scan.page, false
    ok, err = pcall(QueryAuctionItems, unpack(a, 1, math.max(b.args.n, 9)))
  else
    ok, err = pcall(QueryAuctionItems, b.name, b.minL, b.maxL, scan.page, b.usable, nil, false, false, b.filter)
  end
  ours = false
  if not ok then FA:Err("query", err); finish("error") end
end

local function classicNext()
  if not scan then return end
  if CanSendAuctionQuery and not CanSendAuctionQuery() then
    C_Timer.After(0.3, classicNext)
    return
  end
  classicQuery()
end

-- read the page; waits (up to ~2 sec) for item data to arrive
local function classicRead(tries)
  if not scan then return end
  local n, total = GetNumAuctionItems("list")
  n, total = tonumber(safe(n)) or 0, tonumber(safe(total)) or 0
  scan.total = total
  scan.pages = math.max(1, math.ceil(total / PER_PAGE))
  if (tries or 0) < 8 then
    for i = 1, n do
      local hasAll = select(18, GetAuctionItemInfo("list", i))
      if hasAll == false then
        C_Timer.After(0.25, function() FA:Try("read", classicRead, (tries or 0) + 1) end)
        return
      end
    end
  end
  for i = 1, n do
    local name, texture, count, quality, _, level, _, _, _, buyout, _, _, _, _, _, _, itemId = GetAuctionItemInfo("list", i)
    local link = safe(GetAuctionItemLink("list", i))
    name, count, buyout, itemId = safe(name), tonumber(safe(count)) or 1, tonumber(safe(buyout)) or 0, safe(itemId)
    if link or itemId then
      scan.read = scan.read + 1
      local lines = FA.TooltipLines(link, itemId)
      local line = FA.Match(lines, scan.terms)
      if line then
        local key = (link and link:match("item:([%-%d:]+)")) or tostring(itemId)
        addMatch(key, { name = name or lines[1] or "?", link = link, id = itemId, icon = safe(texture),
          quality = tonumber(safe(quality)) or 1, level = tonumber(safe(level)), line = line,
          count = count, unit = (buyout > 0 and count > 0) and math.floor(buyout / count) or 0 })
      end
    end
  end
  scan.page = scan.page + 1
  changed()
  if scan.page >= scan.pages or n == 0 then finish("done") return end
  classicNext()
end

FA:On("AUCTION_ITEM_LIST_UPDATE", function()
  if not scan or scan.kind ~= "classic" or not scan.waiting then return end
  scan.waiting = false
  C_Timer.After(0.1, function() FA:Try("read", classicRead, 0) end)
end)

---------------------------------------------------------------------------
-- Modern auction house
---------------------------------------------------------------------------

local function modernBase()
  if blizz.modern then return { query = blizz.modern } end
  local f = _G.AuctionHouseFrame
  local text = ""
  local sb = f and f.SearchBar and f.SearchBar.SearchBox
  if sb and sb.GetText then text = safe(sb:GetText()) or "" end
  local classFilters
  if f and f.CategoriesList and f.CategoriesList.GetCategoryFilterData then
    local ok, a = pcall(f.CategoriesList.GetCategoryFilterData, f.CategoriesList)
    if ok then classFilters = a end
  end
  local base = { name = text, classFilters = classFilters or {}, filters = {} }
  local fb = f and f.SearchBar and f.SearchBar.FilterButton
  if fb then
    if fb.GetLevelFilter then
      local ok, lo, hi = pcall(fb.GetLevelFilter, fb)
      if ok then base.minLevel, base.maxLevel = lo, hi end
    end
    if fb.CalculateFiltersArray then
      local ok, arr = pcall(fb.CalculateFiltersArray, fb)
      if ok and type(arr) == "table" then base.filters = arr end
    end
  end
  return base
end

local function modernReady()
  return not C_AuctionHouse.IsThrottledMessageSystemReady or C_AuctionHouse.IsThrottledMessageSystemReady()
end

local function modernQuery()
  local b = scan.base
  local q
  if b.query then
    q = {}
    for k, v in pairs(b.query) do q[k] = v end
  else
    q = { searchString = b.name, sorts = {}, filters = b.filters, itemClassFilters = b.classFilters,
          minLevel = b.minLevel, maxLevel = b.maxLevel }
    if Enum and Enum.AuctionHouseSortOrder then
      q.sorts = { { sortOrder = Enum.AuctionHouseSortOrder.Price, reverseSort = false } }
    end
  end
  scan.waiting = true
  ours = true
  local ok, err = pcall(C_AuctionHouse.SendBrowseQuery, q)
  ours = false
  if not ok then FA:Err("browse query", err); finish("error") end
end

local function modernRead(tries)
  if not scan then return end
  local ok, results = pcall(C_AuctionHouse.GetBrowseResults)
  if not ok or type(results) ~= "table" then finish("error") return end
  local waitMore = false
  for i = scan.read + 1, #results do
    local r = results[i]
    local key = r and r.itemKey
    local info = key and C_AuctionHouse.GetItemKeyInfo and C_AuctionHouse.GetItemKeyInfo(key)
    if not info and (tries or 0) < 6 then waitMore = true; break end
    scan.read = i
    if key then
      local lines = FA.TooltipLines(nil, key.itemID)
      local line = FA.Match(lines, scan.terms)
      if line then
        addMatch(tostring(key.itemID) .. ":" .. tostring(key.itemLevel or 0) .. ":" .. tostring(key.itemSuffix or 0), {
          name = (info and safe(info.itemName)) or lines[1] or "?", id = key.itemID, itemKey = key,
          icon = info and safe(info.iconFileID), quality = (info and tonumber(safe(info.quality))) or 1,
          line = line, count = tonumber(safe(r.totalQuantity)) or 1, unit = tonumber(safe(r.minPrice)) or 0 })
      end
    end
  end
  scan.total = #results
  changed()
  if waitMore then
    C_Timer.After(0.4, function() FA:Try("read", modernRead, (tries or 0) + 1) end)
    return
  end
  if C_AuctionHouse.HasFullBrowseResults and C_AuctionHouse.HasFullBrowseResults() then finish("done") return end
  local function more()
    if not scan then return end
    if not modernReady() then C_Timer.After(0.3, more) return end
    scan.waiting = true
    if not pcall(C_AuctionHouse.RequestMoreBrowseResults) then finish("error") end
  end
  more()
end

local function onModern()
  if not scan or scan.kind ~= "modern" or not scan.waiting then return end
  scan.waiting = false
  C_Timer.After(0.1, function() FA:Try("read", modernRead, 0) end)
end
FA:On("AUCTION_HOUSE_BROWSE_RESULTS_UPDATED", onModern)
FA:On("AUCTION_HOUSE_BROWSE_RESULTS_ADDED", onModern)

---------------------------------------------------------------------------
-- Start / stop
---------------------------------------------------------------------------

function Scan:Start(text)
  local kind = Scan:Kind()
  if not kind then FA:Print("open the auction house first."); return false end
  local terms = FA.Terms(text)
  if #terms == 0 then FA:Print("type what the tooltip should say, like elemental."); return false end
  if scan then finish("stopped") end
  scan = { kind = kind, text = FA.Clean(text), terms = terms, page = 0, pages = 1, read = 0, total = 0,
           matches = {}, byKey = {}, started = GetTime() }
  FA:DB().last = scan.text
  -- Press Blizzard's own Search first: it sends your current filters (and
  -- we remember them); its first page is our first page.
  local mine = scan
  if kind == "classic" then
    local function go()
      if scan ~= mine then return end
      if CanSendAuctionQuery and not CanSendAuctionQuery() then C_Timer.After(0.3, go) return end
      blizz.classic = nil
      scan.waiting = true
      local btn = _G.BrowseSearchButton
      if btn and btn.Click then pcall(btn.Click, btn) end
      local b = blizz.classic
      if b and (b[4] or 0) == 0 then
        scan.base = { args = b, fromBlizzard = true }
      else
        scan.waiting = false
        scan.base = classicBase()
        classicNext()
      end
      changed()
    end
    go()
  else
    local function go()
      if scan ~= mine then return end
      if not modernReady() then C_Timer.After(0.3, go) return end
      blizz.modern = nil
      scan.waiting = true
      local sb = _G.AuctionHouseFrame and _G.AuctionHouseFrame.SearchBar
      if sb and sb.StartSearch then pcall(sb.StartSearch, sb) end
      if blizz.modern then
        scan.base = { query = blizz.modern, fromBlizzard = true }
      else
        scan.base = modernBase()
        modernQuery()
      end
      changed()
    end
    go()
  end
  -- give up if the auction house never answers
  C_Timer.After(20, function()
    if scan == mine and scan.read == 0 and scan.waiting then finish("no answer") end
  end)
  changed()
  return true
end

-- Click a match: Blizzard's own search looks that item up, so you buy it in
-- Blizzard's list as usual
function Scan:ShowInBlizzard(m)
  if not m or not m.name then return end
  local kind = Scan:Kind()
  if kind == "classic" then
    if _G.BrowseName then _G.BrowseName:SetText(m.name) end
    if _G.AuctionFrameBrowse_Search then pcall(_G.AuctionFrameBrowse_Search)
    elseif _G.BrowseSearchButton then _G.BrowseSearchButton:Click() end
  elseif kind == "modern" then
    local f = _G.AuctionHouseFrame
    local sb = f and f.SearchBar
    if sb and sb.SearchBox then sb.SearchBox:SetText(m.name) end
    if sb and sb.StartSearch then pcall(sb.StartSearch, sb) end
  end
end

FA:On("AUCTION_HOUSE_CLOSED", function()
  if scan then finish("closed") end
  blizz = {} -- start fresh next visit
end)
