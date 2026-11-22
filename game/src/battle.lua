-- 자동 전투 시뮬레이션. 좌표 단위는 '칸' (x: 0 = 성벽, FIELD_COLS = 적 출현 지점)
local D = require("src.data")
local B = {}
B.ROWS, B.FIELD_COLS, B.DEPLOY_COLS = 3, 9, 3

function B.unitStats(g, u)
  local def, m = D.UNITS[u.type], D.TIER_MULT[u.tier]
  local hp, dmg = def.hp * m, def.dmg * m
  if u.type == "guard" then hp = hp * g.mods.guardHp end
  if u.type == "archer" then dmg = dmg * g.mods.archerDmg end
  return { maxhp = math.floor(hp), dmg = dmg, rate = def.rate / g.mods.atkSpeed, range = def.range,
    kind = def.kind, splash = (def.splash or 0) * g.mods.mageSplash }
end

function B.makeWave(w, threat, elite)
  local list = {}
  local n = 6 + math.floor(w * 2)
  for _ = 1, n do
    local r, t = love.math.random(), "grunt"
    if w >= 2 and r < 0.3 then t = "runner" elseif w >= 3 and r < 0.5 then t = "brute" end
    list[#list + 1] = t
  end
  for _ = 1, elite * 2 do list[#list + 1] = "brute" end
  if w % 5 == 0 then list[#list + 1] = "boss" end
  return list, (1.26 ^ (w - 1)) * (1 + 0.08 * threat)
end

function B.start(g)
  local units = {}
  for r = 1, B.ROWS do for c = 1, B.DEPLOY_COLS do
    local u = g.board[r][c]
    if u then
      local st = B.unitStats(g, u)
      units[#units + 1] = { ref = u, type = u.type, tier = u.tier, row = r, x = c - 0.5, hp = st.maxhp, st = st, cd = love.math.random() * 0.4, flash = 0 }
    end
  end end
  local queue, hpScale = B.makeWave(g.wave, g.threat, g.elite)
  g.battle = { units = units, enemies = {}, queue = queue, hpScale = hpScale, spawnT = 0.3,
    spawnGap = math.max(0.35, 1.0 - g.wave * 0.03), shots = {}, fx = {}, leaked = 0, killed = 0, total = #queue }
end

local function spawn(bt, t)
  local def = D.ENEMIES[t]
  local hp = def.hp * bt.hpScale
  bt.enemies[#bt.enemies + 1] = { type = t, def = def, row = love.math.random(B.ROWS), x = B.FIELD_COLS + 0.3, hp = hp, maxhp = hp,
    cd = 0, rc = def.r / 96, flash = 0, wob = love.math.random() * 6 }
end

local function damageEnemy(bt, e, dmg)
  e.hp = e.hp - dmg; e.flash = 0.12
  bt.fx[#bt.fx + 1] = { kind = "num", text = tostring(math.floor(dmg + 0.5)), row = e.row, x = e.x, t = 0.6 }
end

function B.update(g, dt)
  local bt = g.battle
  -- 적 출현
  bt.spawnT = bt.spawnT - dt
  if bt.spawnT <= 0 and #bt.queue > 0 then
    spawn(bt, table.remove(bt.queue, 1)); bt.spawnT = bt.spawnGap * (0.7 + love.math.random() * 0.6)
  end

  -- 유닛 공격
  for _, u in ipairs(bt.units) do
    u.flash = math.max(0, u.flash - dt)
    if u.hp > 0 then
      u.cd = u.cd - dt
      if u.cd <= 0 then
        local target, best = nil, math.huge
        for _, e in ipairs(bt.enemies) do
          if e.hp > 0 then
            local dx = e.x - u.x
            if u.st.kind == "melee" then
              if e.row == u.row and dx > -0.3 and dx <= u.st.range + e.rc then
                if e.x < best then target, best = e, e.x end
              end
            else
              local dy = e.row - u.row
              if dx > -0.3 and math.sqrt(dx * dx + dy * dy) <= u.st.range and e.x < best then target, best = e, e.x end
            end
          end
        end
        if target then
          u.cd = u.st.rate
          if u.st.kind == "melee" then
            damageEnemy(bt, target, u.st.dmg)
            bt.fx[#bt.fx + 1] = { kind = "slash", row = u.row, x = u.x + 0.45, t = 0.15 }
          else
            bt.shots[#bt.shots + 1] = { x = u.x + 0.2, y = u.row, target = target, dmg = u.st.dmg, splash = u.st.splash, kind = u.type, speed = u.st.kind == "splash" and 7 or 11 }
          end
        else u.cd = 0.1 end
      end
    end
  end

  -- 투사체
  for i = #bt.shots, 1, -1 do
    local s = bt.shots[i]
    local tx, ty = s.target.x, s.target.row
    local dx, dy = tx - s.x, ty - s.y
    local d = math.sqrt(dx * dx + dy * dy)
    local step = s.speed * dt
    if d <= step or s.target.hp <= 0 then
      if s.target.hp > 0 or s.splash > 0 then
        if s.splash > 0 then
          for _, e in ipairs(bt.enemies) do
            if e.hp > 0 then
              local ex, ey = e.x - tx, e.row - ty
              if math.sqrt(ex * ex + ey * ey) <= s.splash then damageEnemy(bt, e, s.dmg) end
            end
          end
          bt.fx[#bt.fx + 1] = { kind = "boom", row = ty, x = tx, r = s.splash, t = 0.3 }
        else damageEnemy(bt, s.target, s.dmg) end
      end
      table.remove(bt.shots, i)
    else
      s.x, s.y = s.x + dx / d * step, s.y + dy / d * step
    end
  end

  -- 적 이동 · 공격
  for i = #bt.enemies, 1, -1 do
    local e = bt.enemies[i]
    e.flash = math.max(0, e.flash - dt)
    if e.hp <= 0 then
      bt.killed = bt.killed + 1
      local coin = (e.type == "boss" and 5) or (e.type == "brute" and 1) or 0
      if coin > 0 then g.gold = g.gold + coin; bt.fx[#bt.fx + 1] = { kind = "gold", text = "+" .. coin .. "G", row = e.row, x = e.x, t = 0.9 } end
      table.remove(bt.enemies, i)
    else
      local blocker
      for _, u in ipairs(bt.units) do
        if u.hp > 0 and u.row == e.row and u.x < e.x and e.x - u.x <= 0.42 + e.rc then
          if not blocker or u.x > blocker.x then blocker = u end
        end
      end
      if blocker then
        e.cd = e.cd - dt
        if e.cd <= 0 then
          e.cd = e.def.rate
          blocker.hp = blocker.hp - e.def.dmg * (1 + 0.08 * (g.wave - 1)); blocker.flash = 0.12
        end
      else
        e.x = e.x - e.def.speed * dt
        e.wob = e.wob + dt * 8
        if e.x <= 0 then
          g.baseHp = g.baseHp - e.def.base; bt.leaked = bt.leaked + 1
          bt.fx[#bt.fx + 1] = { kind = "hit", t = 0.35 }
          table.remove(bt.enemies, i)
        end
      end
    end
  end

  for i = #bt.fx, 1, -1 do local f = bt.fx[i]; f.t = f.t - dt; if f.t <= 0 then table.remove(bt.fx, i) end end

  if g.baseHp <= 0 then return "lose" end
  if #bt.queue == 0 and #bt.enemies == 0 then return "win" end
end

return B
