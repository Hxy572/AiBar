-- 资源条排版：平砍行删掉后不占位、不留空、顺序不丢
local okCount, failCount = 0, 0
local function check(c, n)
  if c then okCount = okCount + 1; print("  ok   " .. n)
  else failCount = failCount + 1; print("  FAIL " .. n) end
end
local W = dofile("/root/workspace/aibar/stub.lua")
_G.UnitClass = function() return "战士", "WARRIOR" end
assert(loadfile("/root/workspace/aibar/AIbar.lua"))()
local U = _G.AIbar
local DB = _G.AIbarDB
W:event("PLAYER_LOGIN")
for i = 1, 6 do W:tick(0.1) end
local resF = _G.AIbarRes

-- 老存档里混着平砍行
DB.resOrder = { "power", "swing", "self", "swing2", "target", "swing3", "pet", "shard" }
DB.resH = { power = 12, swing = 10, swing2 = 10, swing3 = 10, self = 12, target = 12, pet = 12, shard = 12 }
DB.resPower, DB.resSelf, DB.resTarget = true, true, true
DB.resPet, DB.resShard, DB.resCombo = false, false, false
W.target = true
U.LayoutRes()

-- 1) 平砍行被丢掉，其余顺序不变
local joined = table.concat(DB.resOrder, ",")
check(not string.find(joined, "swing", 1, true), "存档里的平砍行被清掉")
check(joined == "power,self,target,pet,shard,combo", "保留原有顺序并补全缺行")
check(DB.resH.swing == nil and DB.resH.swing2 == nil, "平砍行高被清掉")
check(not U.swBars and not U.wpn, "平砍计时对象已不存在")

-- 2) 高度贴合可见行：3 行 = 4 + 3*(12+4)
check(resF:GetHeight() == 56, "三行时资源条高度=56")

-- 3) 目标消失不占位也不留空：2 行 = 4 + 2*16 = 36
W.target = false
U.LayoutRes()
check(resF:GetHeight() == 40, "目标消失后高度收紧到 40")

-- 4) 行高变化后仍然首尾留 4、行间留 4
DB.resH.power = 20
U.LayoutRes()
check(resF:GetHeight() == 48, "改行高后总高度跟着变")

-- 5) 全部关掉时只剩最小高度
DB.resPower, DB.resSelf = false, false
U.LayoutRes()
check(resF:GetHeight() == 24, "没有可见行时保持最小高度")

print(string.format("通过 %d 项，失败 %d 项", okCount, failCount))
os.exit(failCount == 0 and 0 or 1)
