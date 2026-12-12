-- Forever Professions: the skill a herb or ore needs to gather
--   Hover Fadeleaf: "Gather: Herbalism 160", with your rank on the right,
--   coloured like a recipe (orange, yellow, green, grey; red if too low).
-- Skills come from Forever's node data on Wowhead (Requires Herbalism (160)).
-- Items that come from several nodes (Thorium Ore, stones, Swiftthistle)
-- use the lowest.

local ADDON, ns = ...
local FP = ns.FP

FP.GATHER = {
  -- Herbalism
  [765] = { "Herbalism", 1 }, [2447] = { "Herbalism", 1 }, [2449] = { "Herbalism", 15 }, [785] = { "Herbalism", 50 },
  [2452] = { "Herbalism", 50 }, [2450] = { "Herbalism", 70 }, [3820] = { "Herbalism", 85 }, [2453] = { "Herbalism", 100 },
  [3355] = { "Herbalism", 115 }, [3369] = { "Herbalism", 120 }, [3356] = { "Herbalism", 125 }, [3357] = { "Herbalism", 150 },
  [3818] = { "Herbalism", 160 }, [3821] = { "Herbalism", 170 }, [3358] = { "Herbalism", 185 }, [3819] = { "Herbalism", 195 },
  [4625] = { "Herbalism", 205 }, [8153] = { "Herbalism", 210 }, [8831] = { "Herbalism", 210 }, [8836] = { "Herbalism", 220 },
  [8838] = { "Herbalism", 230 }, [8839] = { "Herbalism", 235 }, [8845] = { "Herbalism", 245 }, [8846] = { "Herbalism", 250 },
  [13464] = { "Herbalism", 260 }, [13463] = { "Herbalism", 270 }, [13465] = { "Herbalism", 280 }, [13466] = { "Herbalism", 285 },
  [13467] = { "Herbalism", 290 }, [13468] = { "Herbalism", 300 },
  -- Mining
  [2770] = { "Mining", 1 }, [2835] = { "Mining", 1 }, [2771] = { "Mining", 65 }, [2836] = { "Mining", 65 },
  [3340] = { "Mining", 65 }, [2775] = { "Mining", 75 }, [2772] = { "Mining", 125 }, [2838] = { "Mining", 125 },
  [2776] = { "Mining", 155 }, [3858] = { "Mining", 175 }, [7912] = { "Mining", 175 }, [7911] = { "Mining", 230 },
  [11370] = { "Mining", 230 }, [10620] = { "Mining", 245 }, [12365] = { "Mining", 245 },
}

local RED = "ff4040"

-- Gathering skill-ups: orange until 25 over, yellow until 50, green until 100
local function diff(rank, need)
  if rank >= need + 100 then return 3 elseif rank >= need + 50 then return 2
  elseif rank >= need + 25 then return 1 end
  return 0
end

local function colored(rank, need)
  local hex = rank < need and RED or FP.DIFF_COLOR[diff(rank, need)]
  return "|cff" .. hex .. rank .. "|r"
end

-- left, right for the tooltip line, or nil if the item isn't gathered
function FP:GatherLine(item)
  local g = self.GATHER[item]
  if not g then return nil end
  local prof, need = g[1], g[2]
  local left = "|cffe8c27aGather:|r " .. prof .. " " .. need
  local me = self:CharKey()
  local rank = self:Rank(me, prof)
  if rank then return left, "you " .. colored(rank, need) end
  -- not this character's profession: the best of your others who have it
  if not self:GetSetting("tipAlts") then return left, "" end
  local bestKey, bestRank
  for key in pairs(self:DB().chars) do
    local r = key ~= me and self:Rank(key, prof)
    if r and (not bestRank or r > bestRank) then bestKey, bestRank = key, r end
  end
  if bestKey then return left, self:CharName(bestKey, true) .. " " .. colored(bestRank, need) end
  return left, ""
end
