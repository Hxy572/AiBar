-- AIbar Probe：只做检测，不改任何东西
-- 命令：/aip arrow | /aip np | /aip frame 名字 | /aip help

local P = {}
_G.AIbarProbe = P

local function out(s)
  if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("|cff7CECFFProbe|r " .. tostring(s)) end
end

local function fname(f)
  if type(f) ~= "table" or not f.GetName then return "?" end
  local ok, n = pcall(f.GetName, f)
  if ok and type(n) == "string" then return n end
  return "(无名)"
end

-- 收集一个框体自身、子框体、各区域的箭头信息
local function collect(fr, depth, maxDepth, seen, rows, limit)
  if not fr or #rows >= limit or seen[fr] then return end
  seen[fr] = true
  local nm = fname(fr)
  if string.find(string.lower(nm), "arrow", 1, true) then
    local w, h, ok1, ok2
    if fr.GetWidth then ok1, w = pcall(fr.GetWidth, fr) end
    if fr.GetHeight then ok2, h = pcall(fr.GetHeight, fr) end
    rows[#rows + 1] = string.format("[框体] %s  %sx%s", nm,
      tostring(ok1 and w or "?"), tostring(ok2 and h or "?"))
  end
  if fr.GetRegions then
    local ok, regs = pcall(fr.GetRegions, fr)
    if ok and regs then
      local i
      for i = 1, 40 do
        local r = select(i, fr:GetRegions())
        if not r then break end
        local tex
        if r.GetTexture then
          local okt, t = pcall(r.GetTexture, r)
          if okt then tex = t end
        end
        if type(tex) == "string" and string.find(string.lower(tex), "arrow", 1, true) then
          local w = r.GetWidth and select(2, pcall(r.GetWidth, r)) or "?"
          local h = r.GetHeight and select(2, pcall(r.GetHeight, r)) or "?"
          rows[#rows + 1] = string.format("[贴图] %s  %sx%s  %s", nm, tostring(w), tostring(h), tex)
          if #rows >= limit then return end
        end
      end
    end
  end
  if depth < maxDepth and fr.GetChildren then
    local kids = { fr:GetChildren() }
    local i
    for i = 1, math.min(#kids, 40) do
      collect(kids[i], depth + 1, maxDepth, seen, rows, limit)
      if #rows >= limit then return end
    end
  end
end

function P.Arrow()
  local roots = { "Minimap", "MinimapCluster", "WorldMapFrame", "WorldMapDetailFrame" }
  local rows, seen = {}, {}
  local i
  for i = 1, #roots do
    local fr = _G[roots[i]]
    if fr then collect(fr, 0, 3, seen, rows, 30) end
  end
  out("箭头检测：找到 " .. #rows .. " 处")
  for i = 1, #rows do out(rows[i]) end
  if #rows == 0 then
    out("没有找到含 arrow 的贴图/框体，可能是引擎直接绘制")
  end
end

function P.Np()
  local list = { "nameplateShowEnemies", "nameplateShowAll", "nameplateShowEnemyCombat",
                 "showEnemyNameplates", "nameplateShowFriends" }
  local i
  for i = 1, #list do
    local ok, v = pcall(GetCVar, list[i])
    out(list[i] .. " = " .. tostring(ok and v or "无此变量"))
  end
end

function P.Frame(name)
  local fr = _G[name or ""]
  if not fr then out("找不到框体：" .. tostring(name)); return end
  out("框体 " .. name)
  if fr.GetFrameStrata then out("strata = " .. tostring(fr:GetFrameStrata())) end
  if fr.GetFrameLevel then out("level = " .. tostring(fr:GetFrameLevel())) end
  if fr.IsShown then out("shown = " .. tostring(fr:IsShown())) end
  if fr.GetWidth and fr.GetHeight then
    out("size = " .. tostring(fr:GetWidth()) .. " x " .. tostring(fr:GetHeight()))
  end
  if fr.GetParent then out("parent = " .. fname(fr:GetParent())) end
  if fr.GetNumPoints then
    local n = fr:GetNumPoints() or 0
    local i
    for i = 1, n do
      local p, rl, rp, x, y = fr:GetPoint(i)
      out(string.format("point%d: %s -> %s%s  %s,%s", i, tostring(p), fname(rl),
        tostring(rp), tostring(x), tostring(y)))
    end
  end
end

function P.SortDbg()
  local A = _G.AIbar
  if not A then out("AiBar 未加载"); return end
  out("整理统计：" .. tostring(A.sortDbg) ..
      " moves=" .. tostring(A.sortMoves) ..
      " skips=" .. tostring(A.sortSkips) ..
      " running=" .. tostring(A.bagSort ~= nil))
end

function P.Bags()
  local DB = _G.AIbarDB
  if type(DB) ~= "table" then out("没有存档"); return end
  local list = { "背包1", "背包2", "背包3", "背包4", "背包5" }
  local skip = DB.sortSkipBags or {}
  local i
  for i = 1, 5 do
    out(list[i] .. " 整理：" .. (skip[i - 1] and "关" or "开"))
  end
  out("排序方式：" .. tostring(DB.sortMode or "type") ..
      "  保留格：" .. tostring(DB.sortKeepSlots or 1) ..
      "  确认：" .. (DB.sortConfirm ~= false and "开" or "关") ..
      "  跟随背包：" .. (DB.bagSortFollow and "开" or "关"))
end

function P.Help()
  out("—— 检测命令 ——")
  out("/aip arrow　　找小地图/世界地图里的箭头对象")
  out("/aip np　　　 姓名版相关 CVar 当前值")
  out("/aip frame 名字　查框体的层级/尺寸/锚点")
  out("/aip sortdbg　 背包整理统计")
  out("/aip bags　　　 各背包整理开关与整理设置")
  out("—— 主插件命令 ——")
  out("/ab　　　　　 打开配置面板")
  out("/abc skin | move | pc | chatbar | lock")
  out("/abc lang zh|en|auto　界面语言")
  out("/abc sort　整理背包")
  out("/abc bag N　第 N 个背包是否参与整理")
  out("/abc keep N　保留前 N 格不整理")
  out("/abc bags　查看各背包整理开关")
  out("/abc sortdbg　整理统计")
  out("/abc rt　恢复默认设置（清空存档）")
  out("/abc np　姓名版 CVar")
end

SLASH_AIBARPROBE1 = "/aip"
SlashCmdList["AIBARPROBE"] = function(msg)
  msg = string.lower(msg or "")
  msg = string.gsub(msg, "^%s*(.-)%s*$", "%1")
  if msg == "" or msg == "help" then P.Help()
  elseif msg == "arrow" then P.Arrow()
  elseif msg == "np" then P.Np()
  elseif msg == "sortdbg" then P.SortDbg()
  elseif msg == "bags" then P.Bags()
  elseif string.sub(msg, 1, 6) == "frame " then P.Frame(string.sub(msg, 7))
  else P.Help() end
end

out("已加载，输入 /aip help 查看命令")
