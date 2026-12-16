-- Forever Metrics: how much spell power adds to each of your spells,
-- learned from your own hits.
--
-- Forever blocks the combat log, so hits come from UNIT_COMBAT on your
-- target: a non-physical hit that lands within a few seconds of your cast
-- belongs to that cast. Each hit is saved with the spell power you had for
-- its school, per character and per spell rank. Once a spell has hits at two
-- different spell power levels, the line through them gives the real share:
-- the slope is what each point of spell power adds (talents included), the
-- start is the spell's damage with none. Before that, the tooltip shows an
-- estimate from Classic's rules (cast time / 3.5).
--
-- Saved per character: c.spellHits[spellID] = { n = name, s = school mask,
--   crit = crits, miss = misses, b = { [spell power] = { values... } } }
-- and account-wide ForeverMetricsDB.spellProbe = { seen, secret, used },
-- which says whether Forever gives addons the numbers at all.

local ADDON, ns = ...
local FM = ns.FM

local function safe(v)
  if issecretvalue and issecretvalue(v) then return nil end
  return v
end

local KEEP = 40          -- hits kept per spell power level (newest)
local WINDOW = 3.5       -- seconds from cast to hit (travel time)
local MIN_HITS = 4       -- hits a spell power level needs to count
local MIN_SPAN = 10      -- spell power gap needed to measure the share

-- school mask -> GetSpellBonusDamage index
local SCHOOL_INDEX = { [1] = 1, [2] = 2, [4] = 3, [8] = 4, [16] = 5, [32] = 6, [64] = 7 }
local SCHOOL_NAME = { [2] = "Holy", [4] = "Fire", [8] = "Nature", [16] = "Frost", [32] = "Shadow", [64] = "Arcane" }

local function probe()
  local db = ForeverMetricsDB
  if not db then return {} end
  db.spellProbe = db.spellProbe or { seen = 0, secret = 0, used = 0 }
  return db.spellProbe
end

local function store()
  local c = FM.char
  if not c then return nil end
  c.spellHits = c.spellHits or {}
  return c.spellHits
end

local function spellPower(school)
  local i = SCHOOL_INDEX[school]
  if not i or not GetSpellBonusDamage then return 0 end
  local ok, v = pcall(GetSpellBonusDamage, i)
  v = ok and safe(v)
  return type(v) == "number" and math.floor(v + 0.5) or 0
end

local function spellName(id)
  if C_Spell and C_Spell.GetSpellName then
    local ok, n = pcall(C_Spell.GetSpellName, id)
    if ok and safe(n) then return safe(n) end
  end
  if GetSpellInfo then
    local ok, n = pcall(GetSpellInfo, id)
    if ok then return safe(n) end
  end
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

-- Only spells whose text says they deal damage up front are tracked;
-- damage-over-time-only spells ("40 Shadow damage over 12 sec") are skipped,
-- since their ticks can't be told apart from other casts' ticks.
local direct = {}
local function dealsDirect(id)
  if direct[id] ~= nil then return direct[id] end
  local d = description(id)
  if not d then return true end -- text not loaded yet: track it; a heal or buff simply never matches a hit
  d = d:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  -- "18 to 20 Frost damage", or "25 Fire damage" not followed by "over"
  local yes = d:find("%d+ to %d+") ~= nil
  if not yes then
    for rest in d:gmatch("%d+ %a+ damage([^%.,]*)") do
      if not rest:find("^%s*over") then yes = true; break end
    end
  end
  direct[id] = yes
  return yes
end

---------------------------------------------------------------------------
-- Matching hits to casts
---------------------------------------------------------------------------

local pending = {} -- { id, t } oldest first

