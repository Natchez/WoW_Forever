-- Forever Auctions: search the auction house by tooltip text
-- Core: saved data, errors, helpers and /fauc. Scan.lua pages through the
-- auction house and reads each result's tooltip; UI.lua is the drawer.
--
-- Forever notes (see ForeverMetrics for the history):
--   * Everything read from the game goes through safe() (secret values).
--   * Never register COMBAT_LOG_EVENT_UNFILTERED.
--   * Events are registered with pcall and handlers run inside pcall; errors
--     go to ForeverAuctionsDB.errors and print only with /fauc debug.
--   * Nothing here touches Blizzard's auction list or buy buttons: clicking
--     a match only fills in Blizzard's search box and runs its search.

local ADDON, ns = ...
local FA = {}
ns.FA = FA
_G.ForeverAuctions = FA

FA.PREFIX = "|cffe8c27aForever Auctions:|r"
FA.debug = false

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
FA.safe = safe

function FA:Print(...) print(FA.PREFIX, ...) end
function FA:Debug(...) if FA.debug then print("|cff8899aaFA|r", ...) end end

function FA:Err(where, err)
  pcall(function()
    local db = FA:DB()
    db.errors = db.errors or {}
    local list = db.errors
    err = tostring(err):sub(1, 400)
    for i = #list, math.max(1, #list - 20), -1 do
      local o = list[i]
      if o.where == where and o.err == err then o.n, o.last = (o.n or 1) + 1, time(); return end
    end
    local meta = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    list[#list + 1] = { t = time(), where = tostring(where), err = err, v = meta and meta(ADDON, "Version"), n = 1 }
    while #list > 40 do table.remove(list, 1) end
  end)
  if FA.debug then print("|cffff5555Forever Auctions error|r", where, err) end
end

function FA:Try(label, fn, ...)
  local ok, err = pcall(fn, ...)
  if not ok then FA:Err(label, err) end
  return ok, err
end

---------------------------------------------------------------------------
-- Saved data: ForeverAuctionsDB = { presets = { {label, text} }, last,
--   open (drawer open), errors }
---------------------------------------------------------------------------

FA.DEFAULT_PRESETS = {
  { "vs Elementals", "elemental" },
  { "vs Undead", "undead" },
  { "vs Demons", "demon" },
  { "vs Beasts", "beast" },
  { "Chance on hit", "chance on hit" },
  { "Resistance", "resistance" },
}

function FA:DB()
  ForeverAuctionsDB = ForeverAuctionsDB or {}
  local db = ForeverAuctionsDB
  db.presets = db.presets or {}
  if db.open == nil then db.open = true end
  return db
end

function FA:Presets()
  local out = {}
  for _, p in ipairs(FA.DEFAULT_PRESETS) do out[#out + 1] = { label = p[1], text = p[2] } end
  for _, p in ipairs(FA:DB().presets) do out[#out + 1] = { label = p.label, text = p.text, mine = true } end
  return out
end

function FA:SavePreset(text)
  text = FA.Clean(text)
  if text == "" then return end
  for _, p in ipairs(FA:Presets()) do if p.text == text then return end end
  table.insert(FA:DB().presets, { label = text, text = text })
  while #FA:DB().presets > 8 do table.remove(FA:DB().presets, 1) end
end

function FA:RemovePreset(text)
  local list = FA:DB().presets
  for i = #list, 1, -1 do if list[i].text == text then table.remove(list, i) end end
end

---------------------------------------------------------------------------
-- Matching: every word (or "quoted phrase") must appear in the tooltip
---------------------------------------------------------------------------

function FA.Clean(s) return (tostring(s or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")) end

function FA.Terms(text)
  local terms = {}
  text = FA.Clean(text)
  for phrase in text:gmatch('"([^"]+)"') do terms[#terms + 1] = phrase end
  text = text:gsub('"[^"]*"', " ")
  -- presets like "chance on hit" read as one phrase
  for _, p in ipairs(FA.DEFAULT_PRESETS) do
    if text == p[2] and text:find(" ") then return { text } end
  end
  for w in text:gmatch("%S+") do terms[#terms + 1] = w end
  return terms
end

-- lines: list of tooltip lines. Returns the first line holding a term (for
-- the drawer), or nil when a term is missing.
function FA.Match(lines, terms)
  if #terms == 0 then return nil end
  local all = table.concat(lines, "\n"):lower()
  for _, t in ipairs(terms) do
    if not all:find(t, 1, true) then return nil end
  end
  for i = 2, #lines do -- line 1 is the name
    local low = lines[i]:lower()
    for _, t in ipairs(terms) do
      if low:find(t, 1, true) then return lines[i] end
    end
  end
  return lines[1]
end

function FA.Money(copper)
  copper = tonumber(copper) or 0
  if copper <= 0 then return "|cff8b93a8no buyout|r" end
  local g, s, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
  local out = ""
  if g > 0 then out = g .. "|cffe8c27ag|r " end
  if g > 0 or s > 0 then out = out .. s .. "|cffc9ced8s|r " end
  return out .. c .. "|cffc7844ac|r"
end

---------------------------------------------------------------------------
-- Events and /fauc
---------------------------------------------------------------------------

local frame = CreateFrame("Frame")
local H = {}
FA.H = H

function FA:On(event, fn)
  if not H[event] then
    H[event] = {}
    pcall(frame.RegisterEvent, frame, event)
  end
  table.insert(H[event], fn)
end

frame:SetScript("OnEvent", function(_, event, ...)
  for _, fn in ipairs(H[event] or {}) do FA:Try(event, fn, ...) end
end)

SLASH_FOREVERAUCTIONS1 = "/fauc"
SLASH_FOREVERAUCTIONS2 = "/fah"
SlashCmdList.FOREVERAUCTIONS = function(arg)
  arg = arg or ""
  local cmd, rest = arg:match("^(%S*)%s*(.-)$")
  cmd = cmd:lower()
  if cmd == "debug" then
    FA.debug = not FA.debug
    FA:Print("debug:", FA.debug and "on" or "off", "· auction house:", FA.Scan:Kind() or "not open")
  elseif cmd == "stop" then
    FA.Scan:Stop()
  elseif cmd == "" then
    FA:Print("open the auction house, type in the Text box of the drawer on its right, press Enter.")
    print("  Words must all appear in the tooltip; \"quote a phrase\". Blizzard's Name, level and category narrow the search.")
    print("  /fauc <text>  search now (auction house open) · /fauc stop · /fauc debug")
  else
    if FA.UI then FA.UI:Search(arg) end
  end
end
