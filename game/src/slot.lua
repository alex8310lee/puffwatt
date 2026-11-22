-- 3x3 슬롯: 굴리기 · 결과 판정
local D = require("src.data")
local S = {}

function S.roll(weights)
  local total = 0
  for _, id in ipairs(D.SYMBOLS) do total = total + (weights[id] or 0) end
  local r = love.math.random() * total
  for _, id in ipairs(D.SYMBOLS) do
    r = r - (weights[id] or 0)
    if r <= 0 and (weights[id] or 0) > 0 then return id end
  end
  return "coin"
end

function S.newGrid(weights)
  local g = {}
  for r = 1, 3 do g[r] = {} for c = 1, 3 do g[r][c] = S.roll(weights) end end
  return g
end

local isUnit = { guard = true, archer = true, mage = true }

-- 결과: summons = { {type, tier} }, gold, threat, lines = { {cells, kind} }
function S.resolve(grid, mods)
  local res = { summons = {}, gold = 0, threat = 0, lines = {}, elite = 0 }
  local count = { guard = 0, archer = 0, mage = 0 }
  local wild, coins, skulls = 0, 0, 0
  for r = 1, 3 do for c = 1, 3 do
    local s = grid[r][c]
    if isUnit[s] then count[s] = count[s] + 1
    elseif s == "wild" then wild = wild + 1
    elseif s == "coin" then coins = coins + 1
    elseif s == "skull" then skulls = skulls + 1 end
  end end

  for _, t in ipairs(D.UNIT_ORDER) do
    local n = count[t] + (count[t] > 0 and wild or 0)
    if n >= 3 then res.summons[#res.summons + 1] = { type = t, tier = 1 } end
    if n >= 5 then res.summons[#res.summons + 1] = { type = t, tier = 1 } end
  end

  for _, line in ipairs(D.LINES) do
    local kind, ok = nil, true
    local syms = {}
    for i, rc in ipairs(line) do syms[i] = grid[rc[1]][rc[2]] end
    if syms[1] == "skull" and syms[2] == "skull" and syms[3] == "skull" then kind = "skull"
    elseif syms[1] == "coin" and syms[2] == "coin" and syms[3] == "coin" then kind = "coin"
    else
      for _, s in ipairs(syms) do
        if s ~= "wild" then
          if not isUnit[s] or (kind and kind ~= s) then ok = false; break end
          kind = s
        end
      end
      if ok and not kind then kind = D.UNIT_ORDER[love.math.random(#D.UNIT_ORDER)] end
      if not ok then kind = nil end
    end
    if kind then
      res.lines[#res.lines + 1] = { cells = line, kind = kind }
      if kind == "coin" then res.gold = res.gold + 5
      elseif kind == "skull" then res.elite = res.elite + 1
      else res.summons[#res.summons + 1] = { type = kind, tier = 2 } end
    end
  end

  res.gold = res.gold + coins * (1 + mods.coinBonus)
  res.threat = skulls
  return res
end

return S
