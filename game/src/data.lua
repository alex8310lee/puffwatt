-- 게임 밸런스 데이터: 유닛 · 적 · 슬롯 심볼 · 코어(유물)
local D = {}

D.UNITS = {
  guard  = { name = "방패병", color = { 0.36, 0.56, 0.86 }, hp = 130, dmg = 9,  rate = 0.9, range = 1.0, kind = "melee" },
  archer = { name = "궁수",   color = { 0.42, 0.74, 0.40 }, hp = 55,  dmg = 9,  rate = 0.8, range = 5.0, kind = "ranged" },
  mage   = { name = "마법사", color = { 0.68, 0.46, 0.88 }, hp = 45,  dmg = 11, rate = 1.4, range = 4.0, kind = "splash", splash = 0.9 },
}
D.UNIT_ORDER = { "guard", "archer", "mage" }
D.TIER_MULT = { 1, 1.9, 3.6 }
D.SELL = { 1, 3, 8 }

D.ENEMIES = {
  grunt  = { name = "졸개",   hp = 40,  speed = 0.55, dmg = 8,  rate = 1.0, base = 1, r = 14, color = { 0.80, 0.36, 0.30 } },
  runner = { name = "질주병", hp = 22,  speed = 1.15, dmg = 5,  rate = 0.7, base = 1, r = 11, color = { 0.92, 0.62, 0.26 } },
  brute  = { name = "거한",   hp = 120, speed = 0.30, dmg = 18, rate = 1.4, base = 2, r = 19, color = { 0.58, 0.24, 0.24 } },
  boss   = { name = "심판자", hp = 650, speed = 0.24, dmg = 35, rate = 1.6, base = 5, r = 30, color = { 0.45, 0.12, 0.20 } },
}

D.SYMBOLS = { "guard", "archer", "mage", "coin", "skull", "wild" }
D.BASE_WEIGHTS = { guard = 3, archer = 3, mage = 2, coin = 2, skull = 2, wild = 0 }
D.SYMBOL_NAME = { guard = "방패병", archer = "궁수", mage = "마법사", coin = "코인", skull = "해골", wild = "와일드" }

-- 3x3 판의 8개 라인 (가로3 · 세로3 · 대각2)
D.LINES = {
  { { 1, 1 }, { 1, 2 }, { 1, 3 } }, { { 2, 1 }, { 2, 2 }, { 2, 3 } }, { { 3, 1 }, { 3, 2 }, { 3, 3 } },
  { { 1, 1 }, { 2, 1 }, { 3, 1 } }, { { 1, 2 }, { 2, 2 }, { 3, 2 } }, { { 1, 3 }, { 2, 3 }, { 3, 3 } },
  { { 1, 1 }, { 2, 2 }, { 3, 3 } }, { { 1, 3 }, { 2, 2 }, { 3, 1 } },
}

D.CORES = {
  { id = "steel",   name = "강철 코어",   desc = "방패병 심볼 확률 증가",          apply = function(g) g.weights.guard = g.weights.guard + 2 end },
  { id = "feather", name = "깃털 코어",   desc = "궁수 심볼 확률 증가",            apply = function(g) g.weights.archer = g.weights.archer + 2 end },
  { id = "arcane",  name = "비전 코어",   desc = "마법사 심볼 확률 증가",          apply = function(g) g.weights.mage = g.weights.mage + 2 end },
  { id = "gold",    name = "황금 코어",   desc = "코인 1개당 골드 +1",             apply = function(g) g.mods.coinBonus = g.mods.coinBonus + 1 end },
  { id = "purify",  name = "정화 코어",   desc = "해골 심볼 확률 감소",            apply = function(g) g.weights.skull = math.max(0, g.weights.skull - 1) end },
  { id = "lever",   name = "여분 레버",   desc = "라운드마다 무료 스핀 +1",         apply = function(g) g.mods.freeSpins = g.mods.freeSpins + 1 end },
  { id = "wild",    name = "와일드 코어", desc = "모든 유닛으로 쳐주는 와일드 심볼 추가", apply = function(g) g.weights.wild = g.weights.wild + 1 end },
  { id = "wall",    name = "성벽 보수",   desc = "성벽 최대 체력 +5, 즉시 회복 +5", apply = function(g) g.baseMax = g.baseMax + 5; g.baseHp = math.min(g.baseMax, g.baseHp + 5) end },
  { id = "drum",    name = "전쟁의 북",   desc = "모든 유닛 공격 속도 +15%",        apply = function(g) g.mods.atkSpeed = g.mods.atkSpeed * 1.15 end },
  { id = "arrow",   name = "날카로운 화살", desc = "궁수 공격력 +30%",              apply = function(g) g.mods.archerDmg = g.mods.archerDmg * 1.3 end },
  { id = "armor",   name = "두꺼운 갑옷", desc = "방패병 체력 +40%",                apply = function(g) g.mods.guardHp = g.mods.guardHp * 1.4 end },
  { id = "chain",   name = "연쇄 마법",   desc = "마법사 폭발 범위 +40%",           apply = function(g) g.mods.mageSplash = g.mods.mageSplash * 1.4 end },
  { id = "bank",    name = "이자 코어",   desc = "이자 상한 +2 (골드 5당 1)",        apply = function(g) g.mods.interestCap = g.mods.interestCap + 2 end },
  { id = "banner",  name = "지휘 깃발",   desc = "전장 배치 한도 +1",               apply = function(g) g.mods.capBonus = (g.mods.capBonus or 0) + 1 end },
  { id = "luck",    name = "행운 레버",   desc = "추가 스핀 비용 -1",               apply = function(g) g.mods.spinCostDown = g.mods.spinCostDown + 1 end },
}

return D