local function onCast(unit, _, id)
  if safe(unit) ~= "player" then return end
  id = safe(id)
  if type(id) ~= "number" or not FM:GetSetting("spellTrack") then return end
  if not dealsDirect(id) then return end
  local now = GetTime()
  while pending[1] and now - pending[1].t > WINDOW do table.remove(pending, 1) end
  pending[#pending + 1] = { id = id, t = now }
end

local function record(id, school, amount, crit)
  local S = store()
  if not S then return end
  local e = S[id]
  if not e then
    e = { n = spellName(id), s = school, crit = 0, hits = 0, miss = 0, b = {} }
    S[id] = e
  end
  if e.s ~= school then return end -- a different school's hit got here first
  e.hits = (e.hits or 0) + 1
  if crit then e.crit = (e.crit or 0) + 1; return end
  local sp = spellPower(school)
  local list = e.b[sp] or {}
  e.b[sp] = list
  list[#list + 1] = amount
  while #list > KEEP do table.remove(list, 1) end
  e.t = time()
end

local function onCombat(unit, action, descriptor, amount, school)
  if safe(unit) ~= "target" then return end
  local P = probe()
  P.seen = (P.seen or 0) + 1
  action, descriptor, school = safe(action), safe(descriptor), safe(school)
  local amt = safe(amount)
  if amount ~= nil and amt == nil then P.secret = (P.secret or 0) + 1; return end
  if type(school) ~= "number" or school == 1 or not SCHOOL_NAME[school] then return end -- physical or mixed
  if not pending[1] then return end
  local now = GetTime()
  while pending[1] and now - pending[1].t > WINDOW do table.remove(pending, 1) end
  -- the oldest waiting cast of this school (or of a school not learned yet)
  local S = store() or {}
  for i, p in ipairs(pending) do
    local known = S[p.id] and S[p.id].s
    if not known or known == school then
      table.remove(pending, i)
      if action == "WOUND" and type(amt) == "number" and amt > 0 then
        if descriptor == nil or descriptor == "" or descriptor == "CRITICAL" then
          P.used = (P.used or 0) + 1
          record(p.id, school, amt, descriptor == "CRITICAL")
        end
      elseif action == "MISS" or action == "RESIST" or action == "IMMUNE" then
        local e = S[p.id]
        if e then e.miss = (e.miss or 0) + 1 end
      end
      return
    end
  end
end

---------------------------------------------------------------------------
-- What the hits say
---------------------------------------------------------------------------

local function median(list)
  local t = {}
  for i, v in ipairs(list) do t[i] = v end
  table.sort(t)
  local n = #t
  if n == 0 then return nil end
  if n % 2 == 1 then return t[(n + 1) / 2] end
  return (t[n / 2] + t[n / 2 + 1]) / 2
end

-- Classic's rule of thumb for a direct spell: cast time / 3.5 sec,
-- at least 1.5 sec, at most 100%; spells learned before level 20 get less.
local function ruleShare(id)
  local ct = castTime(id)
  if type(ct) ~= "number" then return nil end
  local secs = math.min(math.max(ct / 1000, 1.5), 3.5)
  return secs / 3.5
end

-- Returns a table about the spell, or nil if there's nothing on it yet:
--   typical (normal hit at your current spell power, measured or nearest),
--   hits, critPct, sp (now), share (per point), measured (true/false), levels
function FM:SpellReport(id)
  local S = store()
  local e = S and S[id]
  local sp = 0
  if e then sp = spellPower(e.s) end
  local rows, total = {}, 0
  if e then
    for p, list in pairs(e.b or {}) do
      total = total + #list
      if #list >= MIN_HITS then rows[#rows + 1] = { sp = p, med = median(list), n = #list } end
    end
  end
  local r = { sp = sp, hits = e and e.hits or 0, critPct = e and e.hits and e.hits > 0 and (e.crit or 0) / e.hits * 100 or nil,
              normal = total, school = e and e.s, levels = #rows }
  -- a weighted line through each spell power level's typical hit
  if #rows >= 2 then
    local lo, hi = math.huge, -math.huge
    local sw, sx, sy, sxx, sxy = 0, 0, 0, 0, 0
    for _, row in ipairs(rows) do
      lo, hi = math.min(lo, row.sp), math.max(hi, row.sp)
      local w = row.n
      sw, sx, sy = sw + w, sx + w * row.sp, sy + w * row.med
      sxx, sxy = sxx + w * row.sp * row.sp, sxy + w * row.sp * row.med
    end
    local den = sw * sxx - sx * sx
    if hi - lo >= MIN_SPAN and den > 0 then
      r.share = (sw * sxy - sx * sy) / den
      r.base = (sy - r.share * sx) / sw
      r.measured = true
      r.span = { lo, hi }
    end
  end
  if not r.share then r.share = ruleShare(id) end
  -- typical hit at today's spell power: measured there, or from the line
  local here = e and e.b and e.b[sp]
  if here and #here >= MIN_HITS then
    r.typical = median(here)
  elseif r.measured then
    r.typical = r.base + r.share * sp
  elseif #rows > 0 then
    table.sort(rows, function(a, b) return math.abs(a.sp - sp) < math.abs(b.sp - sp) end)
    r.typical, r.typicalAt = rows[1].med, rows[1].sp
  end
  if not e and not r.share then return nil end
  return r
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
  if type(id) ~= "number" or not description(id) or not dealsDirect(id) then return end
  local r = FM:SpellReport(id)
  if not r then return end
  local school = r.school
  local sp = r.sp
  if not school then
    -- no hits yet: show the estimate only if the spell has a cast to time
    if not r.share then return end
  end
  tip.__fmSpell = true
  if r.typical then
    local crit = r.critPct and (", %d%% crit"):format(math.floor(r.critPct + 0.5)) or ""
    local at = r.typicalAt and (MUTED .. " (at %d spell power)|r"):format(r.typicalAt) or ""
    tip:AddLine(("%sYour hits:|r %d typical%s  %s%d hits%s|r"):format(GOLD, math.floor(r.typical + 0.5), at, MUTED, r.hits, crit), 1, 1, 1)
  end
  if r.share and school then
    local adds = r.share * sp
    local how = r.measured and ("measured, %d-%d spell power"):format(r.span[1], r.span[2]) or "estimate, cast time / 3.5"
    tip:AddLine(("%sSpell power %d:|r about +%d per hit  %s%d%% of it, %s|r"):format(GOLD, sp, math.floor(adds + 0.5), MUTED, math.floor(r.share * 100 + 0.5), how), 1, 1, 1)
  elseif r.share then
    tip:AddLine(("%sSpell power:|r about %d%% of it per hit  %s(estimate; cast it a few times to measure)|r"):format(GOLD, math.floor(r.share * 100 + 0.5), MUTED), 1, 1, 1)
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

---------------------------------------------------------------------------
-- /fm spells
---------------------------------------------------------------------------

function FM:SpellsCommand(rest)
  local P = probe()
  local head = "|cffe8c27aForever Metrics|r spells: "
  if rest == "clear" then
    if FM.char then FM.char.spellHits = {} end
    print(head .. "this character's spell hits are cleared.")
    return
  end
  if (P.seen or 0) == 0 then
    print(head .. "no hits on your target seen yet. Cast a damage spell at something and try again.")
  elseif (P.secret or 0) > 0 and (P.used or 0) == 0 then
    print(head .. ("Forever hides the damage numbers from addons (%d of %d hits were hidden), so this can't measure anything."):format(P.secret, P.seen))
    return
  end
  local list = {}
  for id, e in pairs(store() or {}) do
    local r = FM:SpellReport(id)
    if r and (e.hits or 0) > 0 then list[#list + 1] = { id = id, e = e, r = r } end
  end
  table.sort(list, function(a, b) return (a.e.hits or 0) > (b.e.hits or 0) end)
  if #list == 0 then print(head .. "nothing recorded on this character yet."); return end
  for i, x in ipairs(list) do
    if i > 10 then break end
    local r = x.r
    local share = r.share and ("%d%%%s"):format(math.floor(r.share * 100 + 0.5), r.measured and "" or " (est.)") or "?"
    print(("  %s (%s): %s typical, %d hits, spell power share %s, %d spell power levels"):format(
      x.e.n or x.id, SCHOOL_NAME[x.e.s] or "?", r.typical and math.floor(r.typical + 0.5) or "-", x.e.hits or 0, share, r.levels))
  end
  print(MUTED .. "  The share is measured once a spell has " .. MIN_HITS .. "+ hits at two spell power levels "
    .. MIN_SPAN .. "+ apart: swap a spell power item on or off for a while. /fm spells clear starts over.|r")
end

local ev = CreateFrame("Frame")
ev:SetScript("OnEvent", FM:Wrap("spells", function(_, event, ...)
  if event == "UNIT_SPELLCAST_SUCCEEDED" then onCast(...)
  elseif event == "UNIT_COMBAT" then onCombat(...)
  elseif event == "PLAYER_TARGET_CHANGED" then wipe(pending) end
end))
for _, e in ipairs({ "UNIT_SPELLCAST_SUCCEEDED", "UNIT_COMBAT", "PLAYER_TARGET_CHANGED" }) do pcall(ev.RegisterEvent, ev, e) end

-- for the stand-in test
FM.__spells = { onCast = onCast, onCombat = onCombat, pending = pending }
