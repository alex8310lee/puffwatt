-- 폰트 로딩 · 기본 도형 · 심볼/유닛/적 그리기
local D = require("src.data")
local G = {}

G.C = {
  bg = { 0.075, 0.078, 0.094 }, panel = { 0.12, 0.125, 0.15 }, panel2 = { 0.16, 0.165, 0.2 },
  line = { 1, 1, 1, 0.09 }, fg = { 0.95, 0.94, 0.91 }, mute = { 0.58, 0.58, 0.62 },
  gold = { 0.96, 0.78, 0.30 }, red = { 0.88, 0.34, 0.30 }, green = { 0.45, 0.80, 0.45 },
  field = { 0.105, 0.13, 0.115 }, deploy = { 0.16, 0.22, 0.30 },
}
G.F = {}

local function readFile(path)
  local f = io.open(path, "rb"); if not f then return nil end
  local d = f:read("*a"); f:close(); return d
end

function G.loadFonts()
  local data
  for _, p in ipairs({ "assets/font.ttf", "assets/font.otf" }) do
    if love.filesystem.getInfo(p) then data = love.filesystem.newFileData(p); break end
  end
  if not data then
    local windir, home = os.getenv("WINDIR") or "C:\\Windows", os.getenv("HOME") or ""
    for _, p in ipairs({
      windir .. "\\Fonts\\malgunbd.ttf", windir .. "\\Fonts\\malgun.ttf",
      "/System/Library/Fonts/AppleSDGothicNeo.ttc", "/System/Library/Fonts/Supplemental/AppleGothic.ttf",
      "/Library/Fonts/NanumGothicBold.ttf", home .. "/Library/Fonts/NanumGothicBold.ttf",
      "/usr/share/fonts/truetype/nanum/NanumGothicBold.ttf", "/usr/share/fonts/truetype/nanum/NanumGothic.ttf",
      "/usr/share/fonts/opentype/noto/NotoSansCJK-Bold.ttc", "/usr/share/fonts/opentype/noto/NotoSansCJK-Regular.ttc",
      "/usr/share/fonts/noto-cjk/NotoSansCJK-Regular.ttc", "/usr/share/fonts/truetype/wqy/wqy-zenhei.ttc",
    }) do
      local raw = readFile(p)
      if raw then
        local ok, fd = pcall(love.filesystem.newFileData, raw, p:match("[^/\\]+$"))
        if ok and pcall(love.graphics.newFont, fd, 12) then data = fd; break end
      end
    end
  end
  local function mk(s) return data and love.graphics.newFont(data, s) or love.graphics.newFont(s) end
  G.F.tiny, G.F.small, G.F.body, G.F.big, G.F.h1, G.F.title = mk(11), mk(13), mk(16), mk(22), mk(34), mk(64)
end

function G.color(c, a) love.graphics.setColor(c[1], c[2], c[3], a or c[4] or 1) end
function G.text(s, font, c, x, y, w, align)
  love.graphics.setFont(font); G.color(c or G.C.fg)
  if w then love.graphics.printf(s, x, y, w, align or "left") else love.graphics.print(s, x, y) end
end
function G.rect(c, x, y, w, h, r, a) G.color(c, a); love.graphics.rectangle("fill", x, y, w, h, r or 6) end
function G.outline(c, x, y, w, h, r, a) G.color(c, a); love.graphics.rectangle("line", x + 0.5, y + 0.5, w - 1, h - 1, r or 6) end

