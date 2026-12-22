-- Forever Metrics: how much spell power adds to each of your damage spells,
-- on the spell's tooltip.
--
-- Forever hides hit numbers from addons (UNIT_COMBAT amounts are secret
-- values), so this can't measure your hits. It uses Classic's rule instead:
-- a direct damage spell gets cast time / 3.5 of your spell power for its
-- school (at least 1.5 sec, at most 100%).
--
-- 0.17.26 tried to learn the share from your hits and saved them in
-- c.spellHits and ForeverMetricsDB.spellProbe. Those keys are left as they
-- are (they never filled in) and nothing writes to them any more.

local ADDON, ns = ...
local FM = ns.FM

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

-- school name in a spell's text -> GetSpellBonusDamage index
local SCHOOL_INDEX = { Holy = 2, Fire = 3, Nature = 4, Frost = 5, Shadow = 6, Arcane = 7 }

local function spellPower(i)
  if not i or not GetSpellBonusDamage then return 0 end
  local ok, v = pcall(GetSpellBonusDamage, i)
  v = ok and safe(v)
  return type(v) == "number" and math.floor(v + 0.5) or 0
end

local function castTime(id)
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, id)
    if ok and type(info) == "table" then return safe(info.castTime) end
  end
  if GetSpellInfo then
    local ok, _, _, _, ct = pcall(GetSpellInfo, id)
    if ok then return safe(ct) end
  end
end

local function description(id)
  local f = (C_Spell and C_Spell.GetSpellDescription) or GetSpellDescription
  if not f then return nil end
  local ok, d = pcall(f, id)
  d = ok and safe(d)
  return type(d) == "string" and d or nil
end

-- Only spells whose text says they deal damage up front count; damage over
-- time alone ("40 Shadow damage over 12 sec") follows a different rule.
-- Returns the school's spell power index, or nil.
local direct = {}
local function directSchool(id)
  if direct[id] ~= nil then return direct[id] or nil end
  local d = description(id)
  if not d then return nil end -- text not loaded yet: try again next time
  d = d:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local school = false
  -- "18 to 20 Frost damage", or "25 Fire damage" not followed by "over"
  for name, rest in d:gmatch("%d+ (%a+) damage([^%.,]*)") do
    if SCHOOL_INDEX[name] and not rest:find("^%s*over") then school = SCHOOL_INDEX[name]; break end
  end
  if not school then
    local name = d:match("%d+ to %d+ (%a+) damage")
    school = SCHOOL_INDEX[name] or false
  end
  direct[id] = school
  return school or nil
end

-- Classic's rule of thumb for a direct spell: cast time / 3.5 sec,
-- at least 1.5 sec, at most 100%; spells learned before level 20 get less.
local function ruleShare(id)
  local ct = castTime(id)
  if type(ct) ~= "number" then return nil end
  local secs = math.min(math.max(ct / 1000, 1.5), 3.5)
  return secs / 3.5
end

---------------------------------------------------------------------------
-- Spell tooltips
---------------------------------------------------------------------------

local GOLD, MUTED = "|cffe8c27a", "|cffa8977a"

local function onSpell(tip, data)
  if tip.__fmSpell or not FM:GetSetting("spellTip") or not FM.char then return end
  local id = type(data) == "table" and safe(data.id)
  if type(id) ~= "number" and tip.GetSpell then
    local ok, _, sid = pcall(tip.GetSpell, tip)
    id = ok and safe(sid)
  end
  if type(id) ~= "number" then return end
  local school = directSchool(id)
  local share = school and ruleShare(id)
  if not share then return end
  local sp = spellPower(school)
  tip.__fmSpell = true
  if sp > 0 then
    tip:AddLine(("%sSpell power %d:|r about +%d per hit  %s(%d%% of it, cast time / 3.5)|r"):format(GOLD, sp, math.floor(share * sp + 0.5), MUTED, math.floor(share * 100 + 0.5)), 1, 1, 1)
  else
    tip:AddLine(("%sSpell power:|r adds %d%% of it per hit  %s(cast time / 3.5)|r"):format(GOLD, math.floor(share * 100 + 0.5), MUTED), 1, 1, 1)
  end
  tip:Show()
end

local function trySpell(tip, data)
  local ok, err = pcall(onSpell, tip, data)
  if not ok then FM:Err("spell tooltip", err) end
end

local T = TooltipDataProcessor and Enum and Enum.TooltipDataType
if T and T.Spell then
  TooltipDataProcessor.AddTooltipPostCall(T.Spell, trySpell)
elseif GameTooltip:HasScript("OnTooltipSetSpell") then
  GameTooltip:HookScript("OnTooltipSetSpell", function(tip) trySpell(tip) end)
end
GameTooltip:HookScript("OnTooltipCleared", function(tip) tip.__fmSpell = nil end)
