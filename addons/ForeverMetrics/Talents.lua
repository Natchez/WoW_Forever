-- Forever Metrics: talent reader
-- Reads your class's talent trees with the game's talent functions, read-only.
-- Gear.lua uses it to save the talents you've spent (talentBuild), which the
-- stats page shows. The talent planner that used to live here (v0.17.5 to
-- v0.17.24) never worked on Forever and moved to the stats page's Talents tab
-- in v0.17.25. Old saved plans (ForeverMetricsDB.talentPlans) are left as they are.
--   /fm talents test   prints what this client's talent functions return

local ADDON, ns = ...
local FM = ns.FM


local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end
local function say(msg) print("|cffe8c27aForever Metrics talents|r " .. msg) end

---------------------------------------------------------------------------
-- Reading the trees
---------------------------------------------------------------------------

local function tabName(tab)
  if not GetTalentTabInfo then return "Tree " .. tab end
  local r = { GetTalentTabInfo(tab) }
  -- clients differ: (name, icon, spent, ...) or (id, name, description, icon, spent, ...)
  if type(r[1]) == "string" then return r[1] end
  if type(r[2]) == "string" then return r[2] end
  return "Tree " .. tab
end

-- GetTalentInfo's results: most clients start with the name; some start
-- with a talent ID. Returns name, icon, tier, column, rank, max.
local function talentInfo(tab, i)
  local r = { GetTalentInfo(tab, i) }
  if type(safe(r[1])) == "number" and type(safe(r[2])) == "string" then table.remove(r, 1) end
  return safe(r[1]), safe(r[2]), tonumber(safe(r[3])), tonumber(safe(r[4])), tonumber(safe(r[5])), tonumber(safe(r[6]))
end

local function numTabs()
  if not GetNumTalentTabs then return 0 end
  local n = tonumber(safe(GetNumTalentTabs())) or 0
  if n == 0 then n = tonumber(safe(GetNumTalentTabs(false, false))) or 0 end
  return n
end

-- Reads the trees into a new table; returns it and how many talents it found
local function readTreesFresh()
  local trees = {}
  if not (GetNumTalents and GetTalentInfo) then return trees, 0 end
  local found = 0
  for tab = 1, math.min(3, numTabs()) do
    local T = { name = tabName(tab), talents = {} }
    for i = 1, tonumber(safe(GetNumTalents(tab))) or 0 do
      local ok, name, icon, tier, column, rank, max = pcall(talentInfo, tab, i)
      if ok and name and tier and column and max then
        local t = { name = name, icon = icon, tier = tier, column = column, max = max, real = rank or 0 }
        if GetTalentPrereqs then
          local pt, pc = GetTalentPrereqs(tab, i)
          pt, pc = tonumber(safe(pt)), tonumber(safe(pc))
          if pt and pc then t.pre = { tier = pt, column = pc } end
        end
        T.talents[i] = t
        found = found + 1
      end
    end
    trees[tab] = T
  end
  return trees, found
end
-- Gear.lua saves a snapshot of the real talents with this (read-only)
FM.ReadTalentTrees = readTreesFresh


-- /fm talents test: what this client's talent functions give back
local function describe(...)
  local out = {}
  for i = 1, select("#", ...) do
    local v = select(i, ...)
    if issecretvalue and issecretvalue(v) then out[#out + 1] = "SECRET"
    elseif type(v) == "table" then
      local keys = {}
      for k, x in pairs(v) do if #keys < 8 then keys[#keys + 1] = tostring(k) .. "=" .. tostring(x) end end
      out[#out + 1] = "{" .. table.concat(keys, ", ") .. "}"
    else out[#out + 1] = tostring(v) end
  end
  return #out > 0 and table.concat(out, ", ") or "(nothing)"
end

local function probe()
  local function try(label, f, ...)
    if type(f) ~= "function" then say(label .. ": |cffff6b6bno such function|r"); return end
    local res = { pcall(f, ...) }
    if res[1] then say(label .. ": " .. describe(select(2, unpack(res))))
    else say(label .. ": |cffff6b6berror|r " .. tostring(res[2])) end
  end
  try("GetNumTalentTabs()", GetNumTalentTabs)
  try("GetNumTalentTabs(false, false)", GetNumTalentTabs, false, false)
  try("GetTalentTabInfo(1)", GetTalentTabInfo, 1)
  try("GetNumTalents(1)", GetNumTalents, 1)
  try("GetTalentInfo(1, 1)", GetTalentInfo, 1, 1)
  try("GetTalentPrereqs(1, 1)", GetTalentPrereqs, 1, 1)
  try("UnitCharacterPoints", UnitCharacterPoints, "player")
  say(("other talent systems: C_SpecializationInfo %s · C_ClassTalents %s · C_Traits %s · GetSpecialization %s"):format(
    type(C_SpecializationInfo), type(C_ClassTalents), type(C_Traits), type(GetSpecialization)))
  if C_SpecializationInfo and C_SpecializationInfo.GetTalentInfo then
    try("C_SpecializationInfo.GetTalentInfo({ tier = 1, column = 1 })", C_SpecializationInfo.GetTalentInfo, { tier = 1, column = 1 })
  end
  local isLoaded = (C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded
  local ui = {}
  for _, n in ipairs({ "Blizzard_TalentUI", "Blizzard_PlayerSpells", "Blizzard_ClassTalentUI" }) do
    ui[#ui + 1] = n .. " " .. (isLoaded and tostring(isLoaded(n)) or "?")
  end
  say("talent windows: " .. table.concat(ui, " · ") .. " · PlayerTalentFrame " .. type(_G.PlayerTalentFrame) ..
    " · TalentFrame " .. type(_G.TalentFrame) .. " · PlayerSpellsFrame " .. type(_G.PlayerSpellsFrame))
end

---------------------------------------------------------------------------
-- /fm talents
---------------------------------------------------------------------------

function FM:TalentsCommand(rest)
  rest = (rest or ""):lower()
  if rest == "test" or rest == "probe" then
    probe()
  else
    say("The talent planner moved to the stats page: open a character and pick the Talents tab.")
  end
end