function G.star(cx, cy, r, mode)
  local pts = {}
  for i = 0, 9 do
    local a = -math.pi / 2 + i * math.pi / 5
    local rr = (i % 2 == 0) and r or r * 0.45
    pts[#pts + 1] = cx + math.cos(a) * rr; pts[#pts + 1] = cy + math.sin(a) * rr
  end
  love.graphics.polygon(mode or "fill", pts)
end

-- 슬롯 심볼 (s = 칸 크기)
function G.symbol(id, cx, cy, s, alpha)
  alpha = alpha or 1
  local lg = love.graphics
  local k = s / 100
  lg.setLineWidth(3 * k)
  if id == "guard" then
    G.color(D.UNITS.guard.color, alpha)
    lg.polygon("fill", cx - 26 * k, cy - 28 * k, cx + 26 * k, cy - 28 * k, cx + 26 * k, cy + 2 * k, cx, cy + 32 * k, cx - 26 * k, cy + 2 * k)
    G.color({ 1, 1, 1 }, 0.35 * alpha); lg.rectangle("fill", cx - 3 * k, cy - 22 * k, 6 * k, 40 * k)
  elseif id == "archer" then
    G.color(D.UNITS.archer.color, alpha)
    lg.arc("line", "open", cx - 12 * k, cy, 30 * k, -1.2, 1.2)
    lg.line(cx - 12 * k + math.cos(-1.2) * 30 * k, cy + math.sin(-1.2) * 30 * k, cx - 12 * k + math.cos(1.2) * 30 * k, cy + math.sin(1.2) * 30 * k)
    lg.line(cx - 22 * k, cy, cx + 28 * k, cy)
    lg.polygon("fill", cx + 30 * k, cy, cx + 20 * k, cy - 7 * k, cx + 20 * k, cy + 7 * k)
  elseif id == "mage" then
    G.color(D.UNITS.mage.color, alpha)
    lg.polygon("fill", cx, cy - 32 * k, cx + 22 * k, cy, cx, cy + 32 * k, cx - 22 * k, cy)
    G.color({ 1, 1, 1 }, 0.5 * alpha); lg.polygon("fill", cx, cy - 14 * k, cx + 9 * k, cy, cx, cy + 14 * k, cx - 9 * k, cy)
  elseif id == "coin" then
    G.color(G.C.gold, alpha); lg.circle("fill", cx, cy, 27 * k)
    G.color({ 0.75, 0.55, 0.15 }, alpha); lg.circle("line", cx, cy, 19 * k)
    G.text("G", G.F.big, { 0.55, 0.38, 0.08, alpha }, cx - 20 * k, cy - G.F.big:getHeight() / 2, 40 * k, "center")
  elseif id == "skull" then
    G.color({ 0.82, 0.80, 0.76 }, alpha); lg.circle("fill", cx, cy - 4 * k, 26 * k)
    lg.rectangle("fill", cx - 14 * k, cy + 12 * k, 28 * k, 16 * k, 3 * k)
    G.color(G.C.bg, alpha); lg.circle("fill", cx - 10 * k, cy - 6 * k, 7 * k); lg.circle("fill", cx + 10 * k, cy - 6 * k, 7 * k)
    for i = -1, 1 do lg.rectangle("fill", cx + i * 8 * k - 1.5 * k, cy + 16 * k, 3 * k, 12 * k) end
  elseif id == "wild" then
    local t = love.timer.getTime()
    G.color({ 0.5 + 0.5 * math.sin(t * 3), 0.5 + 0.5 * math.sin(t * 3 + 2), 0.5 + 0.5 * math.sin(t * 3 + 4) }, alpha)
    G.star(cx, cy, 32 * k)
  end
  lg.setLineWidth(1)
end

function G.tierStars(tier, cx, y, size)
  G.color(G.C.gold)
  local gap = size * 2.2
  for i = 1, tier do G.star(cx + (i - (tier + 1) / 2) * gap, y, size) end
end

function G.hpBar(x, y, w, ratio, col)
  G.rect({ 0, 0, 0 }, x, y, w, 5, 2, 0.6)
  G.rect(col or G.C.green, x, y, w * math.max(0, math.min(1, ratio)), 5, 2)
end

-- 유닛 토큰 (보드 · 대기석 공용)
function G.unit(u, cx, cy, size, hpRatio, flash)
  local def = D.UNITS[u.type]
  local lg = love.graphics
  local r = size * (0.30 + 0.04 * u.tier)
  G.color({ 0, 0, 0 }, 0.35); lg.ellipse("fill", cx, cy + r * 0.95, r * 0.9, r * 0.3)
  G.color(flash and flash > 0 and { 1, 1, 1 } or def.color); lg.circle("fill", cx, cy, r)
  G.color({ 1, 1, 1 }, 0.18); lg.circle("fill", cx - r * 0.3, cy - r * 0.3, r * 0.45)
  G.symbol(u.type, cx, cy, size * 0.62, 1)
  G.color({ 0, 0, 0 }, 0.4); lg.setLineWidth(2); lg.circle("line", cx, cy, r); lg.setLineWidth(1)
  G.tierStars(u.tier, cx, cy - r - 7, 5)
  if hpRatio then G.hpBar(cx - r, cy + r + 4, r * 2, hpRatio) end
end

function G.enemy(e, cx, cy, cell)
  local lg = love.graphics
  local r = e.def.r * cell / 96
  local bob = math.sin(e.wob) * 2
  G.color({ 0, 0, 0 }, 0.35); lg.ellipse("fill", cx, cy + r * 0.95, r * 0.9, r * 0.3)
  G.color(e.flash > 0 and { 1, 1, 1 } or e.def.color)
  if e.type == "runner" then lg.polygon("fill", cx - r, cy + bob, cx + r, cy - r + bob, cx + r, cy + r + bob)
  elseif e.type == "brute" then lg.rectangle("fill", cx - r, cy - r + bob, r * 2, r * 2, 5)
  else lg.circle("fill", cx, cy + bob, r) end
  G.color({ 1, 0.9, 0.6 }); lg.circle("fill", cx - r * 0.35, cy - r * 0.15 + bob, r * 0.16); lg.circle("fill", cx - r * 0.35 + r * 0.35, cy - r * 0.15 + bob, r * 0.16)
  if e.type == "boss" then
    G.color(G.C.gold)
    lg.polygon("fill", cx - r * 0.7, cy - r * 0.8, cx - r * 0.7, cy - r * 1.4, cx - r * 0.35, cy - r * 1.05, cx, cy - r * 1.5, cx + r * 0.35, cy - r * 1.05, cx + r * 0.7, cy - r * 1.4, cx + r * 0.7, cy - r * 0.8)
  end
  G.hpBar(cx - r, cy - r - 10, r * 2, e.hp / e.maxhp, G.C.red)
end

return G
