-- SPIN KEEP (스핀 킵) — 슬롯머신으로 유닛을 뽑아 성벽을 지키는 로그라이트 디펜스
local D = require("src.data")
local S = require("src.slot")
local B = require("src.battle")
local G = require("src.gfx")
local C = G.C

local VW, VH = 1280, 720
local scale, ox, oy = 1, 0, 0
local CELL, FX, FY = 96, 400, 96               -- 전장
local RX, RY, RC = 44, 110, 104                -- 슬롯 릴
local BENCH_N, BX, BY, BS = 8, 400, 500, 92    -- 대기석

local g, spin, drag, hits, mouse = nil, nil, nil, {}, { x = 0, y = 0 }
local best = 0
local state = "title"

---------------------------------------------------------------- 유틸
local function copy(t) local o = {} for k, v in pairs(t) do o[k] = v end return o end
local function toast(msg, col) g.toasts[#g.toasts + 1] = { msg = msg, col = col or C.fg, t = 2.2 } end
local function log(msg) table.insert(g.log, 1, msg); if #g.log > 4 then table.remove(g.log) end end
local function inRect(x, y, rx, ry, rw, rh) return x >= rx and x < rx + rw and y >= ry and y < ry + rh end
local function cellRect(r, c) return FX + (c - 1) * CELL, FY + (r - 1) * CELL, CELL, CELL end
local function benchRect(i) return BX + (i - 1) * (BS + 8), BY, BS, BS end
local function spinCost() return math.max(1, g.extraCost - g.mods.spinCostDown) end
local function boardCap() return math.min(9, 3 + math.floor(g.wave / 2) + (g.mods.capBonus or 0)) end
local function boardCount()
  local n = 0
  for r = 1, 3 do for c = 1, 3 do if g.board[r][c] then n = n + 1 end end end
  return n
end

local function loadBest()
  local s = love.filesystem.getInfo("best.txt") and love.filesystem.read("best.txt")
  best = tonumber(s) or 0
end

local function newGame()
  g = {
    gold = 6, baseHp = 20, baseMax = 20, wave = 1, threat = 0, elite = 0,
    weights = copy(D.BASE_WEIGHTS),
    mods = { freeSpins = 2, coinBonus = 0, atkSpeed = 1, archerDmg = 1, guardHp = 1, mageSplash = 1, interestCap = 3, spinCostDown = 0 },
    bench = {}, board = { {}, {}, {} }, cores = {}, log = {}, toasts = {}, fx = {},
    freeLeft = 2, extraCost = 2, speed = 1, lineFlash = nil,
  }
  g.grid = S.newGrid(g.weights)
  g.bench[1] = { type = "guard", tier = 1 }
  g.bench[2] = { type = "archer", tier = 1 }
  log("스핀을 돌려 유닛을 모으세요!")
  state = "prep"
end

---------------------------------------------------------------- 유닛 관리
local function eachUnit(fn)
  for i = 1, BENCH_N do if g.bench[i] then fn(g.bench[i], "bench", i) end end
  for r = 1, 3 do for c = 1, B.DEPLOY_COLS do if g.board[r][c] then fn(g.board[r][c], "board", r, c) end end end
end

local function removeAt(where, a, b) if where == "bench" then g.bench[a] = nil else g.board[a][b] = nil end end

local function merge()
  local changed = true
  while changed do
    changed = false
    for tier = 1, 2 do
      for _, t in ipairs(D.UNIT_ORDER) do
        local found = {}
        eachUnit(function(u, where, a, b) if u.type == t and u.tier == tier then found[#found + 1] = { u = u, where = where, a = a, b = b } end end)
        if #found >= 3 then
          table.sort(found, function(x, y) return (x.where == "board" and 0 or 1) < (y.where == "board" and 0 or 1) end)
          found[1].u.tier = tier + 1
          removeAt(found[2].where, found[2].a, found[2].b)
          removeAt(found[3].where, found[3].a, found[3].b)
          toast(D.UNITS[t].name .. " 합성! " .. string.rep("★", tier + 1), C.gold)
          changed = true
          break
        end
      end
      if changed then break end
    end
  end
end

local function addUnit(t, tier)
  for i = 1, BENCH_N do
    if not g.bench[i] then g.bench[i] = { type = t, tier = tier }; return true end
  end
  g.gold = g.gold + 1
  toast("대기석이 가득 차서 +1G로 바꿨습니다", C.mute)
  return false
end

local function sell(where, a, b)
  local u = where == "bench" and g.bench[a] or g.board[a][b]
  if not u then return end
  local price = D.SELL[u.tier]
  removeAt(where, a, b); g.gold = g.gold + price
  toast(D.UNITS[u.type].name .. " 판매 +" .. price .. "G", C.gold)
end

---------------------------------------------------------------- 스핀
local function trySpin()
  if state ~= "prep" or spin then return end
  if g.freeLeft > 0 then g.freeLeft = g.freeLeft - 1
  else
    local cost = spinCost()
    if g.gold < cost then toast("골드가 부족합니다 (" .. cost .. "G 필요)", C.red); return end
    g.gold = g.gold - cost; g.extraCost = g.extraCost + 1
  end
  spin = { t = 0, final = S.newGrid(g.weights), stops = { 0.55, 0.8, 1.05 }, disp = S.newGrid(g.weights), swap = 0 }
end

local function finishSpin()
  g.grid = spin.final; spin = nil
  local res = S.resolve(g.grid, g.mods)
  g.gold = g.gold + res.gold
  g.threat = g.threat + res.threat
  g.elite = g.elite + res.elite
  g.lineFlash = { lines = res.lines, t = 1.4 }
  local parts = {}
  for _, s in ipairs(res.summons) do
    addUnit(s.type, s.tier)
    parts[#parts + 1] = D.UNITS[s.type].name .. string.rep("★", s.tier)
  end
  merge()
  if #parts > 0 then log("소환: " .. table.concat(parts, ", ")) else log("소환 없음 — 같은 유닛 심볼 3개가 필요해요") end
  if res.gold > 0 then log("골드 +" .. res.gold) end
  if res.threat > 0 then log("해골 " .. res.threat .. "개 — 다음 웨이브 강화 +" .. (res.threat * 8) .. "%") end
  if res.elite > 0 then toast("해골 라인! 정예 거한이 추가됩니다", C.red) end
end

---------------------------------------------------------------- 진행
local function startBattle()
  if state ~= "prep" or spin then return end
  local any = false
  for r = 1, 3 do for c = 1, B.DEPLOY_COLS do if g.board[r][c] then any = true end end end
  if not any then toast("대기석의 유닛을 전장 왼쪽 파란 칸으로 끌어다 놓으세요", C.red); return end
  B.start(g); state = "battle"
end

local function winWave()
  local income = 3 + math.floor(g.wave / 2)
  local interest = math.min(g.mods.interestCap, math.floor(g.gold / 5))
  g.gold = g.gold + income + interest
  g.reward = { income = income, interest = interest, leaked = g.battle.leaked, choices = {} }
  local pool = {}
  for i = 1, #D.CORES do pool[i] = D.CORES[i] end
  for _ = 1, 3 do g.reward.choices[#g.reward.choices + 1] = table.remove(pool, love.math.random(#pool)) end
  state = "reward"
end

local function pickCore(core)
  core.apply(g)
  g.cores[core.id] = (g.cores[core.id] or 0) + 1
  g.wave = g.wave + 1
  g.threat, g.elite = 0, 0
  g.freeLeft, g.extraCost = g.mods.freeSpins, 2
  g.battle, g.reward = nil, nil
  log("웨이브 " .. g.wave .. " 준비 — " .. core.name .. " 획득")
  state = "prep"
end

local function gameOver()
  if g.wave - 1 > best then best = g.wave - 1; love.filesystem.write("best.txt", tostring(best)) end
  state = "over"
end

---------------------------------------------------------------- 그리기
local function button(label, x, y, w, h, fn, col, disabled)
  local hov = not disabled and inRect(mouse.x, mouse.y, x, y, w, h)
  G.rect(disabled and C.panel2 or (col or C.gold), x, y, w, h, 8, disabled and 1 or (hov and 1 or 0.88))
  G.text(label, G.F.big, disabled and C.mute or C.bg, x, y + (h - G.F.big:getHeight()) / 2, w, "center")
  if not disabled then hits[#hits + 1] = { x = x, y = y, w = w, h = h, fn = fn } end
end

local function drawTop()
  G.rect(C.panel, 0, 0, VW, 56, 0)
  G.text("SPIN KEEP", G.F.big, C.gold, 20, 15)
  G.text("웨이브 " .. g.wave .. (g.wave % 5 == 0 and "  · 보스" or ""), G.F.big, C.fg, 400, 15)
  -- 성벽 체력
  G.text("성벽", G.F.body, C.mute, 620, 18)
  G.hpBar(668, 25, 220, g.baseHp / g.baseMax, g.baseHp / g.baseMax > 0.35 and C.green or C.red)
  G.text(math.max(0, g.baseHp) .. " / " .. g.baseMax, G.F.body, C.fg, 896, 18)
  G.color(C.gold); love.graphics.circle("fill", 1140, 28, 11)
  G.text(g.gold .. " G", G.F.big, C.gold, 1158, 15)
end

local function drawSlot()
  G.rect(C.panel, 20, 72, 360, 628, 10)
  G.text("슬롯머신", G.F.body, C.mute, 44, 84)
  local wsum = 0
  for _, id in ipairs(D.SYMBOLS) do wsum = wsum + g.weights[id] end
  for c = 1, 3 do
    local x = RX + (c - 1) * RC
    love.graphics.setScissor(ox + x * scale, oy + RY * scale, (RC - 4) * scale, (RC * 3 - 4) * scale)
    for r = 1, 3 do
      local y = RY + (r - 1) * RC
      G.rect(C.panel2, x, y, RC - 4, RC - 4, 8)
      local spinning = spin and spin.t < spin.stops[c]
      if spinning then
        local off = (spin.t * 1400) % RC
        G.symbol(spin.disp[r][c], x + RC / 2 - 2, y + RC / 2 - 2 + off - RC, RC - 10, 0.85)
        G.symbol(spin.disp[(r % 3) + 1][c], x + RC / 2 - 2, y + RC / 2 - 2 + off, RC - 10, 0.85)
      else
        local grid = spin and spin.final or g.grid
        G.symbol(grid[r][c], x + RC / 2 - 2, y + RC / 2 - 2, RC - 10)
      end
    end
    love.graphics.setScissor()
  end
  -- 당첨 라인 강조
  if g.lineFlash and g.lineFlash.t > 0 then
    love.graphics.setLineWidth(6)
    for _, l in ipairs(g.lineFlash.lines) do
      local a, b = l.cells[1], l.cells[3]
      local col = l.kind == "skull" and C.red or (l.kind == "coin" and C.gold or (D.UNITS[l.kind] and D.UNITS[l.kind].color or C.fg))
      G.color(col, math.min(1, g.lineFlash.t))
      love.graphics.line(RX + (a[2] - 0.5) * RC - 2, RY + (a[1] - 0.5) * RC - 2, RX + (b[2] - 0.5) * RC - 2, RY + (b[1] - 0.5) * RC - 2)
    end
    love.graphics.setLineWidth(1)
  end

  local label
  if g.freeLeft > 0 then label = "스핀  (무료 " .. g.freeLeft .. ")" else label = "스핀  (" .. spinCost() .. "G)" end
  button(label, RX, 432, 308, 56, trySpin, C.gold, state ~= "prep" or spin ~= nil)

  local y = 500
  for i, m in ipairs(g.log) do G.text(m, G.F.small, i == 1 and C.fg or C.mute, RX, y, 308); y = y + 20 end

  -- 확률 · 코어
  y = 590
  local px = RX
  for _, id in ipairs(D.SYMBOLS) do
    if g.weights[id] > 0 then
      G.symbol(id, px + 12, y + 10, 26)
      G.text(math.floor(g.weights[id] / wsum * 100 + 0.5) .. "%", G.F.tiny, C.mute, px + 26, y + 3)
      px = px + 52
    end
  end
  y = 622
  local parts = {}
  for _, core in ipairs(D.CORES) do
    local n = g.cores[core.id]
    if n then parts[#parts + 1] = core.name .. (n > 1 and (" x" .. n) or "") end
  end
  G.text(#parts > 0 and ("코어: " .. table.concat(parts, " · ")) or "코어: 없음 (웨이브 클리어 시 선택)", G.F.small, C.mute, RX, y, 308)
end

local function unitAtMouse()
  for i = 1, BENCH_N do
    if g.bench[i] and inRect(mouse.x, mouse.y, benchRect(i)) then return g.bench[i] end
  end
  for r = 1, 3 do for c = 1, B.DEPLOY_COLS do
    if g.board[r][c] and inRect(mouse.x, mouse.y, cellRect(r, c)) then return g.board[r][c] end
  end end
end

local function drawField()
  local lg = love.graphics
  G.rect(C.field, FX, FY, CELL * B.FIELD_COLS, CELL * 3, 4)
  for r = 1, 3 do for c = 1, B.FIELD_COLS do
    local x, y = cellRect(r, c)
    if c <= B.DEPLOY_COLS then G.rect(C.deploy, x + 2, y + 2, CELL - 4, CELL - 4, 6, state == "prep" and 0.9 or 0.45)
    else G.outline(C.line, x, y, CELL, CELL, 0) end
  end end
  -- 성벽
  local hitFx = false
  if g.battle then for _, f in ipairs(g.battle.fx) do if f.kind == "hit" then hitFx = true end end end
  G.rect(hitFx and C.red or { 0.55, 0.52, 0.48 }, FX - 16, FY - 6, 14, CELL * 3 + 12, 3)
  G.color({ 0, 0, 0 }, 0.25)
  for i = 0, 8 do lg.rectangle("fill", FX - 16, FY - 6 + i * 37, 14, 3) end

  if state == "battle" or (state == "reward" and g.battle) then
    local bt = g.battle
    for _, u in ipairs(bt.units) do
      local cx, cy = FX + u.x * CELL, FY + (u.row - 0.5) * CELL
      if u.hp > 0 then G.unit(u, cx, cy, CELL * 0.9, u.hp / u.st.maxhp, u.flash)
      else G.color({ 1, 1, 1 }, 0.15); lg.circle("line", cx, cy, CELL * 0.3) end
    end
    for _, e in ipairs(bt.enemies) do G.enemy(e, FX + e.x * CELL, FY + (e.row - 0.5) * CELL, CELL) end
    for _, s in ipairs(bt.shots) do
      local sx, sy = FX + s.x * CELL, FY + (s.y - 0.5) * CELL
      if s.kind == "mage" then G.color(D.UNITS.mage.color); lg.circle("fill", sx, sy, 7)
      else G.color({ 0.9, 0.9, 0.7 }); lg.setLineWidth(3); lg.line(sx - 10, sy, sx + 4, sy); lg.setLineWidth(1) end
    end
    for _, f in ipairs(bt.fx) do
      local fx, fy = FX + (f.x or 0) * CELL, FY + ((f.row or 1) - 0.5) * CELL
      if f.kind == "num" then G.text(f.text, G.F.small, { 1, 1, 1, f.t / 0.6 }, fx - 20, fy - 34 - (0.6 - f.t) * 30, 40, "center")
      elseif f.kind == "gold" then G.text(f.text, G.F.body, { C.gold[1], C.gold[2], C.gold[3], f.t }, fx - 30, fy - 50 - (0.9 - f.t) * 30, 60, "center")
      elseif f.kind == "boom" then G.color(D.UNITS.mage.color, f.t / 0.3 * 0.6); lg.circle("fill", fx, fy, f.r * CELL * (1.2 - f.t))
      elseif f.kind == "slash" then G.color({ 1, 1, 1 }, f.t / 0.15); lg.setLineWidth(3); lg.arc("line", "open", fx, fy, 22, -0.9, 0.9); lg.setLineWidth(1) end
    end
  else
    for r = 1, 3 do for c = 1, B.DEPLOY_COLS do
      local u = g.board[r][c]
      if u and not (drag and drag.u == u) then
        local x, y = cellRect(r, c); G.unit(u, x + CELL / 2, y + CELL / 2, CELL * 0.9)
      end
    end end
  end
end

local function drawControls()
  local y = FY + CELL * 3 + 16
  if state == "prep" then
    local n = 5 + math.floor(g.wave * 1.6) + g.elite * 2
    local info = "다음 웨이브: 적 약 " .. n .. "마리" .. (g.wave % 5 == 0 and " + 보스 심판자" or "")
    if g.threat > 0 then info = info .. "  ·  해골 강화 +" .. (g.threat * 8) .. "%" end
    G.text(info, G.F.body, g.threat > 0 and C.red or C.fg, FX, y + 4)
    G.text("배치 " .. boardCount() .. " / " .. boardCap(), G.F.body, boardCount() >= boardCap() and C.gold or C.mute, FX + CELL * B.FIELD_COLS - 330, y + 14, 120, "right")
    G.text("Space 스핀 · Enter 전투 · 우클릭 판매 · 같은 유닛 3개 = 자동 합성", G.F.small, C.mute, FX, y + 28)
    button("전투 시작", FX + CELL * B.FIELD_COLS - 200, y, 200, 52, startBattle, C.green, spin ~= nil)
  elseif state == "battle" then
    local bt = g.battle
    G.text("처치 " .. bt.killed .. " / " .. bt.total .. "   ·   돌파 " .. bt.leaked, G.F.body, C.fg, FX, y + 14)
    button("속도 x" .. g.speed, FX + CELL * B.FIELD_COLS - 200, y, 200, 52, function() g.speed = g.speed == 1 and 2 or (g.speed == 2 and 4 or 1) end, C.panel2)
    G.text("속도 x" .. g.speed, G.F.big, C.fg, FX + CELL * B.FIELD_COLS - 200, y + 14, 200, "center")
  end
end

local function drawBench()
  G.text("대기석", G.F.body, C.mute, BX, BY - 26)
  for i = 1, BENCH_N do
    local x, y, w, h = benchRect(i)
    G.rect(C.panel, x, y, w, h, 8)
    G.outline(C.line, x, y, w, h, 8)
    local u = g.bench[i]
    if u and not (drag and drag.u == u) then G.unit(u, x + w / 2, y + h / 2 + 4, BS) end
  end
  -- 툴팁
  local u = drag and drag.u or unitAtMouse()
  local ty = BY + BS + 12
  if u and state == "prep" then
    local st = B.unitStats(g, u)
    local def = D.UNITS[u.type]
    G.text(def.name .. " " .. string.rep("★", u.tier), G.F.body, def.color, BX, ty)
    G.text(string.format("체력 %d · 공격력 %.0f · 공격 간격 %.2f초 · 사거리 %.1f칸%s · 판매 %dG", st.maxhp, st.dmg, st.rate, st.range,
      st.splash > 0 and string.format(" · 폭발 %.1f칸", st.splash) or "", D.SELL[u.tier]), G.F.small, C.mute, BX, ty + 24)
  end
  if drag then G.unit(drag.u, mouse.x, mouse.y, CELL * 0.95) end
end

local function drawToasts()
  local y = 70
  for i = #g.toasts, 1, -1 do
    local t = g.toasts[i]
    local w = G.F.body:getWidth(t.msg) + 32
    G.rect({ 0, 0, 0 }, FX + (CELL * 9 - w) / 2, y, w, 30, 6, 0.75 * math.min(1, t.t * 2))
    G.text(t.msg, G.F.body, { t.col[1], t.col[2], t.col[3], math.min(1, t.t * 2) }, FX, y + 6, CELL * 9, "center")
    y = y + 36
  end
end

local function overlay() G.rect({ 0, 0, 0 }, 0, 0, VW, VH, 0, 0.7) end

local function drawReward()
  overlay()
  local rw = g.reward
  G.text("웨이브 " .. g.wave .. " 방어 성공!", G.F.h1, C.gold, 0, 130, VW, "center")
  G.text(string.format("수입 +%dG   ·   이자 +%dG   ·   돌파 %d", rw.income, rw.interest, rw.leaked), G.F.body, C.fg, 0, 184, VW, "center")
  G.text("코어를 하나 고르세요", G.F.big, C.mute, 0, 230, VW, "center")
  local cw, ch, gap = 300, 220, 30
  local x0 = (VW - (cw * 3 + gap * 2)) / 2
  for i, core in ipairs(rw.choices) do
    local x, y = x0 + (i - 1) * (cw + gap), 290
    local hov = inRect(mouse.x, mouse.y, x, y, cw, ch)
    G.rect(hov and C.panel2 or C.panel, x, y, cw, ch, 12)
    G.outline(hov and C.gold or C.line, x, y, cw, ch, 12)
    G.color(C.gold); G.star(x + cw / 2, y + 56, 28)
    G.text(core.name, G.F.big, C.fg, x, y + 100, cw, "center")
    G.text(core.desc, G.F.body, C.mute, x + 20, y + 140, cw - 40, "center")
    if g.cores[core.id] then G.text("보유 " .. g.cores[core.id], G.F.small, C.gold, x, y + ch - 28, cw, "center") end
    hits[#hits + 1] = { x = x, y = y, w = cw, h = ch, fn = function() pickCore(core) end }
  end
end

local function drawTitle()
  G.text("SPIN KEEP", G.F.title, C.gold, 0, 150, VW, "center")
  G.text("스핀 킵 — 슬롯을 돌려 군대를 모으고 성벽을 지켜라", G.F.big, C.fg, 0, 240, VW, "center")
  local lines = {
    "1. 스핀: 같은 유닛 심볼 3개 이상이면 소환, 한 줄 3개면 ★★ 유닛 소환",
    "2. 코인은 골드, 해골은 다음 웨이브를 강하게 만듭니다 (해골 한 줄 = 정예 등장)",
    "3. 대기석 유닛을 전장 왼쪽 파란 칸에 끌어다 배치 (배치 한도 있음) — 같은 유닛 3개는 자동 합성",
    "4. 전투는 자동! 웨이브를 막을 때마다 코어를 골라 확률과 능력을 바꾸세요",
  }
  for i, l in ipairs(lines) do G.text(l, G.F.body, C.mute, 0, 310 + i * 30, VW, "center") end
  local a = 0.6 + 0.4 * math.sin(love.timer.getTime() * 3)
  G.text("클릭하거나 Space를 눌러 시작", G.F.big, { C.fg[1], C.fg[2], C.fg[3], a }, 0, 520, VW, "center")
  if best > 0 then G.text("최고 기록: 웨이브 " .. best, G.F.body, C.gold, 0, 570, VW, "center") end
end

local function drawOver()
  overlay()
  G.text("성벽이 무너졌습니다", G.F.h1, C.red, 0, 220, VW, "center")
  G.text("버틴 웨이브: " .. (g.wave - 1) .. "   ·   최고 기록: " .. best, G.F.big, C.fg, 0, 290, VW, "center")
  button("다시 시작", VW / 2 - 120, 380, 240, 60, newGame)
end

---------------------------------------------------------------- LÖVE 콜백
function love.load()
  love.graphics.setBackgroundColor(C.bg)
  G.loadFonts()
  loadBest()
end

local function updateScale()
  local w, h = love.graphics.getDimensions()
  scale = math.min(w / VW, h / VH)
  ox, oy = (w - VW * scale) / 2, (h - VH * scale) / 2
end
local function toVirtual(x, y) return (x - ox) / scale, (y - oy) / scale end

function love.update(dt)
  dt = math.min(dt, 1 / 20)
  updateScale()
  mouse.x, mouse.y = toVirtual(love.mouse.getPosition())
  if not g then return end
  for i = #g.toasts, 1, -1 do g.toasts[i].t = g.toasts[i].t - dt; if g.toasts[i].t <= 0 then table.remove(g.toasts, i) end end
  if g.lineFlash then g.lineFlash.t = g.lineFlash.t - dt end
  if spin then
    spin.t = spin.t + dt
    spin.swap = spin.swap - dt
    if spin.swap <= 0 then spin.swap = 0.06; spin.disp = S.newGrid(g.weights) end
    if spin.t >= spin.stops[3] + 0.08 then finishSpin() end
  end
  if state == "battle" then
    for _ = 1, g.speed do
      local r = B.update(g, dt)
      if r == "win" then winWave(); break elseif r == "lose" then gameOver(); break end
    end
  end
end

function love.draw()
  hits = {}
  love.graphics.push()
  love.graphics.translate(ox, oy)
  love.graphics.scale(scale)
  if state == "title" then drawTitle()
  else
    drawTop(); drawSlot(); drawField(); drawControls(); drawBench(); drawToasts()
    if state == "reward" then drawReward() elseif state == "over" then drawOver() end
  end
  love.graphics.pop()
end

local function pickUp(x, y)
  for i = 1, BENCH_N do
    if g.bench[i] and inRect(x, y, benchRect(i)) then return { u = g.bench[i], where = "bench", a = i } end
  end
  for r = 1, 3 do for c = 1, B.DEPLOY_COLS do
    if g.board[r][c] and inRect(x, y, cellRect(r, c)) then return { u = g.board[r][c], where = "board", a = r, b = c } end
  end end
end

function love.mousepressed(px, py, b)
  local x, y = toVirtual(px, py)
  if state == "title" then newGame(); return end
  if b == 1 then
    for i = #hits, 1, -1 do local h = hits[i]; if inRect(x, y, h.x, h.y, h.w, h.h) then h.fn(); return end end
    if state == "prep" then drag = pickUp(x, y) end
  elseif b == 2 and state == "prep" then
    local p = pickUp(x, y)
    if p then sell(p.where, p.a, p.b) end
  end
end

function love.mousereleased(px, py, b)
  if b ~= 1 or not drag then return end
  local x, y = toVirtual(px, py)
  local d = drag; drag = nil
  local target
  for i = 1, BENCH_N do if inRect(x, y, benchRect(i)) then target = { where = "bench", a = i } end end
  for r = 1, 3 do for c = 1, B.DEPLOY_COLS do if inRect(x, y, cellRect(r, c)) then target = { where = "board", a = r, b = c } end end end
  if not target then return end
  local function get(t) if t.where == "bench" then return g.bench[t.a] end return g.board[t.a][t.b] end
  local function set(t, u) if t.where == "bench" then g.bench[t.a] = u else g.board[t.a][t.b] = u end end
  local other = get(target)
  if d.where == "bench" and target.where == "board" and not other and boardCount() >= boardCap() then
    toast("전장 배치 한도 " .. boardCap() .. "명 — 웨이브 2개마다 1명씩 늘어납니다", C.red); return
  end
  set(target, d.u); set(d, other)
  merge()
end

function love.keypressed(k)
  if k == "escape" then love.event.quit() end
  if state == "title" and (k == "space" or k == "return") then newGame(); return end
  if state == "prep" then
    if k == "space" then trySpin() elseif k == "return" or k == "kpenter" then startBattle() end
  elseif state == "battle" and k == "f" then g.speed = g.speed == 1 and 2 or (g.speed == 2 and 4 or 1)
  elseif state == "reward" then
    local n = tonumber(k); if n and g.reward.choices[n] then pickCore(g.reward.choices[n]) end
  elseif state == "over" and (k == "space" or k == "return") then newGame() end
end
