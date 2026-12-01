-- AIbar 7.0 核心：自绘按钮（黑铁圆角边框）
AIbar = AIbar or {}
local U = AIbar

-- 同一个插件被装了两份（比如 AIbar 和 AIbar (1)）时，第二份直接退出：
-- 否则两个面板会叠在一起，出现按钮重复、中英文混排。
if U.__loaded then
  U.__dup = true
  return
end
U.__loaded = true

AIbarDB = AIbarDB or {}
-- 角色级存档：有些客户端只认 SavedVariablesPerCharacter（toc 里已声明），
-- 账号级 AIbarDB 不落盘时靠它兜底。
AIbarDBC = AIbarDBC or {}
local DB = AIbarDB
local D = { cols = 6, icon = 72, gap = 8, skin = false,
            move = false, rlButton = true, cfgBtn = true, markOn = true, sortBtn = true, sortConfirm = true, bagSortFollow = false, sortStartBag = 0, sortHearthFirst = true, hideEmpty = false, hideMacroName = false, bar2 = false, bar3 = false, bar4 = false, curBar = 1,
            classBar = true, classScale = 1,
            jumpOn = true, targetOn = true, auxOn = true, funcBtn = true, utilScale = 1, jumpScale = 1, targetScale = 1, chatBar = true, chatX = 0, chatY = 0, skillLock = false, lang = "auto", targetClass = true, tcX = 0, tcY = 0, tcSize = 26, resTxt = {}, castOn = true, castScale = 1, castW = 240, castH = 18, castReverse = false, castTW = 240, castTH = 18, castTScale = 1, castTReverse = false, modBar = true, modCast = true, modRes = true, modUtil = true,
            resOn = true, resScale = 1, resWidth = 200, resBg = true, resCombatOnly = false, resAlpha = 1, 
            resOrder = { "power", "combo", "self", "target", "pet", "shard" },
            resH = { power = 12, swing = 10, swing2 = 10, swing3 = 10, combo = 14, self = 11, target = 11, pet = 11, shard = 14 },
            resPower = true, resCombo = true, resSelf = true, resTarget = true, resSwing = true, 
            resPet = true, resShard = true }
for k, v in pairs(D) do if DB[k] == nil then DB[k] = v end end
-- 职业标尺寸范围：默认 26 往下 2 级、往上 5 级（22~36），老存档（比如 44）拉回范围
do
  local v = tonumber(DB.tcSize)
  -- 超出范围（老存档 44）直接回默认 26，而不是贴到上限
  if not v or v < 22 or v > 36 then v = 26 end
  DB.tcSize = v
  -- 职业标位置回默认（目标头像右上角），老存档只做一次
  if (DB.tcPosVer or 0) < 1 then
    DB.tcPosVer = 1
    DB.tcX, DB.tcY = 0, 0
  end
end
-- 碎片那行默认就有数字（和以前行为一致）
if type(DB.resTxt) ~= "table" then DB.resTxt = {} end
if DB.resTxt.shard == nil then DB.resTxt.shard = true end

local KEYS = { "cols", "icon", "gap", "skin", "move", "sortBtn", "sortConfirm", "bagSortFollow", "sortSkipBags", "sortStartBag", "sortHearthFirst", "bagSortAnchor", "hideEmpty", "hideMacroName", "bar2", "bar3", "bar4", "curBar", "bars", "bar2Anchor", "bar3Anchor", "bar4Anchor",
               "npInit", "rlButton", "cfgBtn", "sortBtn", "anchor", "rlAnchor", "bagSortAnchor", "cfgAnchor",
               "cfgScale", "classBar", "classScale", "classAnchor",
               "jumpOn", "targetOn", "auxOn", "funcBtn", "utilScale", "jumpScale", "targetScale", "chatBar", "chatX", "chatY", "chatAnchor", "chatHide", "skillLock", "lang", "targetClass", "tcX", "tcY", "tcSize", "resTxt", "jumpAnchor", "targetAnchor", "castOn", "castScale", "castW", "castH", "castReverse", "castTW", "castTH", "castTScale", "castTReverse", "modBar", "modCast", "modRes", "modUtil", "castSelfAnchor", "castTargetAnchor",
               "resOn", "resScale", "resWidth", "resBg", "resCombatOnly", "resAlpha", "resAnchor", "resOrder", "resH",
               "resPower", "resSwing", "resCombo", "resSelf", "resTarget",
               "resPet", "resShard", "nudgeSel", "tuneSel", "finCache", "pcMode", "slotItem", "slotName", "itemNames", "lootAnchor",
               "swSpM", "swSpO", "swSpd", "resSwing2", "resSwing3", "mmMode", "mmPos", "bagSortCfgPos", "showSlotNum",
               "markAnchor", "markOffX", "markOffY", "markScale", "markOn", "barVer", "classVer", "finVer", "seq", "sinkVer", "btnVer", "tcPosVer", "chatScale", "chars" }

-- 平台识别：安卓触屏客户端提供 EVAL_RMB_BTN（长按/右键换算）；电脑端没有。
-- DB.pcMode = "pc" / "touch" 可手动覆盖，nil 表示自动。
-- 主块局部变量已到 200 上限，这里用 U 表上的函数，别用 local function
function U.IsTouchClient()
  local touch = (type(EVAL_RMB_BTN) == "function")
  if DB.pcMode == "pc" then return false end
  if DB.pcMode == "touch" then return true end
  return touch
end
U.TouchMode = U.IsTouchClient()

-- ---------- 多语言（中 / 英 / 俄） ----------
-- 只翻配置面板/选择器这类界面文字；聊天框里的诊断与提示保持中文。
local LOC = {
  en = {
    ["动作条"] = "Action", ["资源条"] = "Power", ["施法条"] = "Cast",
    ["模块"] = "Modules", ["其他"] = "Misc", ["辅助"] = "Utility",
    ["显示"] = "Display", ["布局"] = "Layout", ["编辑"] = "Edit",
    ["基本"] = "Basic",
    ["方向键每次移动 5px"] = "Arrows move 5px", ["方向键每次移动"] = "Arrows move", ["当前："] = "Now: ",
    ["编辑模式"] = "Edit mode", ["点屏幕上的组件选中"] = "tap a part on screen",
    ["解锁移动"] = "Unlock move",
    ["大小"] = "Size",
    ["自己施法条"] = "Own cast bar",
    ["模块开关"] = "Modules", ["目标施法条"] = "Target cast",
    ["组件"] = "Parts",
    ["上"] = "Up", ["下"] = "Down", ["左"] = "Left", ["右"] = "Right",
    ["仅战斗"] = "Combat", ["关闭"] = "Close", ["反转"] = "Reverse",
    ["归零"] = "Reset", ["放大"] = "Bigger",
    ["缩小"] = "Smaller", ["文"] = "Text", ["移动"] = "Move",
    ["背景"] = "Background", ["资源锁定"] = "Lock power",
    ["跳大"] = "Jump+", ["跳小"] = "Jump-", ["跳跃"] = "Jump",
    ["跳"] = "J", ["目"] = "T", ["锁"] = "L",
    ["整条公共"] = "All rows", ["缩放（整条）"] = "Scale (all)", ["高度（每条）"] = "Height (row)",
    ["宽度（整条）"] = "Width (all)", ["透明度（整条）"] = "Alpha (all)",
    ["AiBar 动作条"] = "AiBar Action Bar", ["AiBar 第%d格"] = "AiBar Slot %d",
    ["整理"] = "Sort", ["跟随背包"] = "Follow bag", ["整理设置"] = "Sort settings",
    ["右键"] = "Right-click", ["全部关闭"] = "Turn all off",
    [" 开"] = " on", [" 关"] = " off",
    ["其它"] = "Other", ["参与整理的背包"] = "Bags to sort", ["整理中"] = "Sorting",
    ["整理已停止"] = "Sort stopped", ["整理确认"] = "Confirm sort",
    ["整理背包 0~4："] = "Sort bags 0-4:", ["背包"] = "Bag",
    ["背包编号 0~4"] = "Bag id 0-4", ["：不整理"] = ": skip", ["：参与整理"] = ": include",
    ["第 "] = "No. ",
    ["炉石放最前"] = "Hearth first", ["顺序起点背包"] = "Start bag",
    ["目大"] = "Target+", ["目小"] = "Target-", ["目标"] = "Target",
    ["目标反转"] = "Reverse target", ["锁定"] = "Lock", ["目标已锁定"] = "Target locked", ["已解锁"] = "Unlocked",
    ["锁定技能"] = "Lock", ["预览"] = "Preview",
    ["预览目标"] = "Preview target", ["重置位置"] = "Reset", ["重置"] = "Reset",
    ["重置施法条位置"] = "Reset cast pos",
    ["第1条"] = "Bar 1", ["第2条"] = "Bar 2", ["第3条"] = "Bar 3", ["第4条"] = "Bar 4",
    ["辅助按钮"] = "Utility", ["配置按钮"] = "Config",
    ["聊天按钮"] = "Chat", ["RL 按钮"] = "RL", ["重载"] = "Reload", ["重载按钮"] = "Reload",
    ["平砍"] = "Swing", ["连击点"] = "Combo", ["自己血"] = "Self HP",
    ["目标血"] = "Target HP", ["宠物血"] = "Pet HP", ["碎片"] = "Shards",
    ["技能"] = "Spells", ["宏"] = "Macros", ["物品"] = "Items",
    ["上一页"] = "Prev", ["下一页"] = "Next", ["清空"] = "Clear",
    ["资源大小"] = "Power size", ["资源宽度"] = "Power width",
    ["资源透明度"] = "Power alpha", ["缩放"] = "Scale", ["透明度"] = "Alpha",
    ["宽度"] = "Width", ["高度"] = "Height",
    ["目标宽度"] = "Target width", ["目标高度"] = "Target height",
    ["微调（选对象，再用方向键）"] = "Tune: pick a part, then arrows",
    ["选择一个技能 / 宏 / 物品"] = "Choose a spell / macro / item",
    ["AiBar 配置"] = "AiBar Config",
    ["左右"] = "X", ["上下"] = "Y",
    ["首次安装"] = "Install", ["清"] = "CLR", ["就位"] = "RDY",
    ["倒计时"] = "CD", ["再次确认"] = "Again", ["确认"] = "Confirm",
    ["聊天按钮开关"] = "Chat buttons", ["设"] = "Cfg",
    ["说"] = "S", ["喊"] = "Y", ["会"] = "G", ["队"] = "P", ["团"] = "R",
    ["骰"] = "ROLL",
    ["客户端没有提供宏列表，直接用技能即可"] = "No macro list available; use a skill directly.",
    ["跳"] = "J", ["目"] = "T", ["锁"] = "L", ["自己条"] = "Self", ["目标条"] = "Target",
    ["聊天"] = "Chat", ["跳按钮"] = "Jump button", ["目标按钮"] = "Target button",
    ["用方向键移动"] = "arrow keys to move",
    ["语言"] = "Language", ["自动"] = "Auto",
    ["每行数量"] = "Columns", ["每行几个"] = "Columns", ["格子数量"] = "Slots",
    ["图标尺寸"] = "Icon size", ["格子间距"] = "Grid gap",
    ["隐藏空位"] = "Hide empty", ["隐藏宏名"] = "Hide macro",
    ["说明"] = "Help", ["上一页"] = "Prev", ["下一页"] = "Next", ["简洁"] = "Compact", ["快捷键"] = "Hotkey",
    ["左键：打开菜单选 Shift / Ctrl / Alt / 右键"] = "Left click: pick Shift / Ctrl / Alt / Right-click", ["常开"] = "Always", ["打开"] = "On", ["关闭选择"] = "Cancel",
    ["隐藏"] = "Hide", ["显示"] = "Show",
    ["职业标"] = "Class mark", ["标记"] = "Marks",
    ["聊天栏"] = "Chat bar", ["标记栏"] = "Marks bar",
    ["启用"] = "Enable", ["文字高度"] = "Text height",
    ["团队"] = "Group", ["就位"] = "RDY", ["倒计时"] = "CD",
    ["清"] = "CLR",
    ["语言已切换"] = "Language changed",
    ["界面语言在重载后生效"] = "The interface language changes after reloading the UI.",
    ["立即重载"] = "Reload now", ["稍后"] = "Later",
    ["启"] = "On", ["配置"] = "Config",
    ["宏：通用"] = "Macros: general", ["角色"] = "character", ["；GetMacroInfo "] = "; GetMacroInfo ",
    ["可用"] = "available", ["不可用"] = "unavailable",
    ["平台模式："] = "Platform mode: ", ["电脑"] = "PC", ["触屏"] = "touch", ["自动"] = "auto",
    ["（尺寸需要 /reload 或点重载按钮后生效）"] = " (sizes apply after /reload or Reload)",
    ["轻量模式：关掉闪光/资源文字/周期重设"] = "Light mode: flash / power text / periodic reset off",
    ["全关"] = "All off", ["全开"] = "All on", ["关"] = "off", ["开"] = "on",
    ["语言 / language: "] = "Language: ", ["（/reload 后界面生效）"] = " (applies after /reload)",
    ["用法：/abc lang zh | en | auto"] = "Usage: /abc lang zh | en | auto",
    ["技能锁定："] = "Skill lock: ",
    ["开（非空格不能换技能，空位还能加）"] = "on (used slots locked, empty slots still work)",
    ["聊天快捷按钮："] = "Chat bar buttons: ",
    ["已应用"] = "Applied",
    ["/ab　打开配置面板"] = "/ab  open config panel",
    ["/abc skin　背景开/关"] = "/abc skin  background on/off",
    ["/abc move　进入/退出移动模式"] = "/abc move  enter/exit move mode",
    ["/abc pc　平台模式：自动 / 电脑 / 触屏"] = "/abc pc  platform: auto / PC / touch",
    ["/abc chatbar　聊天框上方快捷频道按钮 开/关"] = "/abc chatbar  quick channel buttons on/off",
    ["/abc lock　技能锁定 开/关（非空格不能换，空位仍可加）"] = "/abc lock  skill lock on/off (used slots locked)",
    ["操作：空格子左键选技能/宏/物品；有技能短按施放，长按 3 秒或右键换技能"] = "Usage: tap empty slot to pick spell/macro/item; tap to cast, hold 3s or right-click to replace",
    ["界面：打开「移动」后拖动各组件；「配置」按钮随时可拖；改动即时生效"] = "UI: turn on Move to drag parts; the Config button is always draggable; changes apply instantly",
    ["界面：「模块」页关掉哪块就还回原生"] = "UI: turning a module off in Modules restores the native frame",
    ["标记：组队/团队里只有队长、团长和助理能打标记"] = "Marks: only the party/raid leader or an assistant can mark",
    ["AiBar 配置｜点一下打开面板"] = "AiBar config | tap to open",
    ["就位确认：单人无效，需要先组队"] = "Ready check: needs a group",
    ["就位确认：已发起"] = "Ready check: started",
    ["就位确认：已确认就位"] = "Ready check: confirmed",
    ["第 "] = "Page ", [" 页 · 共 "] = " / ", [" 项"] = " items",
    ["拖动"] = "Drag",
    ["说话  /s"] = "Say  /s", ["呼喊  /y"] = "Yell  /y", ["公会  /g"] = "Guild  /g",
    ["小队  /p"] = "Party  /p", ["团队  /ra"] = "Raid  /ra", ["综合  /1"] = "General  /1",
    ["交易  /2"] = "Trade  /2", ["本地防务  /3"] = "LocalDefense  /3",
    ["世界防务  /4"] = "WorldDefense  /4", ["寻求组队  /5"] = "LookingForGroup  /5",
    ["掷骰  /random 100"] = "Roll  /random 100",
  },
}

function U.CurLang()
  local pick = DB and DB.lang or "auto"
  if pick == "zh" or pick == "en" then return pick end
  if type(GetLocale) == "function" then
    local loc = GetLocale()
    if loc == "zhCN" or loc == "zhTW" then return "zh" end
  end
  return "en"
end
function U.L(s)
  local lang = U.CurLang()
  if lang == "zh" then return s end
  local t = LOC[lang]
  return (t and t[s]) or s
end
local L = U.L

-- ---------- 统一的模块显隐接口 ----------
-- 所有模块只允许通过 U.ModOn / U.ModSet 判断与切换，禁止各处自己去 Hide/Show 别人的框体
function U.ModOn(key)
  return DB[key] ~= false
end

U.MODDEF = {}

function U.ModSet(key, on)
  DB[key] = on and true or false
  local fn = U.MODDEF[key]
  if fn then pcall(fn, DB[key]) end
  U.Geo = true
  if U.ApplyModules then pcall(U.ApplyModules) end
  if U.SaveSoon then pcall(U.SaveSoon) end
end

-- 界面文字登记：面板/选择器在建好之后，存档里的语言可能才加载进来，
-- 登录后统一按当前语言重套一遍
U.i18nText = {}
function U.regI18n(fn) U.i18nText[#U.i18nText + 1] = fn end
function U.ReI18n()
  local i
  for i = 1, #U.i18nText do pcall(U.i18nText[i]) end
end

local COUNT = 12

-- 设备自适应系数（以 768 高度为基准）
local DEV_H = 768
local DEV_S = 1
do
  local ok, h = pcall(function() return UIParent:GetHeight() end)
  if ok and type(h) == "number" and h > 200 then
    DEV_S = h / DEV_H
    if DEV_S < 0.8 then DEV_S = 0.8 end
    if DEV_S > 1.6 then DEV_S = 1.6 end
  end
end

local KX, KY = 1.5, 1.5

local function FS()
  return DEV_S
end
local G = getglobal

-- ---------- 拖动（统一实现：按下记录、逐帧跟随、松开或抬手落位） ----------
U.PendingClamp = nil
-- 几何布局只在配置变化/定时兜底时重排，避免每 0.5 秒白算一遍
U.Geo = true
local DRAGS = {}

local function anchorOf(f)
  local pt, relf, rp, x, y = f:GetPoint(1)
  return pt or "BOTTOM", relf or UIParent, rp or pt or "BOTTOM", x or 0, y or 0
end

local function endDrag(st)
  if not st.on then return end
  st.on = false
  U.dragCount = math.max(0, (U.dragCount or 1) - 1)
  local pt, relf, rp, x, y = anchorOf(st.target)
  -- 只有真的拖动过才保存：单击也会走到这里，重复换算坐标会让组件一点点跑位
  local moved = st.moved or 0
  if st.drop and moved >= 2 then st.drop(pt, relf, rp, x, y, moved) end
  -- 位置一落手就落盘：手机端随时可能被系统切掉，不能只靠 5 秒一次的定时保存
  -- 单击（没真正移动）不写盘，否则点一下资源条就全量存三份
  if moved >= 2 and U.Save then U.Save(true) end
  -- 不做自动回位/吸附：拖到哪就停哪（用户要求）。
  -- 只有登录时第一次摆位会做越界修正，之后一律不再自动移动组件。
end

function U.IsDragging(f)
  local i
  for i = 1, #DRAGS do
    local st = DRAGS[i]
    if st.on and st.target == f then return true end
  end
  return false
end

-- source 收鼠标事件，target 是被移动的框体
-- cfg: canDrag() / drop(pt,relf,rp,x,y,moved) / onClick() / clamp=false
function U.MakeDraggable(target, source, cfg)
  cfg = cfg or {}
  local st = { target = target, on = false, drop = cfg.drop, clamp = cfg.clamp,
               noClamp = cfg.noClamp, idleMax = cfg.idleMax or 2 }
  DRAGS[#DRAGS + 1] = st

  source:SetScript("OnMouseDown", function()
    if cfg.canDrag and not cfg.canDrag() then return end
    local cx, cy = GetCursorPosition()
    if not cx then return end
    local pt, relf, rp, x, y = anchorOf(target)
    st.on = true
    U.dragCount = (U.dragCount or 0) + 1
    st.p, st.relf, st.rp = pt, relf, rp
    st.ox, st.oy = x, y
    st.cx, st.cy = cx, cy
    st.kx, st.ky = 1, 1
    st.lastX, st.lastY = x, y
    st.lastL, st.lastT = target:GetLeft(), target:GetTop()
    st.moved = 0
    st.idleTicks = 0
    st.__lcx, st.__lcy = nil, nil
    st.idleFrom = GetTime()
    -- 拖动动作条 1 前先把挂在它身上的副条/配置按钮“摘下来”（见 U.DetachDeps）
    if cfg.onDown then pcall(cfg.onDown) end
  end)

  source:SetScript("OnMouseUp", function()
    if not st.on then return end
    local moved = st.moved or 0
    endDrag(st)
    if cfg.onClick and moved < 8 then cfg.onClick() end
  end)
  return st
end

-- 把当前屏幕位置换算成相对 UIParent 的固定锚点（BOTTOMLEFT 基准）。
-- 存成绝对坐标后，再移动动作条 1 时这些组件不会被带着走。
-- 可见区域（UI 坐标）：UIParent 和真实屏幕取并集。
-- 这个客户端的 UIParent 不等于可见画面，只看 UIParent:GetHeight() 会误判。
function U.VisibleRect()
  local uw, uh = 0, 0
  local ok, v = pcall(UIParent.GetWidth, UIParent)
  if ok and type(v) == "number" then uw = v end
  ok, v = pcall(UIParent.GetHeight, UIParent)
  if ok and type(v) == "number" then uh = v end
  if type(GetScreenWidth) == "function" and type(GetScreenHeight) == "function" then
    local sc = 1
    if UIParent.GetEffectiveScale then
      local ok2, v2 = pcall(UIParent.GetEffectiveScale, UIParent)
      if ok2 and type(v2) == "number" and v2 > 0 then sc = v2 end
    end
    local sw, sh = GetScreenWidth() / sc, GetScreenHeight() / sc
    if sw > uw then uw = sw end
    if sh > uh then uh = sh end
  end
  return uw, uh
end

function U.BakeAnchor(fr)
  if not fr then return nil end
  -- 只用 GetLeft/GetTop/GetHeight：这个客户端的 GetBottom 不可靠，
  -- 之前的版本用它取底边，结果换算出来的坐标被判成越界，位置每次登录都被打回默认。
  local L, T = fr:GetLeft(), fr:GetTop()
  if not L or not T then return nil end
  local H = fr:GetHeight() or 0
  local bRaw = fr.GetBottom and fr:GetBottom()
  if type(bRaw) == "number" and bRaw <= T then
    H = T - bRaw          -- 底边能取到就用它，缩放问题最少
  elseif fr.GetEffectiveScale then
    local sc = fr:GetEffectiveScale()
    if type(sc) == "number" and sc > 0 then H = H * sc end
  end
  local uL, uB = 0, 0
  local ok, v = pcall(UIParent.GetLeft, UIParent)
  if ok and type(v) == "number" then uL = v end
  -- UIParent 底边 = 顶边 - 高度；任一项取不到就按 0 算（UIParent 通常就是整块屏幕）
  local uT, uH = nil, nil
  ok, v = pcall(UIParent.GetTop, UIParent)
  if ok and type(v) == "number" then uT = v end
  ok, v = pcall(UIParent.GetHeight, UIParent)
  if ok and type(v) == "number" then uH = v end
  if uT and uH then uB = uT - uH end
  -- 存档格式和拖动保存的一致：{ 自身锚点, 参照锚点, x, y, 是否相对动作条(可空) }
  return { "BOTTOMLEFT", "BOTTOMLEFT", L - uL, (T - H) - uB }
end

function U.UpdateDrags()
  local i
  for i = 1, #DRAGS do
    local st = DRAGS[i]
    if st.on then
      -- 触摸客户端 IsMouseButtonDown 经常恒为 false，不能拿它判断松手；
      -- 改成"光标 2 秒没动"兜底，避免手指抬起后组件一直粘着
      local idleFrom = st.idleFrom or st.cx or 0
      -- GetTime() 在这个客户端不可靠：可能一直返回同一个值，导致拖动永远结束不了，
      -- 之后光标一动组件就跟着跑（“动作条乱跑”的真因）。这里再加一道按帧计数的兜底。
      if GetTime() - idleFrom > (st.idleMax or 2) then endDrag(st) end
      if st.on then
        local cx, cy = GetCursorPosition()
        if cx then
          -- 只有光标“真的换了位置”才刷新最后活动时间。
          -- 以前在移动分支里每帧都刷新，而 st.cx 是拖动起点、不会跟着变，
          -- 于是 dx 永远不为 0，2 秒兜底永远不触发：拖动结束不了、drop 不执行、
          -- 位置也就存不上（这就是组件和背包位置重登后消失的原因）。
          if cx ~= (st.__lcx or st.cx) or cy ~= (st.__lcy or st.cy) then
            st.__lcx, st.__lcy = cx, cy
            st.idleFrom = GetTime()
            st.idleTicks = 0
          else
            st.idleTicks = (st.idleTicks or 0) + 1
            if st.idleTicks > 20 then endDrag(st) end   -- 约 0.3~0.5 秒没动就算松手
          end
          local dx, dy = cx - st.cx, cy - st.cy
          -- 不做“跳得太远就重置起点”的判断：手机快速滑动时单帧位移很大，
          -- 重置起点会让组件丢跟、看起来被甩到一边
          if math.abs(dx) >= 1 or math.abs(dy) >= 1 then
            st.moved = math.abs(dx) + math.abs(dy)
            local nx = st.ox + dx / (st.kx or 1)
            local ny = st.oy + dy / (st.ky or 1)
            st.target:ClearAllPoints()
            st.target:SetPoint(st.p, st.relf, st.rp, nx, ny)

            local L, T = st.target:GetLeft(), st.target:GetTop()

            -- 拖到屏幕边缘就停住：组件不能被拖出可见区域。
            -- 用可见区域（UIParent 与真实屏幕的并集）当边界，只贴边不吸附到格子。
            local fw, fh = st.target:GetWidth() or 0, st.target:GetHeight() or 0
            if not st.noClamp and L and T and fw > 0 and fh > 0 then
              local vw, vh = U.VisibleRect()
              local ax, ay = 0, 0
              if L < 0 then ax = -L
              elseif L + fw > vw then ax = vw - (L + fw) end
              if T - fh < 0 then ay = fh - T
              elseif T > vh then ay = vh - T end
              if ax ~= 0 or ay ~= 0 then
                -- 缩放系数只在合理范围内才用，估算失真时按 1 处理，避免被“推”出屏幕
                local kx, ky = st.kx or 1, st.ky or 1
                if kx < 0.8 or kx > 1.25 then kx = 1 end
                if ky < 0.8 or ky > 1.25 then ky = 1 end
                nx = nx + ax / kx
                ny = ny + ay / ky
                st.target:ClearAllPoints()
                st.target:SetPoint(st.p, st.relf, st.rp, nx, ny)
                L, T = st.target:GetLeft(), st.target:GetTop()
              end
            end
            if L and st.lastL and math.abs(nx - st.lastX) > 0.5 then
              local k = (L - st.lastL) / (nx - st.lastX)
              if k and k > 0.05 and k < 3 then st.kx = k end
            end
            if T and st.lastT and math.abs(ny - st.lastY) > 0.5 then
              local k = (T - st.lastT) / (ny - st.lastY)
              if k and k > 0.05 and k < 3 then st.ky = k end
            end
            st.lastX, st.lastY, st.lastL, st.lastT = nx, ny, L, T
          end
        end
      end
    end
  end
end

local function lowFrame(f)
  if f and f.SetFrameLevel then pcall(f.SetFrameLevel, f, 0) end
  return f
end
-- 自绘转圈冷却：48 帧扇形贴图（8×6 拼图），不依赖客户端动画接口
local CDART = "Interface\\AddOns\\AIbar\\tex\\sweep.tga"
local CDN, CDCOLS, CDROWS = 48, 8, 6

local function setCdFrame(b, rem)
  if not b.cdArt then return end
  local idx = math.floor((1 - rem) * (CDN - 1) + 0.5)
  if idx < 0 then idx = 0 elseif idx > CDN - 1 then idx = CDN - 1 end
  if b.__cdFrame == idx then return end
  b.__cdFrame = idx
  local col, row = idx % CDCOLS, math.floor(idx / CDCOLS)
  pcall(b.cdArt.SetTexCoord, b.cdArt, col / CDCOLS, (col + 1) / CDCOLS,
        row / CDROWS, (row + 1) / CDROWS)
end

local BORDER = "Interface\\AddOns\\AIbar\\tex\\border.tga"
local BORD = 4        -- 图标内缩像素（对应贴图边宽）

-- ---------- 镜像存档（手动安装插件可能不落盘） ----------
local function mirrorTable()
  local cfg = rawget(_G, "EVAL_HELP_CONFIG")
  if type(cfg) == "table" then
    if type(cfg.AIbar) ~= "table" then cfg.AIbar = {} end
    return cfg.AIbar
  end
  return nil
end

-- 存档写三处：账号级 AIbarDB、角色级 AIbarDBC、镜像表（如果客户端提供了）。
-- 哪个真的落盘就靠哪个；登录时挑版本号最大的那份读回来。
function U.OtherStores()
  local out = {}
  if type(AIbarDBC) == "table" then out[#out + 1] = AIbarDBC end
  local m = mirrorTable()
  if m then out[#out + 1] = m end
  return out
end

function U.Restore()
  local best, bestSeq = nil, DB.seq or 0
  local list = U.OtherStores()
  local i
  for i = 1, #list do
    local st = list[i]
    if type(st.seq) == "number" and st.seq > bestSeq then
      best, bestSeq = st, st.seq
    end
  end
  if not best then return end
  for i = 1, #KEYS do
    local k = KEYS[i]
    if best[k] ~= nil then DB[k] = best[k] end
  end
  DB.seq = bestSeq
end

-- 强制落盘：客户端如果提供 SaveVariables()，就能主动把存档写进文件，
-- 不用等到正常退出（手机上大多是直接杀进程，等不到写盘）。
-- 放大小地图/世界地图的玩家箭头（1.12 里是 MinimapArrowFrame 这类框体）
function U.AmplifyArrows(mul)
  mul = mul or 1.8
  local n = 0
  local function centerOf(fr)
    if not (fr.GetLeft and fr.GetTop and fr.GetWidth and fr.GetHeight) then return nil end
    local ok1, l = pcall(fr.GetLeft, fr)
    local ok2, t = pcall(fr.GetTop, fr)
    local ok3, w = pcall(fr.GetWidth, fr)
    local ok4, h = pcall(fr.GetHeight, fr)
    if not (ok1 and ok2 and ok3 and ok4 and l and t and w and h) then return nil end
    return l + w / 2, t - h / 2
  end
  local function big(fr)
    if not fr or fr.__aiBigArrow or not fr.SetScale then return end
    fr.__aiBigArrow = true
    local sc = 1
    if fr.GetScale then
      local ok, v = pcall(fr.GetScale, fr)
      if ok and tonumber(v) then sc = v end
    end
    -- 以中心为基准放大：先记中心，缩放后把锚点补回去
    local cx1, cy1 = centerOf(fr)
    pcall(fr.SetScale, fr, sc * mul)
    if cx1 and fr.GetPoint then
      local cx2, cy2 = centerOf(fr)
      if cx2 then
        local dx, dy = cx1 - cx2, cy1 - cy2
        if math.abs(dx) > 0.5 or math.abs(dy) > 0.5 then
          local pt, rl, rp, x, y = fr:GetPoint(1)
          if pt then
            fr:ClearAllPoints()
            pcall(fr.SetPoint, fr, pt, rl, rp, (x or 0) + dx, (y or 0) + dy)
          end
        end
      end
    end
    n = n + 1
  end
  big(G("MinimapArrowFrame"))
  local wm = G("WorldMapFrame")
  if wm and wm.GetChildren then
    local kids = { wm:GetChildren() }
    local i
    for i = 1, #kids do
      local k = kids[i]
      local nm = k.GetName and k:GetName()
      if type(nm) == "string" and string.find(string.lower(nm), "arrow", 1, true) then
        big(k)
      end
    end
  end
  return n
end

-- 预加载潜行页（第 7 页）的 12 张图标：首次进出潜行时客户端要现读贴图，会卡几秒
function U.PreloadStealthIcons()
  if U.preStealthDone then return end
  U.preStealthDone = true
  if type(GetActionTexture) ~= "function" then return end
  local t = U.preStealthTex
  if not t then
    local f = CreateFrame("Frame", "AIbarPreTex", UIParent)
    f:Hide()
    t = f:CreateTexture(nil, "ARTWORK")
    t:Hide()
    U.preStealthTex = t
  end
  local base = 72   -- 第 7 页
  local i
  for i = 1, 12 do
    local tex = GetActionTexture(base + i)
    if tex then pcall(t.SetTexture, t, tex) end
  end
end

function U.SaveSoon()
  U.saveDue = (U.now or 0) + 1.2
end

function U.Flush(force)
  if type(SaveVariables) ~= "function" then return false end
  local now = GetTime()
  if not force and now - (U.flushT or 0) < 15 then return true end
  U.flushT = now
  pcall(SaveVariables, "AIbarDB")
  pcall(SaveVariables, "AIbarDBC")
  pcall(SaveVariables)
  return true
end

function U.CopyTable(v)
  if type(v) ~= "table" then return v end
  local o = {}
  local k, x
  for k, x in pairs(v) do o[k] = U.CopyTable(x) end
  return o
end

function U.CharKey()
  local n = type(UnitName) == "function" and UnitName("player") or "?"
  local r = type(GetRealmName) == "function" and GetRealmName() or "?"
  return tostring(n) .. "-" .. tostring(r)
end

function U.LoadCharProfile()
  local key = U.CharKey()
  DB.chars = DB.chars or {}
  local prof = DB.chars[key]
  if type(prof) == "table" then
    local i
    for i = 1, #KEYS do
      local k = KEYS[i]
      if k ~= "chars" and prof[k] ~= nil then DB[k] = U.CopyTable(prof[k]) end
    end
  else
    DB.chars[key] = {}
  end
  U.charKey = key
  U.charLoaded = true
end

function U.SaveCharProfile()
  if not U.charLoaded or not U.charKey then return end
  DB.chars = DB.chars or {}
  local prof = {}
  local i
  for i = 1, #KEYS do
    local k = KEYS[i]
    if k ~= "chars" then prof[k] = U.CopyTable(DB[k]) end
  end
  DB.chars[U.charKey] = prof
end

function U.Save(force)
  U.SaveCharProfile()
  DB.seq = (DB.seq or 0) + 1      -- 每次保存递增，用来判断哪份存档更新
  local list = U.OtherStores()
  local i, j
  for j = 1, #list do
    local st = list[j]
    for i = 1, #KEYS do st[KEYS[i]] = DB[KEYS[i]] end
    st.seq = DB.seq
  end
  U.Flush(force)
end

-- 报错上报：脚本里一旦报错，客户端会把错误交给全局错误处理器。
-- 包一层，把跟 AIbar 有关的错误直接打到聊天框，省得只能靠猜。
do
  local okg = pcall(function() return geterrorhandler and geterrorhandler() end)
  local orig = okg and geterrorhandler and geterrorhandler() or nil
  if type(orig) == "function" and seterrorhandler then
    local ok, err = pcall(seterrorhandler, function(msg)
      local t = tostring(msg or "")
      if string.find(t, "AIbar", 1, true) then
        DEFAULT_CHAT_FRAME:AddMessage("|cffff6666AIbar 报错|r " .. t)
      end
      return orig(msg)
    end)
  end
end

-- ---------- 页 / 潜行 ----------
-- 页缓存与潜行缓存：Page() 每格都会调用，不能每次都算
local pageNow, pageT = 1, -100
local stealthNow = false
function U.ForceBarLayout()
  U.lastSig = nil
  local pn = G("AIbarPanel")
  if pn then pn.__anchSig = nil end
end

function U.RefreshStealth()
  -- 0.2 秒缓存：结束/进入潜行时客户端会连发一串 UNIT_AURA，
  -- 每个事件都从 1 扫到 32 个 buff，在手机上纯属白花钱。
  -- 0.2 秒内的重复调用直接返回上次结果，换页最多晚 0.2 秒（下一拍一定扫到）。
  -- 时间存 U.stealthT：主块局部变量已到 200 上限，不能再加局部。
  local now = GetTime()
  if now - (U.stealthT or 0) < 0.2 then return stealthNow, false end
  U.stealthT = now
  local st = false
  if type(UnitBuff) == "function" then
    local i = 1
    while i < 32 do
      local ok, icon = pcall(UnitBuff, "player", i)
      if not ok or not icon then break end
      if type(icon) == "string" then
        local l = string.lower(icon)
        if string.find(l, "ability_stealth", 1, true) or
           string.find(l, "\\stealth", 1, true) then
          st = true
          break
        end
      end
      i = i + 1
    end
  end
  local changed = (st ~= stealthNow)
  stealthNow = st
  if changed then pageT = -100 end
  return st, changed
end


-- 客户端当前动作页（姿态/形态会切页）
local function clientPage()
  if type(CURRENT_ACTIONBAR_PAGE) == "number" then return CURRENT_ACTIONBAR_PAGE end
  if type(GetActionBarPage) == "function" then
    local ok, v = pcall(GetActionBarPage)
    if ok and type(v) == "number" then return v end
  end
  return 1
end

local followedPage = 1

local function pageHasActions(p)
  local i = 1
  while i <= 12 do
    if GetActionTexture(i + (p - 1) * 12) then return true end
    i = i + 1
  end
  return false
end

function U.Page()
  local now = GetTime()
  if now - pageT < 0.2 then return pageNow end
  pageT = now

  local p = 7
  if not stealthNow then
    -- 原版：姿态/形态由客户端切页，这里照它的页号取槽位
    p = clientPage()
    if type(p) ~= "number" or p < 1 or p > 7 then p = 1 end
    -- 该页没技能就退回第 1 页，避免整条空着（每次重算都复核）
    if p ~= 1 and not pageHasActions(p) then p = 1 end
  end
  followedPage = p
  pageNow = p
  return p
end

function U.BarCfg(n)
  DB.bars = DB.bars or {}
  local t = DB.bars[n]
  if type(t) ~= "table" then t = {}; DB.bars[n] = t end
  if type(t.cols) ~= "number" then t.cols = DB.cols or 6 end
  if type(t.icon) ~= "number" then t.icon = DB.icon or 72 end
  if type(t.gap) ~= "number" then t.gap = DB.gap or 8 end
  if t.icon < 44 then t.icon = 44 end
  if t.icon > 96 then t.icon = 96 end
  if t.gap < 0 then t.gap = 0 end
  if t.gap > 20 then t.gap = 20 end
  if type(t.slots) ~= "number" then t.slots = 12 end
  if t.slots > 12 then t.slots = 12 end
  if t.slots < 1 then t.slots = 1 end
  if t.cols < 1 then t.cols = 1 end
  if t.cols > 12 then t.cols = 12 end
  return t
end

function U.SlotOf(i) return i + (U.Page() - 1) * 12 end

-- 影袭：没有目标时自动选最近的敌人（等同于宏 /targetenemy）
function U.AutoTarget(slot)
  if not slot then return end
  if type(UnitExists) == "function" and UnitExists("target") then return end
  if type(TargetNearestEnemy) ~= "function" then return end
  local name
  if type(GetSpellName) == "function" then
    local ok, n = pcall(GetSpellName, slot, BOOKTYPE_SPELL or "spell")
    if ok then name = n end
  end
  if not name and type(GetActionText) == "function" then
    local ok2, t = pcall(GetActionText, slot)
    if ok2 then name = t end
  end
  if name and (name == "邪恶攻击" or name == "影袭" or name == "Sinister Strike") then
    pcall(TargetNearestEnemy)
    -- 不再补 AttackTarget：目标太远时客户端会每一下平砍都弹「离目标太远」，
    -- 潜行里选中远处目标时尤其明显。现在只选目标，攻击交给技能本身。
  end
end

-- ---------- 面板容器 ----------
local panel = lowFrame(CreateFrame("Frame", "AIbarPanel", UIParent))
U.panel = panel
panel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 8)
panel:SetMovable(true)

local skinF = lowFrame(CreateFrame("Frame", "AIbarSkin", panel))
skinF:SetAllPoints(panel)
skinF:SetFrameLevel(0)
skinF:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 10,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
skinF:SetBackdropColor(0, 0, 0, 0.55)
skinF:SetBackdropBorderColor(0.55, 0.45, 0.3, 0.9)
skinF:Hide()

-- ---------- 辅助按钮（跳跃 / 选目标，各自独立） ----------
-- ---------- 目标头像框：职业图标 ----------
-- 职业代表图标（都用原版技能图标，客户端一定有）
U.CLASS_ICON = {
  WARRIOR = "Interface\\Icons\\Ability_Warrior_Charge",
  PALADIN = "Interface\\Icons\\Spell_Holy_SealOfMight",
  HUNTER = "Interface\\Icons\\Ability_Hunter_SniperShot",
  ROGUE = "Interface\\Icons\\Ability_Stealth",
  PRIEST = "Interface\\Icons\\Spell_Holy_Heal",
  SHAMAN = "Interface\\Icons\\Spell_Nature_Lightning",
  MAGE = "Interface\\Icons\\Spell_Frost_FrostBolt02",
  WARLOCK = "Interface\\Icons\\Spell_Shadow_ShadowBolt",
  DRUID = "Interface\\Icons\\Ability_Druid_Maul",
}

-- 自带职业图标（AIbar 目录 cls_<CLASS>.tga）；没有的客户端走文字缩写
U.CLASS_ICON = {
  WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true, PRIEST = true,
  SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true,
}
function U.BuildTargetClass()
  local tf = G("TargetFrame")
  if not tf or U.tcBadge then return end
  local anchor = G("TargetFramePortrait") or tf
  local fr = CreateFrame("Frame", "AIbarTargetClass", tf)
  fr:SetWidth(DB.tcSize or 26); fr:SetHeight(DB.tcSize or 26)
  fr:SetPoint("TOPRIGHT", anchor, "TOPRIGHT", (DB.tcX or 0), (DB.tcY or 0))
  fr:SetFrameStrata("HIGH")
  if fr.SetFrameLevel then fr:SetFrameLevel((tf:GetFrameLevel() or 1) + 10) end
  local tex = fr:CreateTexture(nil, "ARTWORK")
  tex:SetAllPoints(fr)
  tex:Hide()
  U.tcTex = tex
  U.tcBadge = fr
  fr:Hide()
end

function U.UpdateTargetClass()
  if DB.targetClass == false then
    if U.tcBadge then U.tcBadge:Hide() end
    return
  end
  local isPlayer = true
  if type(UnitIsPlayer) == "function" then
    local okp, v = pcall(UnitIsPlayer, "target")
    isPlayer = okp and v and true or false
  end
  local _, cls = UnitClass("target")
  cls = cls and string.upper(cls) or nil
  if not isPlayer or not cls or not UnitExists("target") then
    if U.tcBadge then U.tcBadge:Hide() end
    return
  end
  U.BuildTargetClass()
  if not U.tcBadge or not U.tcTex then return end

  local sz = tonumber(DB.tcSize) or 26
  if sz < 22 then sz = 22 elseif sz > 36 then sz = 36 end
  DB.tcSize = sz
  -- 没变化就别重复 SetPoint/SetTexture（0.3 秒一次的兜底刷新）
  local key = cls .. "|" .. sz .. "|" .. (DB.tcX or 0) .. "|" .. (DB.tcY or 0)
  if U.tcKey == key and U.tcBadge:IsShown() then return end
  U.tcKey = key
  U.tcBadge:SetWidth(sz)
  U.tcBadge:SetHeight(sz)
  U.tcBadge:ClearAllPoints()
  U.tcBadge:SetPoint("TOPRIGHT", G("TargetFramePortrait") or G("TargetFrame"),
                     "TOPRIGHT", (DB.tcX or 0), (DB.tcY or 0))
  U.tcTex:SetTexture("Interface\\AddOns\\AIbar\\tex\\cls_" .. cls .. ".tga")
  U.tcTex:Show()
  U.tcBadge:Show()
end

-- ---------- 职业栏（姿态 / 形态）----------
-- 规则：模块开 → 原生姿态栏只做隐藏，我们自绘一排按钮接管；
--       模块关 → 原生栏原样放出来，之后不再碰它。
-- 原生按钮的父级 / 锚点 / OnClick 一律不动，关模块时不需要“还原”也不会有副作用。
do
local U = AIbar
local MAXFORM = 10
local GAP = 6
local BORDER_TEX = "Interface\\AddOns\\AIbar\\tex\\border.tga"

local classPanel = lowFrame(CreateFrame("Frame", "AIbarClass", UIParent))
classPanel:SetWidth(10)
classPanel:SetHeight(10)
classPanel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 140)
U.classPanel = classPanel

local classHandle = lowFrame(CreateFrame("Button", "AIbarClassHandle", classPanel))
classHandle:SetWidth(U.TouchMode and 92 or 76)
classHandle:SetHeight(U.TouchMode and 24 or 20)
classHandle:SetPoint("BOTTOM", classPanel, "TOP", 0, 2)
classHandle:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 8,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
classHandle:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
classHandle:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)
local chl = classHandle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
chl:SetPoint("CENTER", classHandle, "CENTER", 0, 0)
chl:SetText("拖动")
classHandle:Hide()

local btns = {}

local function nativeBar()
  return G("ShapeshiftBarFrame") or G("StanceBarFrame") or G("StanceBar")
end

-- 只隐藏原生条本身，不动它里面的按钮；记下“这条是我们藏起来的”
local function hideNative()
  local f = nativeBar()
  if f and f.IsShown and f:IsShown() then
    pcall(f.Hide, f)
    U.classHidNative = true
  end
end
U.HideNativeClassBar = hideNative

-- 放回原生条：只撤销“我们自己藏过”的那一次，之后显不显示全交给客户端。
-- 不做无条件 Show —— 客户端自己关掉（换皮/编辑窗口/切换场景）时会被我们顶回来。
local function restoreNative()
  if not U.classHidNative then return end
  U.classHidNative = nil
  local f = nativeBar()
  if f and f.Show then pcall(f.Show, f) end
end
U.ShowNativeClassBar = restoreNative

local function formInfo(i)
  if type(GetShapeshiftFormInfo) ~= "function" then return nil end
  local ok, icon, nm, active = pcall(GetShapeshiftFormInfo, i)
  if not ok then return nil end
  return icon, nm, active
end

local function mkFormBtn(i)
  local b = lowFrame(CreateFrame("Button", "AIbarForm" .. i, classPanel))
  b:SetWidth(54)
  b:SetHeight(54)
  b.form = i
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
  b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  b.art = b:CreateTexture(nil, "OVERLAY")
  b.art:SetAllPoints(b)
  b.art:SetTexture(BORDER_TEX)
  b.art:SetVertexColor(0.75, 0.75, 0.75, 1)
  b:SetScript("OnClick", function()
    if type(CastShapeshiftForm) == "function" then pcall(CastShapeshiftForm, b.form) end
    if U.Flash then pcall(U.Flash, b) end
  end)
  b:SetScript("OnEnter", function()
    if not b.__name then return end
    if GameTooltip and GameTooltip.SetText then
      pcall(GameTooltip.SetText, GameTooltip, b.__name)
      if GameTooltip.Show then pcall(GameTooltip.Show, GameTooltip) end
    end
  end)
  b:SetScript("OnLeave", function()
    if GameTooltip and GameTooltip.Hide then pcall(GameTooltip.Hide, GameTooltip) end
  end)
  return b
end

-- 画按钮，返回当前形态数量
local function buildForms()
  local n = 0
  local i
  for i = 1, MAXFORM do
    local icon, nm, active = formInfo(i)
    if not icon then break end
    n = i
    local b = btns[i]
    if not b then b = mkFormBtn(i); btns[i] = b end
    if b.__icon ~= icon then
      b.__icon = icon
      b.icon:SetTexture(icon)
    end
    b.__name = nm
    local act = active and true or false
    if b.__active ~= act then
      b.__active = act
      if act then b.art:SetVertexColor(1, 0.82, 0.2, 1)
      else b.art:SetVertexColor(0.75, 0.75, 0.75, 1) end
    end
    b:Show()
  end
  for i = n + 1, MAXFORM do
    if btns[i] then btns[i]:Hide() end
  end
  return n
end

function U.ApplyClassBar()
  local canTake = (type(GetShapeshiftFormInfo) == "function" and type(CastShapeshiftForm) == "function")
  -- 模块关掉、或客户端没有形态接口：原生栏原样放出来，我们退场
  if DB.classBar == false or not canTake then
    restoreNative()
    classPanel:Hide()
    classHandle:Hide()
    U.classApplied = nil
    return
  end

  local n = buildForms()
  if n < 1 then
    -- 刚登录形态还没建出来：先压住原生条，下一拍再画
    hideNative()
    classPanel:Hide()
    classHandle:Hide()
    U.classApplied = nil
    return
  end
  hideNative()

  if not U.classHooked then
    U.classHooked = true
    local function dropClass(pt, relf, rp, x, y)
      DB.classAnchor = { pt, rp, x, y }
      U.classSig = nil
    end
    U.MakeDraggable(classPanel, classPanel, { canDrag = function() return DB.move end, drop = dropClass })
    U.MakeDraggable(classPanel, classHandle, { canDrag = function() return DB.move end, drop = dropClass })
  end

  local size = 54 * (DB.classScale or 1) * FS()
  local a = DB.classAnchor
  local sig = n .. "@" .. string.format("%.1f", size) ..
    (a and ("@" .. tostring(a[1]) .. tostring(a[2]) .. tostring(a[3]) .. tostring(a[4])) or "@def")
  if U.classSig ~= sig then
    U.classSig = sig
    local i
    for i = 1, n do
      local b = btns[i]
      b:SetScale(size / 54)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", classPanel, "TOPLEFT", (i - 1) * (size + GAP), 0)
    end
    classPanel:SetWidth(math.max(1, n * (size + GAP)))
    classPanel:SetHeight(size)
    if not U.IsDragging(classPanel) then
      classPanel:ClearAllPoints()
      if a then classPanel:SetPoint(a[1], UIParent, a[2], a[3], a[4])
      else classPanel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 140) end
    end
  end

  if DB.move then
    U.PlaceHandle(classHandle, classPanel)
    classHandle:Show()
  else
    classHandle:Hide()
  end
  classPanel:Show()
  U.classApplied = n
end

-- 0.3 秒节拍照看：压住原生条（客户端登录后会自己 Show 回来），顺便刷激活态
function U.TickClassBar()
  if DB.classBar == false then return end
  if U.ApplyClassBar then pcall(U.ApplyClassBar) end
end

local ev = CreateFrame("Frame", "AIbarClassEv")
local EVENTS = { "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "UPDATE_SHAPESHIFT_FORM",
  "UPDATE_SHAPESHIFT_FORMS", "SPELLS_CHANGED", "PLAYER_LEVEL_UP", "ACTIONBAR_PAGE_CHANGED" }
local ei
for ei = 1, #EVENTS do pcall(ev.RegisterEvent, ev, EVENTS[ei]) end
ev:SetScript("OnEvent", function()
  if U.ApplyClassBar then pcall(U.ApplyClassBar) end
end)

-- 登录前先把原生条藏掉，避免头一两秒先闪出原生那排
if DB.classBar ~= false then hideNative() end
end


-- 通用：按组件名/存档键微调（供“微调”页统一使用）

-- 说明页统一微调：职业标 / 聊天按钮 / 跳 / 目
function U.MicroTarget()
  U.micro = U.micro or "tc"
  return U.micro
end

function U.MicroNudge(dx, dy)
  local t = U.MicroTarget()
  if t == "tc" then
    DB.tcX = (DB.tcX or 0) + dx
    DB.tcY = (DB.tcY or 0) + dy
    U.UpdateTargetClass()
  elseif t == "chat" then
    DB.chatX = (DB.chatX or 0) + dx
    DB.chatY = (DB.chatY or 0) + dy
    U.ApplyChatBar()
  elseif t == "mark" then
    DB.markOffX = (DB.markOffX or 0) + dx
    DB.markOffY = (DB.markOffY or 0) + dy
    if U.ApplyMarks then U.ApplyMarks() end
  end
end


U.SetTipWidth = (function()
local GameTooltip = GameTooltip
-- 强制提示框宽度 = 传入宽度（菜单宽度），文字行也一起设宽，保证换行和边框一致
local function SetTipWidth(w)
  w = tonumber(w) or 0
  if w < 160 then w = 160 end
  if type(GameTooltip) ~= "table" then return end
  if type(GameTooltip.SetWidth) == "function" then pcall(GameTooltip.SetWidth, GameTooltip, w) end
  if type(GameTooltip.SetScale) == "function" then pcall(GameTooltip.SetScale, GameTooltip, 1) end
  local i
  for i = 1, 16 do
    local fs = G("GameTooltipTextLeft" .. i)
    if fs and fs.SetWidth then pcall(fs.SetWidth, fs, w - 18) end
  end
end

return SetTipWidth
end)()

-- 开锁类技能：UseAction 在这个客户端不进选目标，改用 CastSpellByName（名字从提示框读）
function U.CastAction(slot)
  if not slot then return end
  local nm
  if type(GameTooltip) == "table" and GameTooltip.SetAction then
    pcall(GameTooltip.SetOwner, GameTooltip, UIParent, "ANCHOR_NONE")
    pcall(GameTooltip.SetAction, GameTooltip, slot)
    local fs = G("GameTooltipTextLeft1")
    local t = fs and fs.GetText and fs:GetText()
    if type(t) == "string" and t ~= "" then nm = t end
    pcall(GameTooltip.Hide, GameTooltip)
  end
  if nm == "开锁" or nm == "Pick Lock" then
    if type(CastSpellByName) == "function" then
      local okt = pcall(CastSpellByName, nm)
      if okt then
        if type(SpellIsTargeting) == "function" then
          local ok, targeting = pcall(SpellIsTargeting)
          if ok and targeting then return end
        else
          return
        end
      end
    end
  end
  if type(UseAction) == "function" then pcall(UseAction, slot, 0) end
end

-- ---------- 点击光效 ----------
-- 按下时给按钮铺一层加法混合的白光，0.25 秒内淡出，给点手感。
function U.AddFlash(b)
  if not b or b.flash then return end
  -- 三层都铺满按钮：贴图自带圆角，裁切/内缩会把圆角切掉才显成直角
  local function layer(r, g2, b2, pad)
    local t = b:CreateTexture(nil, "OVERLAY")
    if pad then
      t:SetPoint("TOPLEFT", b, "TOPLEFT", -pad, pad)
      t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", pad, -pad)
    else
      t:SetAllPoints(b)
    end
    t:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    if t.SetVertexColor then pcall(t.SetVertexColor, t, r, g2, b2) end
    if t.SetBlendMode then pcall(t.SetBlendMode, t, "ADD") end
    t:SetAlpha(0)
    return t
  end

  b.flash = layer(0.72, 0.9, 1)          -- 蓝白冷光
  b.flashEdge = layer(1, 1, 1)           -- 纯白提亮
  b.flashGold = layer(1, 0.82, 0.3, 1)   -- 金色外圈，只多 1 像素
  b.flash:SetAlpha(0)

  U.flashList = U.flashList or {}
  if not b.__flashReg then
    b.__flashReg = true
    U.flashList[#U.flashList + 1] = b
  end
end

-- 分项开销开关（false = 关掉该功能），用于二分定位卡顿

function U.LightMode(on)
  U.off = U.off or {}
  U.off.flash = on and true or false
  U.off.text = on and true or false
  U.off.mods = on and true or false
end

function U.Flash(b)
  if U.off and U.off.flash then return end
  if not b or not b.flash then return end
  b.flash:SetAlpha(1)
  if b.flashEdge then b.flashEdge:SetAlpha(1) end
  if b.flashGold then b.flashGold:SetAlpha(1) end
  if not b.__flashT then U.flashActive = (U.flashActive or 0) + 1 end
  b.__flashT = 0.4
end

function U.UpdateFlash()
  if U.off and U.off.flash then return end
  -- 没有正在闪的按钮时直接返回，不用每两帧扫一遍整张表
  if (U.flashActive or 0) <= 0 then return end
  local list = U.flashList
  if not list then return end
  local i
  for i = 1, #list do
    local b = list[i]
    if b and b.__flashT then
      b.__flashT = b.__flashT - 0.05
      if b.__flashT <= 0 then
        b.__flashT = nil
        U.flashActive = math.max(0, (U.flashActive or 1) - 1)
        if b.flash then b.flash:SetAlpha(0) end
        if b.flashEdge then b.flashEdge:SetAlpha(0) end
        if b.flashGold then b.flashGold:SetAlpha(0) end
      else
        local a = b.__flashT / 0.4
        if b.flash then b.flash:SetAlpha(a) end
        if b.flashEdge then b.flashEdge:SetAlpha(a) end
        if b.flashGold then b.flashGold:SetAlpha(a) end
      end
    end
  end
end

local function utilUnit(key, icon, label, fn)
  local box = lowFrame(CreateFrame("Frame", "AIbarUtil" .. key, UIParent))
  box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 300)

  local h = CreateFrame("Button", nil, box)
  h:SetWidth(U.TouchMode and 90 or 74)
  h:SetHeight(U.TouchMode and 24 or 20)
  h:SetPoint("BOTTOM", box, "TOP", 0, 2)
  h:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  h:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
  h:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)
  local ht = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ht:SetPoint("CENTER", h, "CENTER")
  ht:SetText(L("拖动"))
  pcall(function()
    local fn, sz = ht:GetFont()
    if fn then ht:SetFont(fn, (sz or 12) + (U.TouchMode and 3 or 1), "OUTLINE") end
  end)
  h:Hide()

  local btn = lowFrame(CreateFrame("Button", "AIbar" .. key, box))
  btn:SetPoint("TOPLEFT", box, "TOPLEFT", 0, 0)
  local ic = btn:CreateTexture(nil, "ARTWORK")
  ic:SetPoint("CENTER", btn, "CENTER")
  ic:SetTexture(icon)
  btn.icon = ic
  local fr = btn:CreateTexture(nil, "OVERLAY")
  fr:SetAllPoints(btn)
  fr:SetTexture("Interface\\AddOns\\AIbar\\tex\\border.tga")
  btn.frameArt = fr
  local lb = btn:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  lb:SetPoint("CENTER", btn, "CENTER", 0, 0)
  lb:SetText(U.L(label))
  U.regI18n(function()
    if not lb then return end
    if key == "target" and U.lockedTarget then lb:SetText(U.L("锁"))
    else lb:SetText(U.L(label)) end
  end)
  btn.label = lb
  btn:SetScript("OnClick", function()
    U.Flash(btn)
    fn()
  end)
  U.AddFlash(btn)

  U.MakeDraggable(box, h, {
    canDrag = function() return DB.move end,
    drop = function(pt, relf, rp, x, y)
      if key == "jump" then DB.jumpAnchor = { pt, rp, x, y }
      else DB.targetAnchor = { pt, rp, x, y } end
    end,
  })

  box.handle = h
  box.btn = btn
  return box
end

-- 自绘跳跃键：优先调客户端函数，没有就点原生跳跃键（原生保持可见，不接管）
function U.DoJump()
  if type(Jump) == "function" then
    if pcall(Jump) then return true end
  end
  if type(JumpOrAscendStart) == "function" then
    if pcall(JumpOrAscendStart) then return true end
  end
  local b = G("JumpButton")
  if b then
    if b.Click and pcall(b.Click, b) then return true end
    local h = b.GetScript and b:GetScript("OnClick")
    if h and pcall(h) then return true end
  end
  return false
end

local boxJump = utilUnit("jump", "Interface\\Icons\\Ability_Rogue_Sprint", "跳", function()
  U.DoJump()
end)

local boxTarget = utilUnit("target", "Interface\\Icons\\Ability_Hunter_SniperShot", "目", function()
  if not UnitExists("target") and type(TargetNearestEnemy) == "function" then
    pcall(TargetNearestEnemy)
  end
end)

-- ---------- 目按钮：在附近、面向范围内的敌人之间切换 ----------
-- 有可点名牌的客户端（FrameXMLMobile）按“屏幕距离 + 朝向”排序；
-- 没有名牌就退回客户端的就近选择 + 循环。
function U.IsMeleeClass()
  local c = U.PlayerClass and U.PlayerClass() or ""
  local melee = {
    ["战士"] = true, ["warrior"] = true,
    ["盗贼"] = true, ["rogue"] = true,
    ["圣骑士"] = true, ["paladin"] = true,
  }
  return melee[c] == true
end

-- 距离上限：能用 CheckInteractDistance 就按档位判断，拿不到距离的客户端返回 true
function U.InTargetRange(unit)
  if type(CheckInteractDistance) ~= "function" then return true end
  local melee = U.IsMeleeClass and U.IsMeleeClass()
  local ok
  if melee then
    -- 客户端只给 5/10/11/28 这几档，近战取 28 档（20 在 10~28 之间，无法精确）
    ok = CheckInteractDistance(unit, 4)   -- 28 码档（客户端没有 20 码这一档）
  else
    ok = CheckInteractDistance(unit, 1)   -- 约 28 码
  end
  return ok and true or false
end

function U.FrontTargets()
  local list = {}
  local i
  for i = 1, 40 do
    local p = G("NamePlate" .. i)
    if p and p.unit and p.IsShown and p:IsShown() then
      local u = p.unit
      local can = (type(UnitCanAttack) == "function") and select(2, pcall(UnitCanAttack, "player", u))
      local dead = (type(UnitIsDead) == "function") and select(2, pcall(UnitIsDead, u))
      local near = true
      if CheckInteractDistance and pcall and select then
        local okr, r = pcall(U.InTargetRange, u)
        if okr then near = r end
      end
      if can and not dead and near then
        local cx, cy = p:GetCenter()
        if cx and cy then
          list[#list + 1] = { unit = u, x = cx, y = cy }
        end
      end
    end
  end
  if #list == 0 then return list end
  local sw, sh = U.VisibleRect()
  sw = sw or 1024
  sh = sh or 768
  local melee = U.IsMeleeClass and U.IsMeleeClass()
  local i2
  for i2 = 1, #list do
    local e = list[i2]
    local dx = e.x - sw / 2
    local dy = e.y - sh / 2
    -- 纵向：越靠屏幕下沿越近（贴脸），越靠上越远
    local closeness = dy / (sh / 2)          -- -1 顶部(远) .. 1 底部(贴脸)
    local facing = math.abs(dx) / (sw / 2)   -- 0 正中 .. 1 边缘
    if melee then
      -- 近战：先比距离（越近越靠前），再比面向
      e.front = facing <= 0.55
      e.score = (0.6 - closeness) * 100 + facing * 30
    else
      -- 远程：面向内 > 有距离（不贴脸） > 居中
      e.front = facing <= 0.30
      local score = facing * 100
      if not e.front then score = score + 60 end
      if closeness > 0.35 then
        score = score + 80                                   -- 贴脸：猎人有死区
      elseif closeness < -0.9 then
        score = score + 25                                   -- 太远（顶到屏幕外）
      end
      e.score = score
    end
  end
  table.sort(list, function(a, b)
    if a.front ~= b.front then return a.front end
    return a.score < b.score
  end)
  return list
end

function U.TargetKey(u)
  u = u or "target"
  if type(UnitGUID) == "function" then
    local g = UnitGUID(u)
    if g then return g end
  end
  if type(UnitName) == "function" then return UnitName(u) end
end

function U.TargetLockVisual()
  local b = G("AIbarUtiltarget")
  local btn = b and b.btn
  if not btn then return end
  if btn.label and btn.label.SetText then
    pcall(btn.label.SetText, btn.label, U.L(U.lockedTarget and "锁" or "目"))
  end
  if btn.frameArt and btn.frameArt.SetVertexColor then
    if U.lockedTarget then
      pcall(btn.frameArt.SetVertexColor, btn.frameArt, 1, 0.35, 0.25)
    else
      pcall(btn.frameArt.SetVertexColor, btn.frameArt, 1, 1, 1)
    end
  end
end

-- 屏幕中间的一句话提示（2 秒后自己消失），用在锁定这类一次性反馈上
do
  local f = CreateFrame("Frame", "AIbarToast", UIParent)
  f:SetWidth(140)
  f:SetHeight(30)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 120)
  if f.SetFrameStrata then f:SetFrameStrata("DIALOG") end
  -- 不要背景框：只飘一行字
  local txt = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  txt:SetPoint("CENTER", f, "CENTER", 0, 0)
  txt:SetText("")
  if txt.SetAlpha then pcall(txt.SetAlpha, txt, 0.8) end
  if txt.SetTextColor then pcall(txt.SetTextColor, txt, 1, 0.9, 0.62) end
  f.txt = txt
  local left = 0
  f:SetScript("OnUpdate", function()
    left = left - (arg1 or 0)
    if left <= 0 then f:Hide() end
  end)
  f:Hide()
  function U.Toast(msg, secs)
    if not msg or msg == "" then return end
    txt:SetText(msg)
    local w = txt.GetStringWidth and txt:GetStringWidth()
    if type(w) ~= "number" then w = 140 end
    f:SetWidth(math.max(120, w + 28))
    left = tonumber(secs) or 2
    f:Show()
  end
end

-- 只有玩家自己长按 锁定/解锁 才弹提示；目标死亡/丢失的自动解锁不弹
function U.ToggleTargetLock()
  if U.lockedTarget then
    U.lockedTarget = nil
    if U.Toast then pcall(U.Toast, U.L("已解锁"), 2) end
  elseif type(UnitExists) == "function" and UnitExists("target") then
    U.lockedTarget = U.TargetKey("target")
    if U.Toast then pcall(U.Toast, U.L("目标已锁定"), 2) end
  end
  U.TargetLockVisual()
end

function U.DoTargetAct()
  -- 锁定目标：只要还活着且是敌人，就不切换
  if U.lockedTarget then
    local same = false
    if type(UnitExists) == "function" and UnitExists("target") then
      same = (U.TargetKey("target") == U.lockedTarget)
    end
    local dead = (type(UnitIsDead) == "function") and UnitIsDead("target")
    local can = (type(UnitCanAttack) == "function") and UnitCanAttack("player", "target")
    if same and not dead and can then return end
    U.lockedTarget = nil
    U.TargetLockVisual()
  end
  -- 当前目标死亡 / 友善 / 不存在时，都视为“需要重新选目标”
  local valid = false
  if type(UnitExists) == "function" and UnitExists("target") then
    local canAtk = (type(UnitCanAttack) == "function") and UnitCanAttack("player", "target")
    local dead = (type(UnitIsDead) == "function") and UnitIsDead("target")
    valid = canAtk and not dead
  end
  local list = U.FrontTargets()
  if #list > 0 then
    if not valid then
      if type(TargetUnit) == "function" then pcall(TargetUnit, list[1].unit) end
      return
    end
    local cur = (type(UnitGUID) == "function") and UnitGUID("target") or nil
    local idx
    local i
    for i = 1, #list do
      local g = (type(UnitGUID) == "function") and UnitGUID(list[i].unit) or nil
      if cur and g and g == cur then idx = i break end
    end
    local pick
    if idx and idx < #list then
      pick = list[idx + 1]
    else
      pick = list[1]
    end
    if pick and type(TargetUnit) == "function" then
      pcall(TargetUnit, pick.unit)
      return
    end
  end
  if type(TargetNearestEnemy) ~= "function" then return end
  local hasT = (type(UnitExists) == "function") and UnitExists("target")
  if not hasT then
    pcall(TargetNearestEnemy)
    -- 最近的也不在距离内就别选
    if type(UnitExists) == "function" and UnitExists("target") and not U.InTargetRange("target") then
      if type(ClearTarget) == "function" then pcall(ClearTarget) end
    end
    return
  end
  local before = (type(UnitGUID) == "function" and UnitGUID("target")) or (UnitName and UnitName("target"))
  local i
  for i = 1, 6 do
    pcall(TargetNearestEnemy)
    local after = (type(UnitGUID) == "function" and UnitGUID("target")) or (UnitName and UnitName("target"))
    if after ~= before then return end
  end
  if type(ClearTarget) == "function" then pcall(ClearTarget) end
  pcall(TargetNearestEnemy)
end

-- 目标丢失/死亡/变友善时自动解除锁定
do
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "PLAYER_TARGET_CHANGED")
  ev:SetScript("OnEvent", function()
    if not U.lockedTarget then return end
    local ok = (type(UnitExists) == "function") and UnitExists("target")
    local same = ok and (U.TargetKey("target") == U.lockedTarget)
    local dead = (type(UnitIsDead) == "function") and ok and UnitIsDead("target")
    local can = (type(UnitCanAttack) == "function") and ok and UnitCanAttack("player", "target")
    if (not ok) or (not same) or dead or (not can) then
      U.lockedTarget = nil
      if U.TargetLockVisual then pcall(U.TargetLockVisual) end
    end
  end)
end

do
  local btn = boxTarget.btn
  local pressAt, suppress = nil, false
  btn:RegisterForClicks("LeftButtonUp")
  btn:SetScript("OnMouseDown", function() pressAt = GetTime() end)
  btn:SetScript("OnMouseUp", function() pressAt = nil end)
  btn:SetScript("OnLeave", function() pressAt = nil end)
  btn:SetScript("OnHide", function() pressAt = nil end)
  btn:SetScript("OnUpdate", function()
    if pressAt and type(IsMouseButtonDown) == "function" then
      local okd, down = pcall(IsMouseButtonDown, "LeftButton")
      if okd and not down then pressAt = nil end   -- 在按钮外松手也要取消长按
    end
    if pressAt and (GetTime() - pressAt) >= 0.5 then
      pressAt = nil
      suppress = true
      U.ToggleTargetLock()
    end
  end)
  btn:SetScript("OnClick", function()
    if suppress then suppress = false return end
    U.Flash(btn)
    U.DoTargetAct()
  end)
end

-- ---------- 职业资源监控（模块化） ----------
local resF = lowFrame(CreateFrame("Frame", "AIbarRes", UIParent))
resF:SetFrameStrata("BACKGROUND")
resF:SetWidth(200)
resF:SetHeight(90)
resF:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 400)
resF:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 10,
  insets = { left = 3, right = 3, top = 3, bottom = 3 },
})
resF:SetBackdropColor(0.06, 0.06, 0.06, 0.85)
resF:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)

local powerBg = resF:CreateTexture(nil, "BACKGROUND")
powerBg:SetTexture(0.15, 0.15, 0.15, 0.8)

local powerBar = resF:CreateTexture(nil, "ARTWORK")
powerBar:SetHeight(12)
powerBar:SetWidth(10)
powerBar:SetTexture(0.35, 0.75, 0.45, 0.85)

local pips, pipBgs = {}, {}
local pi
for pi = 1, 5 do
  local bg = resF:CreateTexture(nil, "OVERLAY")
  bg:SetWidth(34); bg:SetHeight(14)
  bg:SetTexture(0.85, 0.68, 0.25, 0.95)
  pipBgs[pi] = bg

  local t = resF:CreateTexture(nil, "OVERLAY")
  t:SetWidth(32); t:SetHeight(12)
  t:SetTexture(0.18, 0.18, 0.18, 0.9)
  pips[pi] = t
end

local selfBg = resF:CreateTexture(nil, "BACKGROUND")
selfBg:SetWidth(150); selfBg:SetHeight(11)
selfBg:SetTexture(0.15, 0.15, 0.15, 0.8)
local selfBar = resF:CreateTexture(nil, "ARTWORK")
selfBar:SetHeight(11); selfBar:SetWidth(10)
selfBar:SetTexture(0.25, 0.80, 0.35, 0.95)

local targetBg = resF:CreateTexture(nil, "BACKGROUND")
targetBg:SetWidth(150); targetBg:SetHeight(11)
targetBg:SetTexture(0.15, 0.15, 0.15, 0.8)
local targetBar = resF:CreateTexture(nil, "ARTWORK")
targetBar:SetHeight(11); targetBar:SetWidth(10)
targetBar:SetTexture(0.90, 0.30, 0.25, 0.95)

local shardBg = resF:CreateTexture(nil, "BACKGROUND")
shardBg:SetWidth(150); shardBg:SetHeight(14)
shardBg:SetTexture(0.15, 0.15, 0.15, 0.8)
local shardBar = resF:CreateTexture(nil, "ARTWORK")
shardBar:SetHeight(14); shardBar:SetWidth(10)
shardBar:SetTexture(0.60, 0.35, 0.85, 0.95)
-- 碎片固定在条子顶上显示 “12/20”
resF.shardTxt = resF:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
resF.shardTxt:SetPoint("CENTER", shardBg, "CENTER", 0, 0)
resF.shardTxt:SetTextColor(1, 1, 1)
pcall(function()
  local f = resF.shardTxt:GetFont()
  if f then resF.shardTxt:SetFont(f, 10, "OUTLINE") end
end)
resF.shardTxt:Hide()
local petBg = resF:CreateTexture(nil, "BACKGROUND")
petBg:SetWidth(150); petBg:SetHeight(11)
petBg:SetTexture(0.15, 0.15, 0.15, 0.8)
local petBar = resF:CreateTexture(nil, "ARTWORK")
petBar:SetHeight(11); petBar:SetWidth(10)
petBar:SetTexture(0.85, 0.65, 0.20, 0.95)

-- 平砍计时：进入战斗/每次挥砍都重置起点；用实测的两次挥砍间隔当周期
local swingT, swingOn, swingSpeed, gotHitAt = 0, false, nil, nil
-- 战斗数据记忆：上次学到的两只手攻速，登录后先用着，打起来再修正
if tonumber(DB.swSpM) then swingSpeed = tonumber(DB.swSpM) end
if tonumber(DB.swSpO) then U.swOffSp = tonumber(DB.swSpO) end
-- 客户端有“开始攻击”事件时，命中事件只用于测速，不再重置起点（标志挂在 U 上，主块 local 已满）
local swingCount, swingSource = 0, "-"
-- 最近 5 次挥砍间隔，用来实测人物攻速（比 UnitAttackSpeed 可靠）
local swingIv, swingIvN = {}, 0
local function pushInterval(iv)
  swingIvN = swingIvN + 1
  swingIv[(swingIvN - 1) % 5 + 1] = iv
  local sum, cnt, i = 0, 0
  for i = 1, 5 do
    local v = swingIv[i]
    if v then sum = sum + v; cnt = cnt + 1 end
  end
  if cnt > 0 then swingSpeed = sum / cnt end
end
local swingEv = CreateFrame("Frame")
swingEv:RegisterEvent("PLAYER_ENTER_COMBAT")
swingEv:RegisterEvent("PLAYER_LEAVE_COMBAT")
swingEv:RegisterEvent("UNIT_ATTACK")
swingEv:RegisterEvent("CHAT_MSG_COMBAT_SELF_HITS")
swingEv:RegisterEvent("CHAT_MSG_COMBAT_SELF_MISSES")
swingEv:SetScript("OnEvent", function()
  if event == "PLAYER_LEAVE_COMBAT" then
    swingOn = false
    swingT = GetTime()
    -- 记下这次战斗学到的攻速，下次登录直接用
    if swingSpeed and swingSpeed > 0.5 and swingSpeed < 5 then DB.swSpM = swingSpeed end
    if U.swOffSp and U.swOffSp > 0.5 and U.swOffSp < 5 then DB.swSpO = U.swOffSp end
    return
  end
  if event == "UNIT_ATTACK" then
    -- 全单位的攻击事件，别被目标的攻击重置
    if arg1 ~= nil and arg1 ~= "player" then return end
    -- 刚出现过命中/未命中事件时忽略"开始攻击"，否则同一刀会被重置两次；
  elseif event == "CHAT_MSG_COMBAT_SELF_HITS" or event == "CHAT_MSG_COMBAT_SELF_MISSES" then
    gotHitAt = GetTime()
  end
  local now = GetTime()
  -- 攻速：优先客户端值（含加速），拿不到用实测
  local sp = swingSpeed or 2
  if type(UnitAttackSpeed) == "function" then
    local oks, v = pcall(UnitAttackSpeed, "player")
    if oks and type(v) == "number" and v > 0.5 and v < 5 then sp = v end
  end
  local isHit = (event == "CHAT_MSG_COMBAT_SELF_HITS" or event == "CHAT_MSG_COMBAT_SELF_MISSES")
  -- 技能命中也走 CHAT_MSG_COMBAT_SELF_HITS：有“开始攻击”事件时，命中一律不当作新的一刀
  -- （否则中途放技能会把计时条重置，看起来条还没走完就砍出去了）
  if event == "UNIT_ATTACK" then U.unitAtkSeen = true U.lastAtkAt = now end
  -- 按“下一刀最接近现在”的武器归属（每把武器各自记 time）
  if not (U.wpnList and #U.wpnList > 0) then
    if isHit and U.unitAtkSeen and (now - (U.lastAtkAt or 0)) < sp * 1.8 then return end
    if swingOn and now - swingT < 0.3 then return end
    swingT, swingOn = now, true
    swingCount = swingCount + 1
    return
  end
  -- 归属：
  --  UNIT_ATTACK（近战挥砍）只分给 16/17，优先最久没动的那把；
  --  命中事件（远程自动射击走这里）挑离“下一刀预测”最近的那把，离太远当作技能命中忽略。
  local bi, bw
  if isHit then
    local bestErr
    for bi = 1, #U.wpnList do
      local sl2 = U.wpnList[bi]
      local w2 = U.wpn[sl2]
      if w2 then
        local spd2 = w2.eff or w2.spd or 2
        local err
        if not w2.last or w2.last <= 0 then
          err = 0                       -- 还没打过：第一发算它
        else
          err = math.abs(now - (w2.last + spd2))
        end
        if err <= spd2 * 0.35 and (not bestErr or err < bestErr
           or (err == bestErr and sl2 == 18)) then
          bestErr, bw = err, w2
        end
      end
    end
    if not bw then return end     -- 技能命中，忽略
    if now - bw.last < 0.25 then return end
  else
    -- 近战挥砍：选“这次间隔最接近它自己攻速”的那把，
    -- 不能用“最久没动”或“离预测最近”——前者会两边轮流抢事件，后者会饿死副手
    -- 还有没动过的近战武器，且这次事件明显早于已动那把手的一刀 → 算给新武器（副手第一刀）
    local startedLast
    for bi = 1, #U.wpnList do
      local sl2 = U.wpnList[bi]
      local w2 = U.wpn[sl2]
      if w2 and sl2 ~= 18 and w2.last and w2.last > 0 then
        if not startedLast or w2.last > startedLast then startedLast = w2.last end
      end
    end
    if startedLast then
      for bi = 1, #U.wpnList do
        local sl2 = U.wpnList[bi]
        local w2 = U.wpn[sl2]
        if w2 and sl2 ~= 18 and (not w2.last or w2.last <= 0) then
          if now - startedLast < (w2.eff or w2.spd or 2) * 0.85 then
            bw = w2
            bw.last = now
            swingCount = swingCount + 1
            return
          end
        end
      end
    end
    local bs
    for bi = 1, #U.wpnList do
      local sl2 = U.wpnList[bi]
      local w2 = U.wpn[sl2]
      if w2 and sl2 ~= 18 then         -- 远程不响应近战挥砍事件
        local since
        if not w2.last or w2.last <= 0 then
          since = nil                  -- 还没动过：留给第一刀单独处理
        else
          since = now - w2.last
          if since < 0.25 then since = nil end
        end
        if since then
          local eff = w2.eff or w2.spd or 2
          local score = math.abs(since - eff)
          if not bs or score < bs then bs, bw = score, w2 end
        end
      end
    end
    if not bw then
      -- 都没动过：给第一把（主手）
      for bi = 1, #U.wpnList do
        local sl2 = U.wpnList[bi]
        if sl2 ~= 18 and U.wpn[sl2] and (not U.wpn[sl2].last or U.wpn[sl2].last <= 0) then
          bw = U.wpn[sl2]
          break
        end
      end
    end
    if not bw then return end
  end
  do
    local prev = bw.last
    bw.last = now
    if prev and prev > 0 then U.WpnLearn(bw, now - prev) end
  end
  -- 双持同时挥砍时客户端可能只报一条事件：另一把如果也到点了，一起重置
  if not isHit then
    local k2
    for k2 = 1, #U.wpnList do
      local sl2 = U.wpnList[k2]
      local w2 = U.wpn[sl2]
      if w2 and w2 ~= bw and sl2 ~= 18 and w2.last and w2.last > 0 then
        local eff2 = w2.eff or w2.spd or 2
        if now - w2.last >= eff2 * 0.9 then
          local pv = w2.last
          w2.last = now
          if pv > 0 then U.WpnLearn(w2, now - pv) end
        end
      end
    end
  end
  swingCount = swingCount + 1
end)

function U.SwingCount() return swingCount end

local swingBg = resF:CreateTexture(nil, "BACKGROUND")
swingBg:SetWidth(150); swingBg:SetHeight(10)
swingBg:SetTexture(0.15, 0.15, 0.15, 0.8)
local swingBar = resF:CreateTexture(nil, "ARTWORK")
swingBar:SetHeight(10); swingBar:SetWidth(10)
swingBar:SetTexture(1, 1, 1, 0.95)

-- 副手/远程各一条，同样是资源条里的一行
U.sw2bg = resF:CreateTexture(nil, "BACKGROUND")
U.sw2bg:SetWidth(150); U.sw2bg:SetHeight(10)
U.sw2bg:SetTexture(0.15, 0.15, 0.15, 0.8)
U.sw2bar = resF:CreateTexture(nil, "ARTWORK")
U.sw2bar:SetHeight(10); U.sw2bar:SetWidth(10)
U.sw2bar:SetTexture(0.75, 0.85, 1, 0.95)
U.sw3bg = resF:CreateTexture(nil, "BACKGROUND")
U.sw3bg:SetWidth(150); U.sw3bg:SetHeight(10)
U.sw3bg:SetTexture(0.15, 0.15, 0.15, 0.8)
U.sw3bar = resF:CreateTexture(nil, "ARTWORK")
U.sw3bar:SetHeight(10); U.sw3bar:SetWidth(10)
U.sw3bar:SetTexture(1, 0.85, 0.6, 0.95)
U.swBars = { swingBar, U.sw2bar, U.sw3bar }

local DEFAULT_ORDER = { "power", "swing", "swing2", "swing3", "combo", "self", "target", "pet", "shard" }
local DEFAULT_H = { power = 12, swing = 10, swing2 = 10, swing3 = 10, combo = 14, self = 11, target = 11, pet = 11, shard = 14 }

function U.FixResData()
  if type(DB.resOrder) ~= "table" or #DB.resOrder < 7 then
    DB.resOrder = {}
    local i
    for i = 1, #DEFAULT_ORDER do DB.resOrder[i] = DEFAULT_ORDER[i] end
  end
  -- 老存档没有新增的行：补到 swing 后面，保持用户原有顺序
  do
    local have, k
    have = {}
    for k = 1, #DB.resOrder do have[DB.resOrder[k]] = true end
    for k = 1, #DEFAULT_ORDER do
      local key = DEFAULT_ORDER[k]
      if not have[key] then
        local pos = #DB.resOrder + 1
        if key == "swing2" or key == "swing3" then pos = 2 end
        table.insert(DB.resOrder, pos, key)
      end
    end
  end
  if type(DB.resH) ~= "table" then DB.resH = {} end
  local k, v
  for k, v in pairs(DEFAULT_H) do
    if type(DB.resH[k]) ~= "number" then DB.resH[k] = v end
  end
end

-- 每条资源条的数字文字（“文”开关控制）
U.resTxtFS = {}
do
  local keys = { "power", "swing", "self", "target", "pet", "shard" }
  local bgs = { power = powerBg, swing = swingBg, self = selfBg,
                target = targetBg, pet = petBg, shard = shardBg }
  local i
  for i = 1, #keys do
    local k = keys[i]
    local bg = bgs[k]
    if bg then
      local fs = resF:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      fs:SetPoint("CENTER", bg, "CENTER", 0, 0)
      if fs.SetTextColor then fs:SetTextColor(1, 1, 1) end
      if fs.SetFont then pcall(function()
        local f, sz = fs:GetFont()
        if f then fs:SetFont(f, 10, "OUTLINE") end
      end) end
      fs:Hide()
      fs.__bg = bg
      U.resTxtFS[k] = fs
    end
  end
end

function U.FitResTextFont(fs, h)
  if not fs or not fs.GetFont then return end
  local ok, f = pcall(fs.GetFont, fs)
  if not ok or type(f) ~= "string" then return end
  -- 不加描边：描边会把小字糊成一团，按条高直接给足字号更清楚
  -- 比条高大 2 号：资源条数字再放大两个字号
  local size = math.max(11, math.floor((tonumber(h) or 12)) + 2)
  pcall(fs.SetFont, fs, f, size)
end

local BGS = { power = powerBg, swing = swingBg, swing2 = U.sw2bg, swing3 = U.sw3bg,
  self = selfBg, target = targetBg, pet = petBg, shard = shardBg }
local BARS = { power = powerBar, swing = swingBar, swing2 = U.sw2bar, swing3 = U.sw3bar,
  self = selfBar, target = targetBar, pet = petBar, shard = shardBar }

-- ---------- 主手/副手/远程：按装备的武器各画一条 ----------
U.wpn = {}
U.wpnList = {}

U.wpnInfo = {}

function U.WpnTooltipSpeed(slot)
  if type(GameTooltip) ~= "table" or type(GameTooltip.SetInventoryItem) ~= "function" then return nil, false end
  pcall(GameTooltip.SetOwner, GameTooltip, UIParent, "ANCHOR_NONE")
  local okc = pcall(GameTooltip.SetInventoryItem, GameTooltip, "player", slot)
  if not okc then return nil, false end
  -- 一次遍历同时取「速度」和「是不是盾牌/副手物品」，别为两件事各建一遍提示
  local left, right = {}, {}
  local notWeapon = false
  local i
  for i = 1, 24 do
    local l = _G["GameTooltipTextLeft" .. i]
    local r = _G["GameTooltipTextRight" .. i]
    local lt = l and l.GetText and l:GetText()
    local rt = r and r.GetText and r:GetText()
    left[i], right[i] = lt, rt
    if type(lt) == "string" then
      if string.find(lt, "盾牌", 1, true) or string.find(lt, "Shield", 1, true)
         or string.find(lt, "副手物品", 1, true) or string.find(lt, "Off Hand", 1, true)
         or string.find(lt, "Holdable", 1, true) then
        notWeapon = true
      end
    end
  end
  local function numOf(txt)
    local v = tonumber(string.match(txt or "", "(%d+%.%d+)")) or tonumber(string.match(txt or "", "(%d+)"))
    if v and v >= 0.3 and v <= 6 then return v end
    return nil
  end
  local spd
  for i = 1, 24 do
    local lt, rt = left[i], right[i]
    local isSpeed = false
    if type(lt) == "string" and (string.find(lt, "速度", 1, true) or string.find(lt, "Speed", 1, true)) then isSpeed = true end
    if type(rt) == "string" and (string.find(rt, "速度", 1, true) or string.find(rt, "Speed", 1, true)) then isSpeed = true end
    if isSpeed then
      spd = numOf(lt) or numOf(rt) or numOf(left[i + 1]) or numOf(right[i + 1])
      if spd then break end
    end
  end
  pcall(GameTooltip.Hide, GameTooltip)
  return spd, notWeapon
end

function U.ScanWeapons(force)
  local sig = ""
  if type(GetInventoryItemLink) == "function" then
    local s1
    for s1 = 16, 18 do
      local lk = GetInventoryItemLink("player", s1)
      if lk == nil then lk = "" end
      sig = sig .. lk .. "|"
    end
  end
  if not force and sig ~= "" and sig == U.wpnSig then
    -- 装备没变：只更新攻速（战斗中学到的值）
    local i0
    for i0 = 1, #(U.wpnList or {}) do
      local w0 = U.wpn[U.wpnList[i0]]
      local d0 = DB.swSpd and DB.swSpd[U.wpnList[i0]]
      if w0 and d0 then w0.spd = d0 w0.eff = d0 end
    end
    return
  end
  U.wpnSig = sig
  U.wpn = {}
  U.wpnList = {}
  local slots = { 16, 17, 18 }
  local base
  local i
  for i = 1, #slots do
    local sl = slots[i]
    local link
    if type(GetInventoryItemLink) == "function" then link = GetInventoryItemLink("player", sl) end
    if link then
      local info = U.wpnInfo[link]
      if not info then
        local spd0, nw0 = U.WpnTooltipSpeed(sl)
        info = { spd = spd0, notWeapon = nw0 }
        -- 读到速度才缓存；读不到的下次再试（提示可能是延迟加载的）
        if spd0 or nw0 then U.wpnInfo[link] = info end
      end
      local spd, notWeapon = info.spd, info.notWeapon
      local guessed = false
      if not spd then spd = tonumber(DB.swSpd[sl]) end
      -- 这个客户端的物品提示不一定写「速度」：所有武器都用客户端攻速兜底，
      -- 之后靠实际挥砍间隔学习修正（盾牌/副手物品直接不算）
      local ua0
      if type(UnitAttackSpeed) == "function" then
        local ok0, v0 = pcall(UnitAttackSpeed, "player")
        if ok0 and type(v0) == "number" and v0 > 0.3 and v0 < 6 then ua0 = v0 end
      end
      if not spd then spd = ua0 guessed = true end
      if (not notWeapon) and spd and spd > 0.3 and spd < 6 then
        U.wpn[sl] = { spd = spd, last = 0, eff = spd, slot = sl, guessed = guessed }
        U.wpnList[#U.wpnList + 1] = sl
        DB.swSpd[sl] = spd
        if sl == 16 then base = spd end
      end
    end
  end
  -- 急速系数：客户端攻速 / 主手面板速度
  local ua
  if type(UnitAttackSpeed) == "function" then
    local ok, v = pcall(UnitAttackSpeed, "player")
    if ok and type(v) == "number" and v > 0.3 and v < 6 then ua = v end
  end
  local mul = 1
  if base and ua then
    local m = ua / base
    if m > 0.4 and m < 1.6 then mul = m end
  end
  for i = 1, #U.wpnList do
    local sl = U.wpnList[i]
    local w = U.wpn[sl]
    w.eff = (sl == 16 and ua) or (w.spd * mul)
  end
end

-- 实际攻速学习：用两次挥砍的真实间隔修正（提示没写速度时全靠它）
function U.WpnLearn(w, iv)
  if not w or not iv then return end
  if iv < 0.4 or iv > 6 then return end
  local eff = w.eff or w.spd or 2
  -- 速度是猜来的（提示没写）时放宽，并且第一次就直接采用实测值
  if w.guessed then
    if math.abs(iv - eff) > eff * 0.7 then return end
    w.spd = iv
    w.guessed = false
  else
    if math.abs(iv - eff) > eff * 0.35 then return end
    w.spd = (w.spd or eff) * 0.7 + iv * 0.3
  end
  w.eff = w.spd
  w.spd = math.max(0.4, math.min(6, w.spd))
  DB.swSpd = DB.swSpd or {}
  DB.swSpd[w.slot] = w.spd
end

function U.WpnActive(slot)
  return U.wpn and U.wpn[slot] ~= nil
end

do
  local ev = CreateFrame("Frame")
  pcall(ev.RegisterEvent, ev, "PLAYER_EQUIPMENT_CHANGED")
  pcall(ev.RegisterEvent, ev, "UNIT_INVENTORY_CHANGED")
  ev:SetScript("OnEvent", function()
    if event == "UNIT_INVENTORY_CHANGED" and arg1 and arg1 ~= "player" then return end
    if U.ScanWeapons then pcall(U.ScanWeapons) end
    if U.LayoutRes then pcall(U.LayoutRes) end
  end)
end

function U.LayoutRes()
  U.FixResData()
  local W = (DB.resWidth or 200) * FS()
  local barW = W - 10
  resF:SetWidth(W)

  local order = DB.resOrder or DEFAULT_ORDER
  local H = DB.resH or {}
  local cls = U.PlayerClass()
  local y = -4
  local on = {
    power = DB.resPower,
    swing = DB.resSwing,
    swing2 = DB.resSwing and DB.resSwing2 ~= false and U.WpnActive(17),
    swing3 = DB.resSwing and DB.resSwing3 ~= false and U.WpnActive(18),
    combo = DB.resCombo and (cls == "rogue" or cls == "druid"),
    self = DB.resSelf,
    target = DB.resTarget and UnitExists("target") and true or false,
    pet = DB.resPet and UnitExists("pet") and true or false,
    shard = DB.resShard and cls == "warlock",
  }

  local swTop, swBot
  local i, j
  for i = 1, #order do
    local k = order[i]
    local h = H[k] or 12
    if k == "swing" or k == "swing2" or k == "swing3" then
      if h < 4 then h = 4 elseif h > 10 then h = 10 end
    elseif h < 12 then
      h = 12
    end
    local bg, bar = BGS[k], BARS[k]
    if on[k] then
      if k == "swing" or k == "swing2" or k == "swing3" then
        if not swTop then swTop = y end
        swBot = y - h - 4
      end
      if k == "shard" and resF.shardTxt then U.FitResTextFont(resF.shardTxt, h) end
      if k == "combo" then
        -- 5 段 + 4 个 6px 间隔正好铺满整条
        local gap = 6
        local pw = math.max(6, math.floor((barW - gap * 4) / 5))
        local step = pw + gap
        for j = 1, 5 do
          local ox = 5 + (j - 1) * step
          pipBgs[j]:Show()
          pipBgs[j]:SetWidth(pw); pipBgs[j]:SetHeight(h)
          pipBgs[j]:ClearAllPoints()
          pipBgs[j]:SetPoint("TOPLEFT", resF, "TOPLEFT", ox, y)
          pips[j]:Show()
          pips[j]:SetWidth(pw - 2); pips[j]:SetHeight(h - 2)
          pips[j]:ClearAllPoints()
          pips[j]:SetPoint("TOPLEFT", resF, "TOPLEFT", ox + 1, y - 1)
        end
      else
        if bg then
          bg:Show()
          bg:SetWidth(barW); bg:SetHeight(h)
          bg:ClearAllPoints(); bg:SetPoint("TOPLEFT", resF, "TOPLEFT", 5, y)
          if U.resTxtFS and U.resTxtFS[k] then U.FitResTextFont(U.resTxtFS[k], h) end
        end
        if bar then
          bar:Show()
          bar:SetHeight(h)
          bar:ClearAllPoints(); bar:SetPoint("TOPLEFT", resF, "TOPLEFT", 5, y)
        end
      end
      y = y - h - 4
    else
      if bar then bar:Hide() end
      if bg then bg:Hide() end
      if k == "combo" then
        for j = 1, 5 do pips[j]:Hide(); pipBgs[j]:Hide() end
      end
    end
  end

  -- 三条计时条和上下其他行之间用横线分开（不加外框、不改行距）
  local sb = U.swBox
  if not sb then
    sb = {}
    sb.top = resF:CreateTexture(nil, "BORDER")
    sb.bot = resF:CreateTexture(nil, "BORDER")
    local function edge(t) t:SetTexture(0.62, 0.54, 0.34, 0.75) end
    edge(sb.top); edge(sb.bot)
    U.swBox = sb
  end
  local function showBox(onb)
    if onb then sb.top:Show() sb.bot:Show() else sb.top:Hide() sb.bot:Hide() end
  end
  if swTop then
    local top = swTop + 2
    local bot = swBot - 2
    sb.top:ClearAllPoints()
    sb.top:SetPoint("TOPLEFT", resF, "TOPLEFT", 3, top)
    sb.top:SetWidth(W - 6); sb.top:SetHeight(1)
    sb.bot:ClearAllPoints()
    sb.bot:SetPoint("TOPLEFT", resF, "TOPLEFT", 3, bot)
    sb.bot:SetWidth(W - 6); sb.bot:SetHeight(1)
    showBox(true)
  else
    showBox(false)
  end

  resF:SetHeight(math.max(24, -y + 4))
end

-- ---------- 按钮 ------------ ---------- 按钮 ------------ ---------- 独立经验条 ----------
-- ---------- 按钮 ----------
U.buttons = {}
local cachedTex, cachedCnt, cachedMacro = {}, {}, {}

-- 清缓存时给个哨兵值：nil 表示"新的一格也是空的"，会导致图标清不掉
local function resetTexCache()
  local i
  cachedTex, cachedCnt, cachedMacro = {}, {}, {}
  for i = 1, 12 do cachedTex[i] = false end
end
local cachedCd = {}

local i
for i = 1, COUNT do
  local b = lowFrame(CreateFrame("Button", "AIbarBtn" .. i, panel))
  b.idx = i
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.icon:SetWidth(54)
  b.icon:SetHeight(54)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  b.frameArt = b:CreateTexture(nil, "OVERLAY")
  b.frameArt:SetAllPoints(b)
  b.frameArt:SetTexture(BORDER)

  b.cdArt = b:CreateTexture(nil, "ARTWORK")
  b.cdArt:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.cdArt:SetTexture(CDART)
  b.cdArt:SetWidth(48)
  b.cdArt:SetHeight(48)
  b.cdArt:Hide()

  local cdF = CreateFrame("Frame", nil, b)
  cdF:SetAllPoints(b)
  b.cd = cdF:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  b.cd:SetPoint("CENTER", cdF, "CENTER", 0, 0)
  b.cd:SetText("")
  pcall(function()
    local fn, sz = b.cd:GetFont()
    if fn then b.cd:SetFont(fn, (sz or 14) + 2, "OUTLINE") end
  end)

  b.macro = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.macro:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)

  -- 数量：用客户端里现成的大号数字字体（这个客户端不能自由改字号）
  b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
  b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)

  -- 左上角白色栏位号（小一号，避免抢数量）
  b.slotNum = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.slotNum:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -1)
  b.slotNum:SetTextColor(1, 1, 1)
  b.slotNum:SetText(tostring(i))

  b.empty = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.empty:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.empty:SetText("")
  U.AddFlash(b)


  if b.RegisterForClicks then
    pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
  end
  b:SetScript("OnMouseDown", function()
    if U.pressBlock and (U.now or 0) < U.pressBlock then return end
    U.pressT = U.now or 0
    U.pressFresh = true
    if type(IsMouseButtonDown) == "function" then
      local okd, down = pcall(IsMouseButtonDown, "LeftButton")
      if okd and down then U.mouseOK = true end
    end
    if arg1 == "LeftButton" then U.pressSlot = U.SlotOf(this.idx) end
  end)
  b:SetScript("OnClick", function()
    if U.pressBlock and (U.now or 0) < U.pressBlock then return end
    local fresh = U.pressFresh
    U.pressFresh = nil
    if this.suppress then this.suppress = nil U.pressSlot = nil return end
    if U.pressSwapped then U.pressSwapped = nil U.pressSlot = nil return end
    local btn = arg1
    if type(EVAL_RMB_BTN) == "function" then
      local okb, vb = pcall(EVAL_RMB_BTN, btn)
      if okb and type(vb) == "string" and vb ~= "" then btn = vb end
    end
    U.Flash(this)
    local a = U.SlotOf(this.idx)
    -- 锁定技能：非空格不再响应右键/长按换技能，空位照常可以加技能
    local slotEmpty = (GetActionTexture(a) == nil)
    if DB.skillLock and not slotEmpty and btn == "RightButton" then
      return
    end
    -- 右键 = 换技能。触屏客户端的"右键"是长按换算出来的，按不满 3 秒不算；
    -- 电脑端右键照旧立刻换。空槽左键也是换技能。
    if btn == "RightButton" then
      -- 触屏下按住期间客户端可能先换算成右键：按不满 3 秒就忽略，
      -- 同时保留 pressSlot，交给主循环的 3 秒计时
      if (U.pressT or 0) < (U.resumeAt or 0) then
        U.pressSlot = nil
        U.pressFresh = nil
        return
      end
      if not U.TouchMode or (fresh and ((U.now or 0) - (U.pressT or 0)) >= 3) then
        U.pressSlot = nil
        U.OpenPicker(a)
      end
      return
    end
    U.pressSlot = nil
    if GetActionTexture(a) then
      if U.AutoTarget then U.AutoTarget(a) end
      U.CastAction(a)
    else
      U.OpenPicker(a)
    end
  end)
  b:SetScript("OnEnter", function()
    local a = U.SlotOf(this.idx)
    if GetActionTexture(a) then
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:SetAction(a)
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)

  U.buttons[i] = b
end

-- ---------- 布局 ----------
local lastSkin

local function layout()
  if DB.modBar == false then
    if panel then panel:Hide() end
    return
  end
  local cfg = U.BarCfg(1)
  local cols = cfg.cols
  local slots = cfg.slots
  local m = FS()
  local icon = cfg.icon * m
  local cell = icon + cfg.gap * m
  local rows = math.ceil(slots / cols)
  panel:SetWidth(cols * cell + 4)
  panel:SetHeight(rows * cell + 4)
  local asig = DB.anchor and table.concat(DB.anchor, "|") or "default"
  if panel.__anchSig ~= asig or (panel:GetNumPoints() or 0) == 0 then
    panel.__anchSig = asig
    panel:ClearAllPoints()
    if DB.anchor then
      panel:SetPoint(DB.anchor[1], UIParent, DB.anchor[2], DB.anchor[3], DB.anchor[4])
    else
      panel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 8)
    end
  end
  local k
  for k = 1, COUNT do
    local b = U.buttons[k]
    local col = (k - 1) % cols
    -- 从下往上：第 1 格在左下角
    local row = rows - 1 - math.floor((k - 1) / cols)
    if k > slots then b:Hide() else b:Show() end
    b:SetWidth(icon)
    b:SetHeight(icon)
    b.icon:SetWidth(icon - BORD * 2)
    b.icon:SetHeight(icon - BORD * 2)
    if b.cdArt then
      b.cdArt:SetWidth(icon - BORD * 2)
      b.cdArt:SetHeight(icon - BORD * 2)
    end
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", panel, "TOPLEFT", 5 + col * cell, -(5 + row * cell))
  end
end

local function utf8sub(str, n)
  local i, count = 1, 0
  while i <= string.len(str) and count < n do
    local c = string.byte(str, i)
    if c >= 240 then i = i + 4
    elseif c >= 224 then i = i + 3
    elseif c >= 192 then i = i + 2
    else i = i + 1 end
    count = count + 1
  end
  if i > string.len(str) then return str end
  if n <= 1 then return string.sub(str, 1, i - 1) end
  return string.sub(str, 1, i - 1) .. ".."
end

-- ---------- 额外动作条 2~4（自绘，样式同第一条） ----------
U.extraBars = {}

local function makeExtraButton(parent, slot, name)
  local b = lowFrame(CreateFrame("Button", name, parent))
  b.slot = slot
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  local fr = b:CreateTexture(nil, "OVERLAY")
  fr:SetAllPoints(b); fr:SetTexture(BORDER)
  b.frameArt = fr

  b.cdArt = b:CreateTexture(nil, "ARTWORK")
  b.cdArt:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.cdArt:SetTexture(CDART)
  b.cdArt:Hide()

  local cdF = CreateFrame("Frame", nil, b)
  cdF:SetAllPoints(b)
  b.cd = cdF:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  b.cd:SetPoint("CENTER", cdF, "CENTER", 0, 0)
  b.cd:SetText("")
  pcall(function()
    local fn, sz = b.cd:GetFont()
    if fn then b.cd:SetFont(fn, (sz or 14) + 2, "OUTLINE") end
  end)
  b.cnt = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalLarge")
  b.cnt:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)

  b.slotNum = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.slotNum:SetPoint("TOPLEFT", b, "TOPLEFT", 2, -1)
  b.slotNum:SetTextColor(1, 1, 1)
  b.slotNum:SetText(tostring((b.slot - 1) % 12 + 1))
  b.empty = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.empty:SetPoint("CENTER", b, "CENTER", 0, 0)
  b.macro = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.macro:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
  U.AddFlash(b)
  if b.RegisterForClicks then
    pcall(b.RegisterForClicks, b, "LeftButtonUp", "RightButtonUp")
  end
  b:SetScript("OnMouseDown", function()
    if U.pressBlock and (U.now or 0) < U.pressBlock then return end
    U.pressT = U.now or 0
    U.pressFresh = true
    if type(IsMouseButtonDown) == "function" then
      local okd, down = pcall(IsMouseButtonDown, "LeftButton")
      if okd and down then U.mouseOK = true end
    end
    if arg1 == "LeftButton" then U.pressSlot = this.slot end
  end)
  b:SetScript("OnClick", function()
    if U.pressBlock and (U.now or 0) < U.pressBlock then return end
    local fresh = U.pressFresh
    U.pressFresh = nil
    U.pressSlot = nil
    if U.pressSwapped then U.pressSwapped = nil U.pressSlot = nil return end
    local btn = arg1
    if type(EVAL_RMB_BTN) == "function" then
      local ok, v = pcall(EVAL_RMB_BTN, btn)
      if ok and type(v) == "string" and v ~= "" then btn = v end
    end
    U.Flash(this)
    if btn == "RightButton" then
      if DB.skillLock and GetActionTexture(this.slot) then return end
      if (U.pressT or 0) < (U.resumeAt or 0) then
        U.pressSlot = nil
        U.pressFresh = nil
        return
      end
      if not U.TouchMode or (fresh and ((U.now or 0) - (U.pressT or 0)) >= 3) then
        U.pressSlot = nil
        U.OpenPicker(this.slot)
      end
      return
    end
    U.pressSlot = nil
    if not GetActionTexture(this.slot) then U.OpenPicker(this.slot); return end
    U.AutoTarget(this.slot)
    U.CastAction(this.slot)
  end)
  b:SetScript("OnEnter", function()
    GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
    GameTooltip:SetAction(this.slot)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

local function buildExtra(n)
  local fr = lowFrame(CreateFrame("Frame", "AIbarExtra" .. n, UIParent))
  fr.buttons = {}

  local h = CreateFrame("Button", "AIbarExtraHandle" .. n, fr)
  h:SetWidth(U.TouchMode and 100 or 84); h:SetHeight(U.TouchMode and 24 or 20)
  h:SetPoint("BOTTOM", fr, "TOP", 0, 2)
  h:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  h:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
  h:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)
  local ht = h:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  ht:SetPoint("CENTER", h, "CENTER")
  ht:SetText(L("拖动"))
  pcall(function()
    local fn, sz = ht:GetFont()
    if fn then ht:SetFont(fn, (sz or 12) + (U.TouchMode and 3 or 1), "OUTLINE") end
  end)
  h:Hide()
  h:Hide()
  U.MakeDraggable(fr, h, {
    canDrag = function() return DB.move end,
    drop = function(pt, relf, rp, x, y)
      -- 存成屏幕绝对坐标：之后移动动作条 1 时副条不再跟着跑
      -- 直接存当前锚点（和动作条 1 一样的存法）：不再二次换算坐标，
      -- 避免换算误差让副条被“推”到屏幕外
      DB["bar" .. n .. "Anchor"] = { pt, rp, x, y }
    end,
  })
  fr.handle = h

  local sk = lowFrame(CreateFrame("Frame", "AiBarExtraSkin" .. n, fr))
  sk:SetAllPoints(fr)
  sk:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  sk:SetBackdropColor(0, 0, 0, 0.55)
  sk:SetBackdropBorderColor(0.55, 0.45, 0.3, 0.9)
  sk:Hide()
  fr.skinF = sk
  local k
  for k = 1, COUNT do
    local slot = (n - 1) * 12 + k
    fr.buttons[k] = makeExtraButton(fr, slot, "AIbarExtra" .. n .. "B" .. k)
  end
  return fr
end

function U.ApplyExtra()
  local m = FS()

  local n
  for n = 2, 4 do
    local fr = U.extraBars[n]
    local onOff = DB["bar" .. n]
    if onOff then
      if not fr then fr = buildExtra(n); U.extraBars[n] = fr end
      local cfg = U.BarCfg(n)
      local size = cfg.icon * m
      local gap = cfg.gap * m
      local cell = size + gap
      local cols = cfg.cols
      local slots = cfg.slots
      local rows = math.ceil(slots / cols)
      if DB.modBar == false then
        fr:Hide()
      else
        fr:Show()
      end
      fr:SetWidth(cols * cell + 4)
      fr:SetHeight(rows * cell + 4)
      if not U.IsDragging(fr) then
        local anch = DB["bar" .. n .. "Anchor"]
        if anch and anch[5] == "panel" then
          anch = nil
          DB["bar" .. n .. "Anchor"] = nil
        end
        -- 尺寸也进签名：改格子大小/数量后默认叠放位置要跟着变
        local sig = (anch and table.concat(anch, "|") or ("default" .. n))
          .. "|" .. math.floor((fr:GetWidth() or 0) + 0.5) .. "x" .. math.floor((fr:GetHeight() or 0) + 0.5)
          .. "|" .. (DB.modBar == false and "h" or "s")
        if fr.__anchSig == sig and (fr:GetNumPoints() or 0) > 0 then
          sig = nil   -- 位置没变：跳过重摆
        else
          fr.__anchSig = sig
          sig = true
        end
        if sig and fr.__anchSig then
        fr:ClearAllPoints()
        if anch then
          fr:SetPoint(anch[1], UIParent, anch[2], anch[3], anch[4])
        else
          -- 默认位置：右下角往上叠，和主条互不依赖（各条自己锚在屏幕上）
          local vw, vh = U.VisibleRect()
          local stepY = fr:GetHeight() + (U.TouchMode and 26 or 22)
          fr:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -math.floor(vw * 0.08),
                      2 + (n - 1) * stepY)
        end
        end
        if DB.move then
          fr.handle:Show()
          U.PlaceHandle(fr.handle, fr)
        else
          fr.handle:Hide()
        end
        if DB.skin then fr.skinF:Show() else fr.skinF:Hide() end
      end
      local k
      for k = 1, COUNT do
        local b = fr.buttons[k]
        local col = (k - 1) % cols
        local row = rows - 1 - math.floor((k - 1) / cols)
        if k > slots then b:Hide() else b:Show() end
        b:SetWidth(size)
        b:SetHeight(size)
        b.icon:SetWidth(size - BORD * 2)
        b.icon:SetHeight(size - BORD * 2)
        if b.cdArt then
          b.cdArt:SetWidth(size - BORD * 2)
          b.cdArt:SetHeight(size - BORD * 2)
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", fr, "TOPLEFT", 5 + col * cell, -(5 + row * cell))
      end
    elseif fr then
      fr:Hide()
    end
  end
end

-- 第 2~4 条（副条）刷新。0.3 秒一次，但分两档：
--   快档（每次）：冷却数字/扇形、四态染色
--   慢档（1 秒）：图标、空格编号、宏名、物品数量
-- 图标只在换技能时变，客户端会发 ACTIONBAR_SLOT_CHANGED，事件里立刻补一次 updateExtra；
-- 所以慢档 1 秒只是兜底。空格子直接跳过可用性/距离/冷却查询（手机上最贵的一块）。
local function updateExtra()
  local now = GetTime()
  local n
  for n = 2, 4 do
    local fr = U.extraBars[n]
    if fr and fr:IsShown() then
      local k
      for k = 1, COUNT do
          local b = fr.buttons[k]
          local tex = GetActionTexture(b.slot)
          if tex ~= b.lastTex then
            b.lastTex = tex
            if tex then
              if b.__texPath ~= tex then
                b.__texPath = tex
                b.icon:SetTexture(tex)
                b.__tint = nil
              end
              b.icon:Show()
            else
              b.icon:Hide()   -- 同主条：空格子不清纹理，切回时不用重新加载
            end
          end
          local emptyTxt = ""
          if b.__emptyT ~= emptyTxt then b.__emptyT = emptyTxt; b.empty:SetText(emptyTxt) end

          if tex then
            if b.frameArt then b.frameArt:Show() end
            if b.slotNum then b.slotNum:Show() end
          elseif DB.hideEmpty then
            if b.frameArt then b.frameArt:Hide() end
            if b.slotNum then b.slotNum:Hide() end
            if b.cnt then b.cnt:SetText("") end
            if b.macro then b.macro:Hide() end
          else
            if b.frameArt then b.frameArt:Show() end
            if b.slotNum then b.slotNum:Show() end
          end

          local mt = ""
          if type(GetActionText) == "function" then
            local t = GetActionText(b.slot)
            if type(t) == "string" and t ~= "" then mt = utf8sub(t, 6) end
          end
          if DB.hideMacroName or (DB.hideEmpty and not tex) then mt = "" end
          if b.macroLast ~= mt then
            b.macroLast = mt
            b.macro:SetText(mt)
            if mt == "" then b.macro:Hide() else b.macro:Show() end
          end

          local cs = U.ActionCountText(b.slot, tex)
          if b.cntLast ~= cs then b.cntLast = cs; b.cnt:SetText(cs) end
      end
      local k
      for k = 1, COUNT do
        local b = fr.buttons[k]
        local tex = b.lastTex

        if tex then
          U.TintIcon(b, U.ActionState(b.slot, tex))
          local txt, left, du, st = U.ActionCd(b.slot, now)
          if b.__cdT ~= txt then b.__cdT = txt; b.cd:SetText(txt) end
          if left > 0 then b.__cs, b.__cd = st, du
          else b.__cs, b.__cd = nil, nil end
        else
          -- 空格子：不查 IsUsableAction / IsActionInRange / GetActionCooldown
          U.TintIcon(b, "ok")
          if b.__cdT ~= "" then b.__cdT = ""; b.cd:SetText("") end
          b.__cs, b.__cd = nil, nil
        end
      end
    end
  end
end

U.RefreshExtra = updateExtra   -- 选完技能/清空后立刻刷副条，不用等 0.3 秒节拍

local lastPage = 0

-- light=true：只换本页 12 格的图标/文字/数量，跳过宠物条、职业条、副条越界回位、
-- 拖动把手这些重排。进出潜行时用它：那一刻只需要把动作条换过来，
-- 顺手把所有组件重算一遍在手机上会明显顿一下。重排留给 2 秒的整刷。
function U.Refresh(light)
  local rt0 = GetTime()
  local an = DB.anchor
  local cfg1 = U.BarCfg(1)
  local sig = tostring(cfg1.cols) .. "x" .. tostring(cfg1.slots) .. "|" ..
              cfg1.icon .. "|" .. cfg1.gap .. "|" ..
              (an and (tostring(an[1]) .. "|" .. tostring(an[2]) .. "|" .. tostring(an[3]) .. "," .. tostring(an[4])) or "d")
  if sig ~= U.lastSig then U.lastSig = sig; layout() end

  if not light then
  if U.Geo then
    U.Geo = false
    U.ApplyExtra()
    U.ApplyRes()
    U.ApplyUtil()
  end

  -- 第 2~4 条：启动时不自动搬运。
  -- 以前这里按“越界”清档重摆，但这个客户端的坐标/屏幕尺寸经常不一致，
  -- 会被误判成越界，导致 3/4 条在登录后自己跳位置。现在只处理“坐标完全取不到”。
  local nb
  for nb = 2, 4 do
    if not U.LayoutReady then
      local fr = U.extraBars[nb]
      if fr and fr:IsShown() and DB["bar" .. nb .. "Anchor"] and not U.IsDragging(fr) then
        local L, T = fr:GetLeft(), fr:GetTop()
        if not L or not T then
          DB["bar" .. nb .. "Anchor"] = nil
          fr:ClearAllPoints()
          fr:SetPoint("BOTTOM", panel, "TOP", 0, 8 + (nb - 2) * ((fr:GetHeight() or 60) + 14))
        end
      end
    end
  end
  if DB.move then U.PlaceHandle(G("AIbarHandle"), panel) end
  if lastSkin ~= DB.skin then
    lastSkin = DB.skin
    if DB.skin then skinF:Show() else skinF:Hide() end
  end
  end
  local p = U.Page()
  if p ~= lastPage then lastPage = p; resetTexCache() end
  if U.stSkip then return end
  local base = (p - 1) * 12   -- 本页起始槽位：循环里直接算，避免 12 次 U.Page()

  local j
  for j = 1, COUNT do
    local b = U.buttons[j]
    local a = j + base
    local tex = GetActionTexture(a)
    if tex then
      -- 只有真的换了纹理才重新 SetTexture
      if b.__texPath ~= tex then
        b.__texPath = tex
        b.icon:SetTexture(tex)
        b.__tint = nil
      end
      b.icon:Show()
      if b.frameArt then b.frameArt:Show() end
      if b.slotNum then b.slotNum:Show() end
      if b.__emptyT ~= "" then b.__emptyT = ""; b.empty:SetText("") end
    else
      -- 空格子只隐藏、不清纹理：从空页（潜行第 7 页）切回来时
      -- 不用再让客户端重新加载 12 张图标，首次切回不会顿一下
      b.icon:Hide()
      if b.__emptyT ~= "" then b.__emptyT = ""; b.empty:SetText("") end
      if DB.hideEmpty then
        if b.frameArt then b.frameArt:Hide() end
        if b.slotNum then b.slotNum:Hide() end
        if b.macro then b.macro:Hide() end
        if b.count then b.count:SetText("") end
        if b.cd then b.cd:SetText("") end
      else
        if b.frameArt then b.frameArt:Show() end
        if b.slotNum and DB.showSlotNum ~= false then b.slotNum:Show() end
      end
    end
    cachedTex[j] = tex
    local txt = ""
    if type(GetActionText) == "function" then
      local t = GetActionText(a)
      if type(t) == "string" and t ~= "" then txt = utf8sub(t, 6) end
    end
    if DB.hideMacroName then txt = "" end
    if txt ~= cachedMacro[j] then
      cachedMacro[j] = txt
      b.macro:SetText(txt)
      if txt == "" then b.macro:Hide() else b.macro:Show() end
    end

    local cs = U.ActionCountText(a, tex)
    if cs ~= cachedCnt[j] then cachedCnt[j] = cs; b.count:SetText(cs) end
  end
end

local classHooked = false

-- 接管期间每个按钮的原始状态（只存父级/位置/大小/层级，不改脚本）
-- 拾取/战利品窗口：可拖动，位置存进存档；每次打开都按存档位置摆
function U.ApplyLootFrame()
  local lf = G("LootFrame")
  if not lf or type(lf.SetPoint) ~= "function" then return end
  if not U.lootHooked then
    U.lootHooked = true
    pcall(function()
      U.MakeDraggable(lf, lf, {
        drop = function(pt, relf, rp, x, y) DB.lootAnchor = { pt, rp, x, y } end,
      })
    end)
  end
  -- 客户端拾取后会自己把框摆回默认：挂个轻量 OnUpdate 持续拉回用户位置
  if not lf.__aiUpd then
    lf.__aiUpd = true
    lf.__aiT = 0
    lf:SetScript("OnUpdate", function()
      local fr = this
      if not fr or not fr:IsShown() then return end

      local a2 = DB.lootAnchor
      if type(a2) ~= "table" or not a2[1] then return end
      if U.IsDragging and U.IsDragging(fr) then return end
      local p1, r1, rp1, x1, y1 = fr:GetPoint(1)
      if p1 ~= a2[1]
         or math.abs((x1 or 0) - (a2[3] or 0)) > 1
         or math.abs((y1 or 0) - (a2[4] or 0)) > 1 then
        fr:ClearAllPoints()
        fr:SetPoint(a2[1], UIParent, a2[2], a2[3], a2[4])
      end
    end)
  end
  lf:ClearAllPoints()
  local a = DB.lootAnchor
  if a and a[1] then
    lf:SetPoint(a[1], UIParent, a[2], a[3], a[4])
  else
    lf:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 24, -140)
  end
end

-- 按钮交互动画：按下缩一下、松手回弹
local function placeUnit(box, on, anchor, defY, scale)
  if U.IsDragging(box) then return end
  local size = 64 * (scale or DB.utilScale or 1) * FS()
  box.btn:SetWidth(size)
  box.btn:SetHeight(size)
  box.btn.icon:SetWidth(size - 10)
  box.btn.icon:SetHeight(size - 10)
  if box.btn.label then
    local fsz = math.max(13, math.floor(size * 0.46))
    if box.__fsz ~= fsz then
      box.__fsz = fsz
      pcall(function()
        local fn = box.btn.label:GetFont()
        if fn then box.btn.label:SetFont(fn, fsz, "OUTLINE") end
      end)
    end
  end
  box:SetWidth(size)
  box:SetHeight(size)
  box:ClearAllPoints()
  if anchor then
    box:SetPoint(anchor[1], UIParent, anchor[2], anchor[3], anchor[4])
  else
    box:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, defY)
  end
  local cfgF = G("AIbarConfig")
  local moveShow = DB.move and cfgF and cfgF:IsShown() and DB.modUtil ~= false
  if on and DB.modUtil ~= false then
    box:Show()
    if box.SetAlpha then pcall(box.SetAlpha, box, 1) end
    if DB.move then box.handle:Show() else box.handle:Hide() end
  elseif moveShow then
    -- 移动模式下即使隐藏也半透明显示，方便拖位置（同资源条）
    box:Show()
    if box.SetAlpha then pcall(box.SetAlpha, box, 0.3) end
    box.handle:Show()
  else
    box:Hide()
    box.handle:Hide()
  end
end

function U.ApplyUtil()
  placeUnit(boxJump, DB.auxOn ~= false and DB.jumpOn ~= false, DB.jumpAnchor, 300, DB.jumpScale)
  placeUnit(boxTarget, DB.auxOn ~= false and DB.targetOn ~= false, DB.targetAnchor, 210, DB.targetScale)
end


function U.ApplyRes()
  local size = (DB.resScale or 1) * FS()
  resF:SetScale(size)
  if U.IsDragging(resF) then return end
  resF:ClearAllPoints()
  if DB.resAnchor then
    resF:SetPoint(DB.resAnchor[1], UIParent, DB.resAnchor[2], DB.resAnchor[3], DB.resAnchor[4])
  else
    resF:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 400)
  end
  U.LayoutRes()
  if resF.SetAlpha then pcall(resF.SetAlpha, resF, DB.resAlpha or 1) end
  if DB.resBg then
    resF:SetBackdropColor(0.06, 0.06, 0.06, 0.85)
    resF:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)
  else
    resF:SetBackdropColor(0, 0, 0, 0)
    resF:SetBackdropBorderColor(0, 0, 0, 0)
  end
  if not U.LayoutReady and not U.BootSkip then
    -- 同样不再按“越界”清档：坐标取不到才回默认，避免误判把用户位置冲掉
    local uw0 = (UIParent.GetWidth and UIParent:GetWidth()) or 0
    local rL, rT = resF:GetLeft(), resF:GetTop()
    if uw0 > 100 and (not rL or not rT) then
      DB.resAnchor = nil
      resF:ClearAllPoints()
      resF:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 400)
    end
  end
  local resShown = DB.resOn and (not DB.resCombatOnly or UnitAffectingCombat("player"))
  local cfgF = G("AIbarConfig")
  local moveShow = DB.move and cfgF and cfgF:IsShown() and DB.resOn and true or false
  if resShown or moveShow then
    resF:Show()
    if resF.SetAlpha then resF:SetAlpha(resShown and (DB.resAlpha or 1) or 0.3) end
  else
    resF:Hide()
  end
  if resF.EnableMouse then pcall(resF.EnableMouse, resF, DB.move and true or false) end
  if not resF.__hooked then
    resF.__hooked = true
    U.MakeDraggable(resF, resF, {
      drop = function()
        local pt, rel, rp, x, y = resF:GetPoint(1)
        if pt and x and y then DB.resAnchor = { pt, rp or pt, x, y } end
        U.ApplyRes()
      end,
    })
  end
end

local function countShards()
  local n = 0
  local bag, slot
  for bag = 0, 4 do
    for slot = 1, GetContainerNumSlots(bag) or 0 do
      local link = GetContainerItemLink(bag, slot)
      if link and (string.find(link, "item:6265", 1, true) or
                   string.find(link, "灵魂碎片", 1, true)) then n = n + 1 end
    end
  end
  return n
end

-- 职业不常变：缓存一次，省掉每次刷新的 UnitClass 调用
function U.PlayerClass()
  if U.pClass == nil then
    local _, cls = UnitClass("player")
    U.pClass = cls and string.lower(cls) or ""
  end
  return U.pClass
end

local lastTgt, lastPet
local inCombatNow = false
local shardN, shardNext = 0, 0

local function updateRes()
  if not DB.resOn then return end
  local inC = UnitAffectingCombat("player") and true or false
  -- 仅战斗显示时，显示状态和战斗状态不一致就重排（避免只在切换瞬间处理）
  if DB.resCombatOnly and inC ~= resF:IsShown() then U.ApplyRes() end
  inCombatNow = inC
  if not resF:IsShown() then return end

  local ht = UnitExists("target") and true or false
  local hp2 = UnitExists("pet") and true or false
  if ht ~= lastTgt or hp2 ~= lastPet then
    lastTgt, lastPet = ht, hp2
    U.LayoutRes()
    if resF.SetAlpha then pcall(resF.SetAlpha, resF, DB.resAlpha or 1) end
  end

  local a1, b1 = UnitPowerType("player")
  local token
  local PWR = { [0] = "MANA", [1] = "RAGE", [2] = "FOCUS", [3] = "ENERGY" }
  if type(a1) == "string" then token = a1
  elseif type(b1) == "string" then token = b1
  elseif type(a1) == "number" then token = PWR[a1] end
  if not token then token = "MANA" end

  local _, en = UnitClass("player")
  en = en and string.lower(en) or ""
  if en == "warrior" then token = "RAGE"
  elseif en == "rogue" then token = "ENERGY" end

  local barW = (DB.resWidth or 200) * FS() - 10

  if DB.resPower then
    local cur = UnitMana("player") or 0
    local max = UnitManaMax("player") or 1
    if max < 1 then max = 1 end
    local pct = cur / max
    if pct < 0 then pct = 0 elseif pct > 1 then pct = 1 end
    local pw = math.max(4, barW * pct)
    if powerBar.__last ~= pw then powerBar.__last = pw; powerBar:SetWidth(pw) end
    if token ~= powerBar.__tok then
      powerBar.__tok = token
      if token == "ENERGY" then powerBar:SetTexture(0.98, 0.86, 0.20, 0.95)
      elseif token == "RAGE" then powerBar:SetTexture(0.85, 0.20, 0.18, 0.95)
      elseif token == "FOCUS" then powerBar:SetTexture(0.95, 0.60, 0.20, 0.95)
      else powerBar:SetTexture(0.30, 0.55, 0.95, 0.95) end
    end
  end

  if DB.resCombo and (en == "rogue" or en == "druid") then
    local cp = 0
    if type(GetComboPoints) == "function" then cp = GetComboPoints() or 0 end
    local i
    for i = 1, 5 do
      local on = (i <= cp)
      if pips[i].__on ~= on then
        pips[i].__on = on
        if on then pips[i]:SetTexture(1, 0.42, 0.15, 1)
        else pips[i]:SetTexture(0.16, 0.16, 0.16, 0.85) end
      end
    end
  end

  if DB.resSelf then
    local hp = UnitHealth("player") or 0
    local hpmax = UnitHealthMax("player") or 1
    if hpmax < 1 then hpmax = 1 end
    local pct = hp / hpmax
    local sw = math.max(2, barW * pct)
    if selfBar.__last ~= sw then selfBar.__last = sw; selfBar:SetWidth(sw) end
    -- 血量颜色：60% 以上绿、30~59% 黄、30% 以下红
    local col
    if pct >= 0.6 then col = "g"
    elseif pct >= 0.3 then col = "y"
    else col = "r" end
    if selfBar.__col ~= col then
      selfBar.__col = col
      if col == "g" then selfBar:SetTexture(0.25, 0.80, 0.35, 0.95)
      elseif col == "y" then selfBar:SetTexture(0.95, 0.80, 0.18, 0.95)
      else selfBar:SetTexture(0.90, 0.22, 0.18, 0.95) end
    end
  end

  if DB.resTarget then
    -- 目标血量可能是隐藏的（最大值为 0）：这时整条都不画，别留个 0/0 的空条
    local tExists = (type(UnitExists) == "function") and UnitExists("target")
    local hpmax = tonumber(UnitHealthMax("target")) or 0
    if tExists and hpmax > 0 then
      local hp = UnitHealth("target") or 0
      local tw = math.max(2, barW * (hp / hpmax))
      if targetBar.__last ~= tw then targetBar.__last = tw; targetBar:SetWidth(tw) end
      if not targetBar:IsShown() then targetBar:Show() end
    else
      if targetBar:IsShown() then targetBar:Hide() end
    end
  end

  if DB.resShard and en == "warlock" then
    local now = GetTime()
    if now >= shardNext then
      shardNext = now + 1
      shardN = countShards()
    end
    local w = math.max(2, barW * math.min(1, shardN / 20))
    if shardBar.__last ~= w then shardBar.__last = w; shardBar:SetWidth(w) end
    local t2 = shardN .. "/20"
    if resF.shardTxt.__t ~= t2 then resF.shardTxt.__t = t2; resF.shardTxt:SetText(t2) end
    if not resF.shardTxt:IsShown() then resF.shardTxt:Show() end
  elseif resF.shardTxt:IsShown() then
    resF.shardTxt:Hide()
  end

  -- “文”开关：每条资源条上显示数字
  if not (U.off and U.off.text) then
    local t = DB.resTxt or {}
    local function txt(k, val, rowOn)
      local fs = U.resTxtFS and U.resTxtFS[k]
      if not fs then return end
      if not t[k] or rowOn == false then
        if fs:IsShown() then fs:Hide() end
        return
      end
      if not fs:IsShown() then fs:Show() end
      if fs.__v ~= val then fs.__v = val; fs:SetText(val) end
    end
    txt("power", (UnitMana("player") or 0) .. "/" .. (UnitManaMax("player") or 0), DB.resPower)
    if U.swingRemain and U.swingRemain > 0 then
      txt("swing", string.format("%.1f", U.swingRemain), DB.resSwing)
    else
      txt("swing", "", DB.resSwing)
    end
    txt("self", (UnitHealth("player") or 0) .. "/" .. (UnitHealthMax("player") or 0), DB.resSelf)
    -- 客户端不给目标血量时（最大值为 0 / 目标不存在）别显示 0/0，直接不显示
    local tExist = (type(UnitExists) == "function") and UnitExists("target")
    local thpMax = UnitHealthMax("target")
    local tmaxN = tonumber(thpMax) or 0
    if (not tExist) or tmaxN <= 0 then
      txt("target", "", false)
    elseif tmaxN <= 100 then
      -- 客户端对怪物只给百分比（最大值 100）
      txt("target", string.format("%d%%", math.floor((tonumber(UnitHealth("target")) or 0) + 0.5)), DB.resTarget)
    else
      txt("target", (UnitHealth("target") or 0) .. "/" .. tmaxN, DB.resTarget)
    end
    local pExist = (type(UnitExists) == "function") and UnitExists("pet")
    local phpMax = UnitHealthMax("pet")
    if (not pExist) or (not phpMax) or (tonumber(phpMax) or 0) <= 0 then
      txt("pet", "", false)
    else
      txt("pet", (UnitHealth("pet") or 0) .. "/" .. phpMax, DB.resPet)
    end
    -- 碎片那行已经有顶部 12/20：模块关了或“文”关掉都要藏
    if resF.shardTxt then
      local shardOn = DB.resShard and U.PlayerClass() == "warlock" and (t.shard ~= false)
      if shardOn then
        if not resF.shardTxt:IsShown() then resF.shardTxt:Show() end
      elseif resF.shardTxt:IsShown() then
        resF.shardTxt:Hide()
      end
    end
  end

  if DB.resPet then
    local hp = UnitHealth("pet") or 0
    local hpmax = UnitHealthMax("pet") or 1
    if hpmax < 1 then hpmax = 1 end
    local pw2 = math.max(2, barW * (hp / hpmax))
    if petBar.__last ~= pw2 then petBar.__last = pw2; petBar:SetWidth(pw2) end
  end
end

function U.Usable(slot)
  if type(IsUsableAction) ~= "function" then return true, false end
  -- 0.1 秒内的重复查询直接复用：0.1/0.3 秒两档刷新会问同一格好几次
  local now = GetTime()
  U.__usC = U.__usC or {}
  local c = U.__usC[slot]
  if c and now - c[3] < 0.1 then return c[1], c[2] end
  local ok, u, nm = pcall(IsUsableAction, slot)
  if not ok then return true, false end
  local usable = true
  if u == 0 or u == false then usable = false end
  local noMana = false
  if nm ~= nil and (nm == 1 or nm == true) then noMana = true end
  -- 只给一个返回值时不知道原因，交给"其它不可用"处理
  U.__usC[slot] = { usable, noMana, now }
  return usable, noMana
end

-- 统一上色：不可用就压暗
-- ===== 连击点类技能（终结技）在 0 连击点时也压暗 =====
-- IsUsableAction 不算连击点，所以从技能提示里判断"每个连击点/终结技"这类描述
local FIN_CACHE = {}
function U.ClearFinCache()
  local k
  for k in pairs(FIN_CACHE) do FIN_CACHE[k] = nil end
end

local function tooltipTexts(slot)
  local out = {}
  if type(GameTooltip) ~= "table" or type(GameTooltip.SetAction) ~= "function" then return out end
  pcall(function()
    GameTooltip:SetOwner(UIParent, "ANCHOR_NONE")
    GameTooltip:SetAction(slot)
    local n = 0
    if type(GameTooltip.NumLines) == "function" then n = GameTooltip:NumLines() or 0 end
    local i
    for i = 1, n do
      local fs = getglobal("GameTooltipTextLeft" .. i)
      local t = fs and fs.GetText and fs:GetText()
      if type(t) == "string" and t ~= "" then out[#out + 1] = t end
    end
  end)
  if type(GameTooltip.Hide) == "function" then pcall(GameTooltip.Hide, GameTooltip) end
  return out
end

-- 只有盗贼/德鲁伊有连击点，别把战士的"破甲攻击"之类误判
local comboCls, comboNext = nil, 0
local function isComboClass()
  local now = GetTime()
  if comboCls == nil or now >= comboNext then
    comboNext = now + 5
    local _, c = UnitClass("player")
    c = c and string.lower(c) or ""
    comboCls = (c == "rogue" or c == "druid")
  end
  return comboCls
end

-- 终结技图标兜底：tooltip 读不全时按图标直接认（盗贼/小德常用终结技）
local FIN_ICONS = {
  ["Interface\\Icons\\Ability_Rogue_Eviscerate"] = true,
  ["Interface\\Icons\\Ability_Rogue_Rupture"] = true,
  ["Interface\\Icons\\Ability_Rogue_KidneyShot"] = true,
  ["Interface\\Icons\\Ability_Rogue_ExposeArmor"] = true,
  ["Interface\\Icons\\Ability_Rogue_SliceDice"] = true,
  ["Interface\\Icons\\Ability_Druid_FerociousBite"] = true,
  ["Interface\\Icons\\Ability_GhoulFrenzy"] = true,
}

local FIN_NAMES = {
  ["剔骨"] = true, ["割裂"] = true, ["肾击"] = true, ["破甲"] = true,
  ["凶猛撕咬"] = true, ["撕扯"] = true,
  ["Eviscerate"] = true, ["Rupture"] = true, ["Kidney Shot"] = true,
  ["Expose Armor"] = true, ["Ferocious Bite"] = true, ["Rip"] = true,
}

function U.Finisher(slot, tex)
  if not isComboClass() then return false end
  if not tex then tex = GetActionTexture(slot) end
  if not tex then return false end
  local c = FIN_CACHE[slot]
  if c and c.tex == tex then return c.fin end
  -- 同一张贴图 = 同一个技能：结果存进存档，以后换页/重登都不用再扫一遍提示
  DB.finCache = DB.finCache or {}
  local cached = DB.finCache[tex]
  if cached ~= nil then
    FIN_CACHE[slot] = { tex = tex, fin = cached }
    return cached
  end
  local fin = FIN_ICONS[tex] and true or false
  local lines = tooltipTexts(slot)
  -- 名字兜底：提示里没带描述时按技能名判断
  local i
  for i = 1, #lines do
    local l = lines[i]
    -- 只认“终结技”这个词；不能匹配“连击点”，否则影袭/背刺这种“奖励连击点”的技能也会被误判
    if string.find(l, "Finishing move", 1, true)
       or string.find(l, "终结技", 1, true) then
      fin = true
    end
    for nm in pairs(FIN_NAMES) do
      if string.find(l, nm, 1, true) then fin = true end
    end
    if fin then break end
  end
  if fin then
    FIN_CACHE[slot] = { tex = tex, fin = true }
    return true
  end
  for i = 1, #lines do
    local low = string.lower(lines[i])
    local cp = string.find(low, "连击点", 1, true) or string.find(low, "combo point", 1, true)
    if cp then
      if string.find(low, "每个", 1, true) or string.find(low, "每点", 1, true) or
         string.find(low, "终结", 1, true) or string.find(low, "finishing", 1, true) or
         string.find(low, "消耗", 1, true) then
        fin = true
        break
      end
    end
  end
  FIN_CACHE[slot] = { tex = tex, fin = fin }
  if DB.finCache then
    DB.finCache[tex] = fin
    -- 别无限膨胀：超过 120 条就清空重来（图标种数远小于这个数）
    local n = 0
    local k
    for k in pairs(DB.finCache) do n = n + 1 end
    if n > 120 then DB.finCache = { [tex] = fin } end
  end
  return fin
end

-- 最终判定：不可用 / 资源不足 / 连击点为 0 的终结技
function U.ActionState(slot, tex, skipRange)
  -- 更直接的判断：这个格子确认过物品 id，而背包里该物品数量为 0 → 用光
  -- （不依赖“曾经见过数量”，重登后也能立刻变暗）
  if tex and U.slotItem then
    local sid = U.slotItem[slot .. "|" .. tex]
    if sid then
      if U.ItemCount(sid) < 1 then return "no" end
    end
  end
  -- 物品格不做距离判断：客户端对物品的 IsActionInRange 常返回 0，会把图标染成红色
  local itemKey = tex and U.slotItem and U.slotItem[slot .. "|" .. tex] or nil
  local usable, noMana = U.Usable(slot)
  local rng
  if not itemKey and not skipRange and type(IsActionInRange) == "function" then
    -- 0.15 秒内复用：第一次进战斗时客户端算射程很慢，别在 12 个格子上连打
    local nowR = GetTime()
    U.__rgC = U.__rgC or {}
    local cR = U.__rgC[slot]
    if cR and nowR - cR[2] < 0.15 then
      rng = cR[1]
    else
      rng = IsActionInRange(slot)
      U.__rgC[slot] = { rng, nowR }
    end
  end
  if rng == 0 or rng == false then return "range" end
  if noMana then return "mana" end
  if not usable then return "no" end
  if U.Finisher(slot, tex) then
    local cp = 0
    if type(GetComboPoints) == "function" then cp = GetComboPoints() or 0 end
    if cp < 1 then return "no" end
  end
  return "ok"
end

-- 暴雪官方四态配色（和客户端原生动作条一致）
local TINT = {
  ok    = { 1.0, 1.0, 1.0 },   -- 可用
  mana  = { 0.5, 0.5, 1.0 },   -- 资源不足
  no    = { 0.4, 0.4, 0.4 },     -- 其它原因不可用/用光（和暴雪原生一致）
  range = { 1.0, 0.1, 0.1 },   -- 超出射程
}

-- 动作格冷却：返回 (显示文字, 剩余秒, 总时长, 开始时间)
-- 规则统一：客户端没进冷却也会返回一对 start/du 哨兵值，必须确认“真的在走”；
-- GCD 级（<=1.6 秒）只画扫光不显示数字；宏格子不显示数字。
function U.ActionCd(slot, now)
  local start, du = GetActionCooldown(slot)
  local left, dur, from = 0, 0, nil
  if start and du and du > 0.05 and start > 0 then
    local t = start + du - now
    local cooling = (start <= now - 0.1) or (t < du - 0.1)
    if cooling and t > 0 then left, dur, from = t, du, start end
  end
  local txt = ""
  if left > 0 and dur > 1.6 then
    if left >= 60 then txt = string.format("%dm", math.floor(left / 60))
    else txt = string.format("%.1f", left) end
    if txt == "0.0" then txt = "" end
  end
  return txt, left, dur, from
end

-- 共用：数量文字（宏格子不显示）
function U.ActionCountText(slot, tex)
  local c = U.ActionCount(slot, tex)
  if c and c >= 1 then return tostring(c) end
  return ""
end

function U.TintIcon(b, state)
  if state == b.__tint then return end
  b.__tint = state
  local c = TINT[state] or TINT.ok
  if b.icon and b.icon.SetVertexColor then
    pcall(b.icon.SetVertexColor, b.icon, c[1], c[2], c[3])
  end
end

function U.UpdateTint()
  -- 没有目标时距离检查没有意义，省掉这轮 IsActionInRange
  local hasTarget = true
  if type(UnitExists) == "function" then hasTarget = UnitExists("target") and true or false end
  local base = (U.Page() - 1) * 12
  local j
  for j = 1, COUNT do
    local b = U.buttons[j]
    if b and cachedTex[j] ~= nil then
      U.TintIcon(b, U.ActionState(j + base, cachedTex[j], not hasTarget))
    end
  end
end

function U.UpdateStates()
  local pg = U.Page()
  if pg ~= lastPage then
    lastPage = pg
    resetTexCache()
  end
  local base = (pg - 1) * 12   -- 本页起始槽位，循环内直接算，省掉 12 次 U.SlotOf
  local now = GetTime()        -- 同一次刷新里所有格子的冷却用同一个时间点
  local j
  for j = 1, COUNT do
    local b = U.buttons[j]
    local a = j + base
    local txt, left, dur, cdFrom = "", 0, 0, nil
    if cachedTex[j] ~= nil then
      txt, left, dur, cdFrom = U.ActionCd(a, now)
    end
    if txt ~= cachedCd[j] then cachedCd[j] = txt; b.cd:SetText(txt) end
    if cachedTex[j] ~= nil and left > 0 then
      b.__cs, b.__cd = cdFrom, dur
    else
      -- 技能被清除/换页时必须把冷却状态一起清掉，否则会留下扫光残影
      b.__cs, b.__cd = nil, nil
    end



  end
end

-- ---------- 隐藏原生 ----------
-- 只隐藏、不提供还原：客户端以后自己 Show() 也无效，不会闪
local function noop() end
function U.Kill(fr)
  if not fr then return end
  if fr.Show and fr.Show ~= noop and not fr.__aiOrigShow then fr.__aiOrigShow = fr.Show end
  fr.Show = noop
  if fr.Hide then pcall(fr.Hide, fr) end
end

function U.Revive(fr)
  if not fr then return end
  if fr.__aiOrigShow then
    fr.Show = fr.__aiOrigShow
    fr.__aiOrigShow = nil
  end
  if fr.Show and fr.Show ~= noop then pcall(fr.Show, fr) end
end

local EXTRA = { "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft" }
local PATTERN = { "MultiBar", "BonusActionBar", "StanceBar",
                  "PageUp", "PageDown", "ActionBarPage", "MainMenuBarPage", "ActionBarToggle",
                  "PageButton", "PageFrame", "ActionPage", "PageBtn", "PageArrow" }
local patFrames, patDone = {}, false

local function collectPattern()
  if patDone or not EnumerateFrames then return end
  patDone = true
  local fr = EnumerateFrames()
  while fr do
    local ok, t = pcall(fr.GetObjectType, fr)
    if ok and t == "Frame" then
      local okn, nm = pcall(fr.GetName, fr)
      if okn and type(nm) == "string" then
        local q
        for q = 1, #PATTERN do
          if string.find(nm, PATTERN[q], 1, true) then
            patFrames[#patFrames + 1] = fr
            break
          end
        end
      end
    end
    local okx, nx = pcall(EnumerateFrames, fr)
    if not okx then break end
    fr = nx
  end
end

local utilNative

-- 只按名字精确识别（旧版用"同尺寸 + 320px 内"猜测，会误伤其它框体）
local function isUtilName(nm)
  if type(nm) ~= "string" then return false end
  local low = string.lower(nm)
  if string.find(low, "dive", 1, true) or string.find(low, "swim", 1, true) or
     string.find(low, "ascend", 1, true) or string.find(low, "descend", 1, true) then
    return true
  end
  return false
end
-- 全帧枚举在这个客户端上一次要好几秒，一次跑完会把画面冻住。
-- 改成每帧只扫一小块：U.utilScanCur 是游标，U.utilScanDone 表示扫完。
-- 用 U 表存状态，主块局部变量已经到 200 上限，不能再加 local。
function U.ScanUtilChunk(budget)
  if U.utilScanDone or not EnumerateFrames then return end
  utilNative = utilNative or {}
  local fr = U.utilScanCur
  if not U.utilScanStarted then
    U.utilScanStarted = true
    fr = EnumerateFrames()
  end
  local n = 0
  while fr and n < (budget or 20) do
    pcall(function()
      local nm = fr:GetName()
      if isUtilName(nm) and not string.find(string.lower(nm), "aibar", 1, true) then
        utilNative[#utilNative + 1] = fr
      end
    end)
    local okx, nx = pcall(EnumerateFrames, fr)
    if not okx then break end
    fr = nx
    n = n + 1
  end
  U.utilScanCur = fr
  if not fr then U.utilScanDone = true end
end

function U.CollectUtilNative()
  -- 老调用点只扫一小块，剩下的交给主循环每帧推进
  U.ScanUtilChunk(40)
end

-- 只隐藏原生的潜游/升降这一组按钮；跳跃键和 MainMenuBar 都保持原样
function U.HideUtilNative()
  U.CollectUtilNative()
  if not utilNative then return end
  local i
  for i = 1, #utilNative do
    local f = utilNative[i]
    if f then
      if f:GetParent() ~= UIParent then pcall(f.SetParent, f, UIParent) end
      U.Kill(f)
    end
  end
end

local EB_NAMES = { "ChatFrame1EditBox", "ChatFrame2EditBox", "ChatFrameEditBox" }
U.ebFrames = {}

local function findEditBox()
  local i
  for i = 1, #EB_NAMES do
    local eb = U.ebFrames[i]
    if not eb then
      eb = G(EB_NAMES[i])
      U.ebFrames[i] = eb
    end
    if eb and eb.IsShown and eb:IsShown() then return eb end
  end
end

function U.InputOpen()
  if type(ChatEdit_GetActiveWindow) == "function" then
    local ok, eb = pcall(ChatEdit_GetActiveWindow)
    if ok and eb and eb.IsShown and eb:IsShown() then return true end
  end
  return findEditBox() ~= nil
end

function U.LinkMode()
  U.linkMode = true
  U.ThumbSync()
end

function U.HookChatOpen()
  if U.__chatHook or type(ChatFrame_OpenChat) ~= "function" then return end
  U.__chatHook = true
  local orig = ChatFrame_OpenChat
  ChatFrame_OpenChat = function(...)
    local a, b, c = orig(...)
    if U.BagOpen and U.BagOpen() then U.LinkMode() end
    return a, b, c
  end
end

function U.ThumbSync()
  local f = G("LeftThumbstick")
  if not f then return end
  local bag = U.BagOpen and U.BagOpen()
  local input = U.InputOpen()
  if not bag then
    if not (U.linkMode or U.thumbHid) then return end
    U.linkMode, U.linkSeen, U.thumbHid = nil, nil, nil
    if input then return end
    if f.IsShown and not f:IsShown() then pcall(f.Show, f) end
    if f.EnableMouse then pcall(f.EnableMouse, f, true) end
    return
  end
  if U.linkMode then
    if input then
      U.linkSeen = true
    elseif U.linkSeen then
      U.linkMode, U.linkSeen = nil, nil
    end
  end
  local hide = (U.linkMode or input) and true or false
  if hide then
    if f.IsShown and f:IsShown() then
      U.thumbHid = true
      pcall(f.Hide, f)
    end
  elseif f.IsShown and not f:IsShown() then
    pcall(f.Show, f)
  end
  if f.EnableMouse then pcall(f.EnableMouse, f, not hide) end
  if not hide then U.thumbHid = nil end
end

function U.KeepThumb()
  local f = G("LeftThumbstick")
  if not f then return false end
  if not f.__aiOrigHide then f.__aiOrigHide = f.Hide end
  if not f.__aiHidePatched then
    f.__aiHidePatched = true
    f.Hide = function(self)
      self = self or f
      if U.BagOpen and U.BagOpen() and not U.InputOpen() and not U.linkMode then return end
      local hide = self.__aiOrigHide or f.__aiOrigHide
      if hide then pcall(hide, self) end
    end
  end
  U.ThumbSync()
  return true
end

do
  local ev = CreateFrame("Frame")
  local list = { "BAG_OPEN", "BAG_UPDATE", "BAG_CLOSE" }
  local i
  for i = 1, #list do pcall(ev.RegisterEvent, ev, list[i]) end
  ev:SetScript("OnEvent", function()
    U.KeepThumb()
  end)
  U.thumbEv = ev
end

do
  local am = CreateFrame("Frame")
  pcall(am.RegisterEvent, am, "WORLD_MAP_UPDATE")
  am:SetScript("OnEvent", function()
    if U.AmplifyArrows then pcall(U.AmplifyArrows) end
  end)
end
function U.PlaceHandle(h, f, gap)
  if not h or not f then return end
  local H = UIParent:GetHeight()
  local top = f:GetTop()
  h:ClearAllPoints()
  if top and top > H - 34 then
    -- 顶到屏幕上方时,把手挪到框体下面
    h:SetPoint("TOP", f, "BOTTOM", 0, -(gap or 2))
  else
    h:SetPoint("BOTTOM", f, "TOP", 0, (gap or 2))
  end
end

function U.FixOffscreen()
  local UW, UH = U.VisibleRect()
  local M = 24
  local list = {
    { "AIbarPanel", "anchor" },
    { "AIbarUtiljump", "jumpAnchor" },
    { "AIbarUtiltarget", "targetAnchor" },
    { "AIbarRes", "resAnchor" },
    { "AIbarExtra2", "bar2Anchor" },
    { "AIbarExtra3", "bar3Anchor" },
    { "AIbarExtra4", "bar4Anchor" },
    { "AIbarRL", "rlAnchor" },
    { "AIbarClass", "classAnchor" },
  }
  local i
  for i = 1, #list do
    local f = G(list[i][1])
    local key = list[i][2]
    if f and DB[key] then
      local L, T = f:GetLeft(), f:GetTop()
      local W, H = f:GetWidth() or 1, f:GetHeight() or 1
      if not L or not T or L < -M or T > UH + M or L + W > UW + M or T - H < -M then
        DB[key] = nil
      end
    end
  end
end

function U.ApplyNative()
  local j
  for j = 1, 12 do
    local b = G("ActionButton" .. j)
    if b then U.Kill(b) end
  end

  collectPattern()
  local q
  for q = 1, #patFrames do U.Kill(patFrames[q]) end

  local e
  for e = 1, #EXTRA do
    local fr = G(EXTRA[e])
    if fr then U.Kill(fr) end
  end
  -- 不要压整条 MainMenuBar：它下面还挂着客户端工具栏（角色/技能等按钮）
  -- 只隐藏 12 个动作按钮，其余交给客户端
end

-- 模块开关：关掉某项就把原生相关 UI 还回去
-- 只把 Show 换回原函数，不主动显示（避免把客户端本来隐藏的副条强行弹出来）
function U.Unkill(fr)
  if not fr then return end
  if fr.__aiOrigShow then
    fr.Show = fr.__aiOrigShow
    fr.__aiOrigShow = nil
  end
end

local function reviveActionBars()
  local j
  for j = 1, 12 do U.Revive(G("ActionButton" .. j)) end
  collectPattern()
  local q
  for q = 1, #patFrames do U.Revive(patFrames[q]) end
  local e
  for e = 1, #EXTRA do U.Revive(G(EXTRA[e])) end
end

local CASTN = { "CastingBarFrame", "TargetFrameSpellBar", "PetCastingBarFrame", "FocusFrameSpellBar" }

-- 文字加粗：这个客户端没有粗体字体，用 OUTLINE 描边模拟，数量更好认

-- 这个客户端的 GetActionCount 永远返回 0，靠它显示数量/判断“喝完”都不行。
-- 用袋子里的物品反查：贴图 → 物品 id → GetItemCount 拿真实数量。
U.itemByTex = {}

function U.ScanBagItemTex()
  if type(GetContainerItemLink) ~= "function" or type(GetContainerItemInfo) ~= "function" then return end
  local now = GetTime()
  if U.texScanAt and now - U.texScanAt < 1 then return end
  U.texScanAt = now
  local m = U.itemByTex or {}
  local names = {}
  local bag
  for bag = 0, 4 do
    local n = 0
    local okn, vn = pcall(GetContainerNumSlots, bag)
    if okn then n = tonumber(vn) or 0 end
    local s
    for s = 1, n do
      local link = GetContainerItemLink(bag, s)
      if link then
        local tex = GetContainerItemInfo(bag, s)
        if tex then
          local id = string.match(link, "item:(%d+)")
          if id then
            id = tonumber(id)
            m[tex] = id
            local nm = string.match(link, "%[(.-)%]")
            if nm then names[nm] = id end
          end
        end
      end
    end
  end
  U.itemByTex = m
  U.itemIdByName = names
  -- 持久化名字表：用光后背包里没有这件东西，但 tooltip 还能读到名字
  DB.itemNames = DB.itemNames or {}
  do
    local nm, id2
    for nm, id2 in pairs(names) do DB.itemNames[nm] = id2 end
  end
end

-- 用光判断（两条路都试）：
--   1) 之前看到过数量 > 0，现在变 0
--   2) 这个图标在背包里出现过，现在背包里没有了

-- 动作格的物品 ID：先按图标粗筛，再用 tooltip 第一行（物品名）确认，
-- 避免“制皮技能”和“轻型护甲片”同图标时把护甲片数量算到技能上。
U.actNameCache = U.actNameCache or {}
-- slot|tex -> 物品 id。必须写进存档：重登后背包已经空了，靠它才能继续判定“用光”
U.slotItem = U.slotItem or {}
if type(DB.slotItem) == "table" then
  local k, v
  for k, v in pairs(DB.slotItem) do U.slotItem[k] = v end
end
U.slotName = U.slotName or {}
if type(DB.slotName) == "table" then
  local k, v
  for k, v in pairs(DB.slotName) do U.slotName[k] = v end
end
function U.SaveSlotItem(k, v, nm)
  U.slotItem[k] = v
  DB.slotItem = DB.slotItem or {}
  DB.slotItem[k] = v
  if nm then
    U.slotName = U.slotName or {}
    DB.slotName = DB.slotName or {}
    U.slotName[k] = nm
    DB.slotName[k] = nm
  end
end

-- 读动作格的 tooltip 第一行（物品名/技能名），结果按槽位+图标缓存
local tipBlocked
local function tooltipBlocked()
  if tipBlocked ~= nil then return tipBlocked end
  tipBlocked = false
  if type(IsAddOnLoaded) == "function" then
    local ok, loaded = pcall(IsAddOnLoaded, "EH_Quest")
    if ok and loaded and _G.pfQuest_config == nil then tipBlocked = true end
  end
  return tipBlocked
end

function U.ActionName(slot, tex)
  local key = slot .. "|" .. tex
  local nm = U.actNameCache[key]
  if nm ~= nil then return nm end
  nm = false
  if tooltipBlocked() then
    local cached = (U.slotName and U.slotName[key]) or (DB.slotName and DB.slotName[key])
    if cached then nm = cached end
    U.actNameCache[key] = nm
    return nm
  end
  if type(GameTooltip) == "table" and type(GameTooltip.SetAction) == "function" then
    pcall(GameTooltip.SetOwner, GameTooltip, UIParent, "ANCHOR_NONE")
    local ok = pcall(GameTooltip.SetAction, GameTooltip, slot)
    if ok then
      local fs = G("GameTooltipTextLeft1")
      local t = fs and type(fs.GetText) == "function" and fs:GetText()
      if type(t) == "string" and t ~= "" then nm = t end
    end
    pcall(GameTooltip.Hide, GameTooltip)
  end
  U.actNameCache[key] = nm
  return nm
end

-- 动作格的物品 ID：
--   1) 背包里有同图标 → 直接给 id
--   2) 背包里没有了 → 用 tooltip 名字查“持久化的物品名→id 表”
--   3) 都没有 → 用这个格子以前记下的 id
function U.ActionItemId(slot, tex)
  if not tex or not slot then return nil end
  local key = slot .. "|" .. tex
  local quick = U.itemByTex and U.itemByTex[tex]
  local nm = U.ActionName(slot, tex)
  if nm then
    -- 读到名字：只认名字匹配的物品；像“制皮”这种技能就算图标和物品一样也不给数量
    local id = (U.itemIdByName and U.itemIdByName[nm])
               or (DB.itemNames and DB.itemNames[nm])
    if id then U.SaveSlotItem(key, id, nm) return id end
    -- 名字能读到但不是物品：只有“同一个名字”以前记过才沿用缓存（防制皮误标）
    if U.slotItem[key] and U.slotName[key] == nm then return U.slotItem[key] end
    return nil
  end
  -- 读不到名字才退回按图标匹配
  if quick then U.SaveSlotItem(key, quick) return quick end
  return U.slotItem[key]
end

-- 把所有动作格上“有货”的物品 id 记下来（登录/背包变动时跑一次）
function U.CacheActionItems()
  -- 每次读 tooltip 有成本：3 秒内只跑一次（登录时会先清掉时间戳强制跑）
  local now = GetTime()
  if U.cacheAt and now - U.cacheAt < 3 then return end
  U.cacheAt = now
  local a
  for a = 1, 48 do
    local tex = GetActionTexture(a)
    -- 背包里没有同图标也要试：靠 tooltip 名字 + 持久化名字表反查物品 id
    if tex then pcall(U.ActionItemId, a, tex) end
  end
end

-- 物品数量带 1 秒缓存：ActionState 每次染色都会问，不能每次都走 GetItemCount
function U.ItemCount(id)
  if not id or type(GetItemCount) ~= "function" then return 0 end
  local now = GetTime()
  local c = U.itemCnt
  if not c then c = {}; U.itemCnt = c end
  local e = c[id]
  if e and now - e.t < 1 then return e.v end
  local v = tonumber(GetItemCount(id)) or 0
  c[id] = { v = v, t = now }
  return v
end

function U.ActionCount(slot, tex)
  local n = 0
  if type(GetActionCount) == "function" then
    n = tonumber(GetActionCount(slot)) or 0
  end
  local id = U.ActionItemId and U.ActionItemId(slot, tex)
  if n == 0 and id and type(GetItemCount) == "function" then
    local m = tonumber(GetItemCount(id))
    if m and m > 0 then n = m end
  end
  return n, id
end

function U.ApplyModules()
  -- 动作条模块：关了就把原生还回去并隐藏我们自己的条；重新打开时应用保存的布局
  local barOn = (DB.modBar ~= false)
  if barOn then
    U.ApplyNative()
    if panel then panel:Show() end
    if U.modBarOn ~= true then
      U.modBarOn = true
      U.Geo = true
      if U.Refresh then pcall(U.Refresh) end   -- 有保存的锚点就用保存的，没有就默认
    end
  else
    -- 只解除压制，不强行 Show：客户端本来隐藏的副条不会再冒出来
    local j
    for j = 1, 12 do U.Unkill(G("ActionButton" .. j)) end
    collectPattern()
    local q
    for q = 1, #patFrames do U.Unkill(patFrames[q]) end
    local e
    for e = 1, #EXTRA do U.Unkill(G(EXTRA[e])) end
    local mmb = G("MainMenuBar")
    if mmb then
      U.Unkill(mmb)
      -- 关模块必须把原生主条还回屏幕
      if mmb.Show then pcall(mmb.Show, mmb) end
    end
    -- 主条默认是显示的：把 1~12 格显出来即可
    for j = 1, 12 do
      local b = G("ActionButton" .. j)
      if b and b.Show then pcall(b.Show, b) end
    end
    U.modBarOn = false
    if panel then panel:Hide() end
    local e
    for e = 2, 4 do
      local fr = U.extraBars and U.extraBars[e]
      if fr then
        if fr.handle then pcall(fr.handle.Hide, fr.handle) end
        fr:Hide()
      end
    end
    local hd = G("AIbarHandle")
    if hd then pcall(hd.Hide, hd) end
    U.modBarOn = false
  end

  -- 施法条
  local i
  if DB.modCast ~= false then
    for i = 1, #CASTN do U.Kill(G(CASTN[i])) end
  else
    -- 只解除压制（恢复 Show），不主动显示原生条、之后也不干预
    for i = 1, #CASTN do U.Unkill(G(CASTN[i])) end
    if U.castSelf then U.castSelf:Hide() end
    if U.castTarget then U.castTarget:Hide() end
  end

  -- 资源条
  -- 资源条显隐由它自己的刷新逻辑决定（战斗外只显隐一次），这里只负责强制关闭
  local rf = G("AIbarRes")
  if rf and (DB.modRes == false or DB.resOn == false) then rf:Hide() end

  -- 职业栏（姿态/形态）：模块开 → 藏原生 + 自绘；关 → 原生原样放回
  if U.ApplyClassBar then pcall(U.ApplyClassBar) end

  -- 修饰键功能按钮（MobileMod）：模块页「功能」开关控制
  if type(U_MobileModShow) == "function" then
    pcall(U_MobileModShow, DB.funcBtn ~= false)
  end

  -- 辅助按钮（跳 / 目标）：受“辅助按钮”模块和各自开关控制
  local uj, ut, rlb = G("AIbarUtiljump"), G("AIbarUtiltarget"), G("AIbarRL")
  local utilOn = DB.modUtil ~= false
  local cfgU = G("AIbarConfig")
  local moveShowU = DB.move and cfgU and cfgU:IsShown() and utilOn
  local function showUtil(x, on)
    if not x then return end
    if utilOn and on ~= false then
      x:Show()
      if x.SetAlpha then pcall(x.SetAlpha, x, 1) end
    elseif moveShowU then
      x:Show()
      if x.SetAlpha then pcall(x.SetAlpha, x, 0.3) end
      if x.handle then x.handle:Show() end
    else
      x:Hide()
      if x.handle then x.handle:Hide() end
    end
  end
  showUtil(uj, DB.auxOn ~= false and DB.jumpOn ~= false)
  showUtil(ut, DB.auxOn ~= false and DB.targetOn ~= false)
  -- RL 独立：不再随“辅助按钮”模块一起关掉；位置每次应用时同步
  if rlb then
    rlb:ClearAllPoints()
    local ra = DB.rlAnchor
    if type(ra) == "table" and ra[1] then
      rlb:SetPoint(ra[1], UIParent, ra[2], ra[3], ra[4])
    else
      -- 没有存档锚点就回默认（和默认布局一致），避免“怎么都回不去”
      rlb:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 84)
    end
    if DB.rlButton ~= false then rlb:Show() else rlb:Hide() end
  end
end

-- ---------- 聊天快捷按钮 ----------
-- 聊天框上方一排频道按钮：点一下把频道前缀填进输入框（不直接发言，防误触）。
-- 频道号按游戏里的实际列表：3 本地防务、4 世界防务、5 寻求组队
-- 中文显示汉字，英文模式由 LOC 转成缩写
U.CHATBTNS = {
  { "说", "/s ", nil, "说话  /s" },
  { "喊", "/y ", nil, "呼喊  /y" },
  { "会", "/g ", nil, "公会  /g" },
  { "队", "/p ", nil, "小队  /p" },
  { "团", "/ra ", nil, "团队  /ra" },
  { "综", "/1 ", nil, "综合  /1", "1" },
  { "交", "/2 ", nil, "交易  /2", "2" },
  { "本", "/3 ", nil, "本地防务  /3", "3" },
  { "世", "/4 ", nil, "世界防务  /4", "4" },
  { "组", "/5 ", nil, "寻求组队  /5", "5" },
  { "骰", nil, "roll", "掷骰  /random 100" },
}

-- 频道按钮文字：中文用单字，英文保持数字 1~5
function U.ChatText(d)
  if d and d[5] and U.CurLang and U.CurLang() == "en" then return d[5] end
  return d and d[1] or ""
end

-- 触摸提示：手指按上去就弹说明（这个客户端没有鼠标悬停）
function U.ShowTip(b, txt)
  if not GameTooltip or type(GameTooltip.SetOwner) ~= "function" then return end
  pcall(GameTooltip.SetOwner, GameTooltip, b, "ANCHOR_TOP")
  if type(GameTooltip.SetText) == "function" then pcall(GameTooltip.SetText, GameTooltip, txt) end
  if type(GameTooltip.Show) == "function" then pcall(GameTooltip.Show, GameTooltip) end
end

function U.HideTip()
  if GameTooltip and type(GameTooltip.Hide) == "function" then pcall(GameTooltip.Hide, GameTooltip) end
end

-- 骰子：能直接掷就直接掷，不行就退回“把 /random 100 填进输入框”
function U.ChatRoll()
  if type(RandomRoll) == "function" then
    local ok = pcall(RandomRoll, 1, 100)
    if ok then return end
  end
  U.ChatOpen("/random 100 ")
end

function U.ChatOpen(cmd)
  -- 优先用客户端自带的“打开聊天并填内容”，没有就退回输入框
  if type(ChatFrame_OpenChat) == "function" then
    local ok = pcall(ChatFrame_OpenChat, cmd)
    if ok then return end
  end
  local eb = G("ChatFrame1EditBox")
  if not eb then return end
  if type(eb.Show) == "function" then pcall(eb.Show, eb) end
  if type(eb.SetText) == "function" then pcall(eb.SetText, eb, cmd) end
  if type(eb.SetFocus) == "function" then pcall(eb.SetFocus, eb) end
end

-- 建一个频道按钮：文字、点击、按下说明都挂好
function U.AddChatBtn(bar, d, i)
  local b = CreateFrame("Button", nil, bar)
  b:SetWidth(40)
  b:SetHeight(32)
  b:SetPoint("LEFT", bar, "LEFT", (i - 1) * 44, 0)
  b:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  b:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
  b:SetBackdropBorderColor(0.42, 0.39, 0.34, 1)
  local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  t:SetPoint("CENTER", b, "CENTER")
  t:SetText(U.L(U.ChatText(d)))
  b.lbl = t
  b.__chatKey = d[1]
  if U.regI18n then U.regI18n(function() t:SetText(U.L(U.ChatText(d))) end) end
  local tip = d[4] or U.ChatText(d)
  b:SetScript("OnClick", function()
    if d[3] == "roll" then U.ChatRoll() else U.ChatOpen(d[2]) end
  end)
  b:SetScript("OnEnter", function()
    this:SetBackdropColor(0.26, 0.24, 0.2, 0.98)
    U.ShowTip(b, tip)
  end)
  b:SetScript("OnLeave", function()
    this:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
    U.HideTip()
  end)
  b:SetScript("OnMouseDown", function() U.ShowTip(b, tip) end)
  b:SetScript("OnMouseUp", function() U.HideTip() end)
  return b
end

-- 大文本窗口（物品说明书的 ItemTextFrame）打开时，把聊天快捷栏收起来，别浮在上面
-- 聊天快捷栏不再挂到 ChatFrame1：独立浮层，聊天框隐藏/移动都不影响它，可自由拖
function U.ApplyChatBar()
  local cf = G("ChatFrame1")
  local bar = U.chatBar
  if not bar then
    bar = CreateFrame("Frame", "AIbarChatBar", UIParent)
    U.chatBar = bar
    bar:SetHeight(34)
    bar:SetWidth((#U.CHATBTNS + 1) * 44)
    -- 压在宏/背包等原生窗口下面，避免聊天快捷按钮盖住它们
    bar:SetFrameStrata("LOW")
    if bar.SetFrameLevel then bar:SetFrameLevel(1) end
    bar:EnableMouse(true)
    -- 用统一拖动系统（StartMoving 在这客户端会回弹）：顶部加一个拖动把手
    local hd = CreateFrame("Button", "AIbarChatHandle", bar)
    hd:SetWidth(64); hd:SetHeight(16)
    hd:SetPoint("BOTTOM", bar, "TOP", 0, 0)
    hd:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 8, edgeSize = 8,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    hd:SetBackdropColor(0.16, 0.15, 0.14, 0.85)
    hd:SetBackdropBorderColor(0.45, 0.42, 0.38, 0.9)
    local hl = hd:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    hl:SetPoint("CENTER", hd, "CENTER", 0, 0)
    hl:SetText(L("拖动"))
    hd:EnableMouse(true)
    U.MakeDraggable(bar, hd, {
      canDrag = function() return DB.move end,
      drop = function(pt, relf, rp, x, y)
        DB.chatAnchor = { pt, rp, x, y }
        DB.chatX, DB.chatY = 0, 0
        U.Save(true)
      end,
    })
    bar.handle = hd
    bar.btnList = {}
    local i
    for i = 1, #U.CHATBTNS do
      bar.btnList[i] = U.AddChatBtn(bar, U.CHATBTNS[i], i)
    end
    -- 末尾设置按钮（只在“移动”模式显示）
    local gear = CreateFrame("Button", nil, bar)
    gear:SetWidth(40); gear:SetHeight(32)
    gear:SetPoint("LEFT", bar, "LEFT", #U.CHATBTNS * 44, 0)
    gear:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 8,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    gear:SetBackdropColor(0.22, 0.19, 0.13, 0.95)
    gear:SetBackdropBorderColor(0.55, 0.46, 0.3, 1)
    local gt = gear:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    gt:SetPoint("CENTER", gear, "CENTER")
    gt:SetText(U.L("设"))
    gear:SetScript("OnClick", function() U.OpenChatCfg() end)
    bar.gear = gear
    -- 默认放在聊天框左上角上方；聊天框还没建好就放屏幕左下
    if not (type(DB.chatAnchor) == "table" and DB.chatAnchor[1]) then
      local l, t
      if cf and cf.GetLeft and cf.GetTop then
        l, t = cf:GetLeft(), cf:GetTop()
      end
      if type(l) ~= "number" or type(t) ~= "number" then l, t = 40, 150 end
      DB.chatAnchor = { "BOTTOMLEFT", "BOTTOMLEFT", l, t + 4 }
    end
  end
  local a = DB.chatAnchor
  if type(a) == "table" and a[1] then
    bar:ClearAllPoints()
    bar:SetPoint(a[1], UIParent, a[2] or a[1],
      (a[3] or 0) + (DB.chatX or 0), (a[4] or 0) + (DB.chatY or 0))
  end
  if bar.SetScale then pcall(bar.SetScale, bar, DB.chatScale or 1) end
  U.UpdateChatBarVis()
  if bar.handle then
    if DB.move then bar.handle:Show() else bar.handle:Hide() end
  end
  if bar.gear then
    if DB.move then bar.gear:Show() else bar.gear:Hide() end
  end
  if bar.btnList then
    local i, d, b, x = 1, nil, nil, 0
    for i = 1, #U.CHATBTNS do
      d, b = U.CHATBTNS[i], bar.btnList[i]
      if b then
        if DB.chatHide and DB.chatHide[d[1]] then
          b:Hide()
        else
          b:ClearAllPoints()
          b:SetPoint("LEFT", bar, "LEFT", x, 0)
          x = x + 44
          b:Show()
        end
      end
    end
    if bar.gear then
      bar.gear:ClearAllPoints()
      bar.gear:SetPoint("LEFT", bar, "LEFT", x, 0)
      x = x + 44
    end
    bar:SetWidth(math.max(44, x))
  end
end

-- 聊天按钮开关窗口
function U.OpenChatCfg()
  local f = U.chatCfgF
  if not f then
    f = CreateFrame("Frame", "AIbarChatCfg", UIParent)
    f:SetWidth(300); f:SetHeight(64 + #U.CHATBTNS * 30)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 20)
    f:SetFrameStrata("DIALOG")
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.05, 0.05, 0.06, 0.97)
    f:SetBackdropBorderColor(0.42, 0.39, 0.34, 1)
    local ti = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ti:SetPoint("TOP", f, "TOP", 0, -10)
    ti:SetText("|cffd8c081" .. U.L("聊天按钮开关") .. "|r")
    f.rows = {}
    local i, d
    for i = 1, #U.CHATBTNS do
      d = U.CHATBTNS[i]
      local b = CreateFrame("Button", nil, f)
      b:SetWidth(260); b:SetHeight(26)
      b:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -30 - (i - 1) * 30)
      b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" })
      b:SetBackdropColor(0.14, 0.13, 0.12, 0.9)
      local l = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      l:SetPoint("LEFT", b, "LEFT", 8, 0)
      l:SetText(U.ChatText(d) .. "  " .. (d[2] or "roll"))
      b.lbl = l
      b.__key = d[1]
      b:SetScript("OnClick", function()
        DB.chatHide = DB.chatHide or {}
        local k = b.__key
        if DB.chatHide[k] then DB.chatHide[k] = nil else DB.chatHide[k] = true end
        U.ApplyChatBar()
        U.OpenChatCfg()
        U.Save(true)
      end)
      f.rows[i] = b
    end
    local cl = CreateFrame("Button", nil, f)
    cl:SetWidth(120); cl:SetHeight(26)
    cl:SetPoint("BOTTOM", f, "BOTTOM", 0, 8)
    cl:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background" })
    cl:SetBackdropColor(0.2, 0.18, 0.14, 0.95)
    local clt = cl:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    clt:SetPoint("CENTER", cl, "CENTER")
    clt:SetText(U.L("关闭"))
    cl:SetScript("OnClick", function() f:Hide() end)
    U.chatCfgF = f
  end
  local i, d, b
  for i = 1, #U.CHATBTNS do
    d, b = U.CHATBTNS[i], f.rows[i]
    if b then
      if DB.chatHide and DB.chatHide[d[1]] then
        b:SetBackdropColor(0.3, 0.12, 0.12, 0.9)
      else
        b:SetBackdropColor(0.14, 0.24, 0.14, 0.9)
      end
    end
  end
  f:Show()
end

-- 背包/银行/宏这类窗口打开时，聊天快捷按钮让位
-- 只有这些确定是“系统窗口”的框体，避免误判
U.WIN_LIST = { "SpellBookFrame", "CharacterFrame", "FriendsFrame", "QuestLogFrame",
                   "WorldMapFrame", "TalentFrame", "TradeFrame", "GuildFrame",
                   "BankFrame", "MacroFrame", "GossipFrame", "MerchantFrame", "MailFrame",
                   "PVPFrame", "PetStableFrame", "TaxiFrame", "ItemTextFrame" }
function U.SysWindowOpen()
  local i
  for i = 1, 13 do
    local fr = G("ContainerFrame" .. i)
    if fr and fr:IsShown() then return true end
  end
  for i = 1, #U.WIN_LIST do
    local fr = G(U.WIN_LIST[i])
    if fr and fr:IsShown() then return true end
  end
  return false
end

function U.UpdateChatBarVis()
  local blocked = U.SysWindowOpen()
  local bar = U.chatBar
  if bar then
    if DB.chatBar == false or blocked then bar:Hide() else bar:Show() end
  end
end

-- ---------- 拖动把手 ----------
local handle = lowFrame(CreateFrame("Button", "AIbarHandle", panel))
-- 把手放大：手机上原来的 96x18 太难点（判定范围 = 框体大小）
handle:SetWidth(U.TouchMode and 132 or 110)
handle:SetHeight(U.TouchMode and 26 or 22)
handle:SetPoint("BOTTOM", panel, "TOP", 0, 2)
handle:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 8,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
handle:SetBackdropColor(0.16, 0.15, 0.14, 0.9)
handle:SetBackdropBorderColor(0.45, 0.42, 0.38, 1)
local hl = handle:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
hl:SetPoint("CENTER", handle, "CENTER")
hl:SetText(L("拖动"))
pcall(function()
  local fn, sz = hl:GetFont()
  if fn then hl:SetFont(fn, (sz or 12) + (U.TouchMode and 3 or 1), "OUTLINE") end
end)

U.MakeDraggable(panel, handle, {
  canDrag = function() return DB.move end,
  -- 一开始拖动作条 1，就把“贴在它上面”的副条和配置按钮改成绝对坐标，
  -- 否则它们会跟着动作条 1 一起跑（1.56 用户反馈）
  onDown = function() U.DetachDeps() end,
  drop = function(pt, relf, rp, x, y) DB.anchor = { pt, rp, x, y } end,
})

function U.ClampToScreen(f)
  if not f or type(GetScreenWidth) ~= "function" then return end
  local W = UIParent:GetWidth()
  local H = UIParent:GetHeight()
  if not W or not H or W <= 0 or H <= 0 then
    local e = UIParent:GetEffectiveScale() or 1
    W = (GetScreenWidth() or 0) / e
    H = (GetScreenHeight() or 0) / e
  end
  if W <= 0 or H <= 0 then return end
  local L, T = f:GetLeft(), f:GetTop()
  local w, h = f:GetWidth(), f:GetHeight()
  if not L or not T or not w or not h then return end
  -- 允许外溢 40%（这个客户端的 UIParent 不等于可见画面）
  local ox = W * 0.4
  local oy = H * 0.4
  local dx, dy = 0, 0
  if L < -ox then dx = -ox - L end
  if L + w > W + ox then dx = (W + ox) - (L + w) end
  if T > H + oy then dy = (H + oy) - T end
  if T - h < -oy then dy = (-oy) - (T - h) end
  if dx ~= 0 or dy ~= 0 then
    local pt, relf, rp, x, y = f:GetPoint(1)
    if pt then
      f:ClearAllPoints()
      f:SetPoint(pt, relf or UIParent, rp or pt, (x or 0) + dx, (y or 0) + dy)
    end
  end
end

-- ---------- 背包整理按钮 ----------
do
  local b = CreateFrame("Button", "AIbarBagSortBtn", UIParent)
  b:SetWidth(56); b:SetHeight(56)
  if b.SetFrameStrata then b:SetFrameStrata("TOOLTIP") end
  if b.SetFrameLevel then b:SetFrameLevel(700) end
  b:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
  b:SetBackdropBorderColor(0.55, 0.44, 0.18, 1)
  local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  t:SetPoint("CENTER", b, "CENTER")
  t:SetText(U.L("整理"))
  b.lbl = t
  U.MakeDraggable(b, b, {
    canDrag = function() return true end,
    drop = function(pt, relf, rp, x, y)
      local l, bb = b:GetLeft(), b:GetBottom()
      if l and bb then
        DB.bagSortAnchor = { "BOTTOMLEFT", "BOTTOMLEFT", l, bb }
      else
        DB.bagSortAnchor = { pt, rp, x, y }
      end
      if U.tuneRefresh then pcall(U.tuneRefresh) end
    end,
    onClick = function()
      U.sortPress = (U.now or 0) + 0.15
      if U.bagSort then
        U.bagSort = nil
        U.sortFlash = (U.now or 0) + 0.8
        U.BagSay("整理已停止")
        return
      end
      if DB.sortConfirm == false then
        if U.BagSortStart then pcall(U.BagSortStart) end
        return
      end
      if not U.sortArm or (U.now or 0) > (U.sortUntil or 0) then
        U.sortArm = true
        U.sortUntil = (U.now or 0) + 3
        b.lbl:SetText(U.L("再次确认"))
        return
      end
      U.sortArm = nil
      b.lbl:SetText(U.L("整理"))
      if U.BagSortStart then pcall(U.BagSortStart) end
    end,
  })
  b:SetScript("OnEnter", function() this:SetBackdropColor(0.24, 0.22, 0.19, 0.98) end)
  b:SetScript("OnLeave", function() this:SetBackdropColor(0.16, 0.15, 0.14, 0.95) end)
  b:Hide()
  U.bagSortBtn = b
  U.regI18n(function()
    if U.ApplyBagSortBtn and (not U.BagOpen or U.BagOpen()) then pcall(U.ApplyBagSortBtn) end
  end)
end

function U.OpenBagSortCfg()
  -- 打开整理设置时退出微调模式，避免金框/点击层混在一起
  if U.tuneMode then
    U.tuneMode = false
    if U.TuneHide then pcall(U.TuneHide) end
    if U.tuneRefresh then pcall(U.tuneRefresh) end
    if U.SyncPanel then pcall(U.SyncPanel) end
    if U.modPaint then pcall(U.modPaint) end
  end
  local f = U.bagSortCfg
  if not f then
    f = CreateFrame("Frame", "AIbarBagSortCfg", UIParent)
    f:SetWidth(380); f:SetHeight(330)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    if f.SetFrameStrata then f:SetFrameStrata("TOOLTIP") end
    if f.SetFrameLevel then f:SetFrameLevel(600) end
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0.10, 0.09, 0.08, 0.97)
    f:SetBackdropBorderColor(0.55, 0.44, 0.18, 1)
    f:EnableMouse(true)
    local ti = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    ti:SetPoint("TOP", f, "TOP", 0, -14)
    ti:SetText(U.L("整理设置"))
    local secs = {}
    local function section(y, t)
      local fs = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      fs:SetPoint("TOPLEFT", f, "TOPLEFT", 20, y)
      fs:SetText(U.L(t))
      secs[#secs + 1] = fs
    end

    section(-56, "参与整理的背包")
    local bags = {}
    local i
    for i = 1, 5 do
      local b = CreateFrame("Button", nil, f)
      b:SetWidth(58); b:SetHeight(62)
      b:SetPoint("TOPLEFT", f, "TOPLEFT", 18 + (i - 1) * 69, -86)
      b:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                      tile = true, tileSize = 16, edgeSize = 8,
                      insets = { left = 2, right = 2, top = 2, bottom = 2 } })
      b:SetBackdropColor(0.14, 0.13, 0.11, 0.95)
      b:SetBackdropBorderColor(0.45, 0.38, 0.24, 1)
      local n = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      n:SetPoint("TOP", b, "TOP", 0, -8)
      n:SetText("背包" .. i)
      b.title = n
      local st = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      st:SetPoint("BOTTOM", b, "BOTTOM", 0, 10)
      b.state = st
      b.__bag = i - 1        -- 背包1 = 原生(0)
      b:SetScript("OnClick", function()
        DB.sortSkipBags = DB.sortSkipBags or {}
        local k = b.__bag
        DB.sortSkipBags[k] = (not DB.sortSkipBags[k]) or nil
        if U.BagSortCfgRefresh then U.BagSortCfgRefresh() end
        if U.Save then U.Save(true) end
      end)
      bags[i] = b
    end

    section(-172, "其它")
    local sbLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sbLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -208)
    sbLbl:SetText(U.L("炉石放最前"))
    local sbBtn = CreateFrame("Button", nil, f)
    sbBtn:SetWidth(64); sbBtn:SetHeight(28)
    sbBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 250, -202)
    sbBtn:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 8,
                        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    local sbt = sbBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    sbt:SetPoint("CENTER", sbBtn, "CENTER")
    sbBtn.txt = sbt
    sbBtn:SetScript("OnClick", function()
      DB.sortHearthFirst = not (DB.sortHearthFirst ~= false)
      if U.BagSortCfgRefresh then U.BagSortCfgRefresh() end
      if U.Save then U.Save(true) end
    end)

    local cfLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cfLbl:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -246)
    cfLbl:SetText(U.L("整理确认"))
    local cfBtn = CreateFrame("Button", nil, f)
    cfBtn:SetWidth(64); cfBtn:SetHeight(28)
    cfBtn:SetPoint("TOPLEFT", f, "TOPLEFT", 250, -240)
    cfBtn:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 8,
                        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    local cft = cfBtn:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    cft:SetPoint("CENTER", cfBtn, "CENTER")
    cfBtn.txt = cft
    cfBtn:SetScript("OnClick", function()
      DB.sortConfirm = not (DB.sortConfirm ~= false)
      if U.BagSortCfgRefresh then U.BagSortCfgRefresh() end
      if U.SaveSoon then pcall(U.SaveSoon) end
      if U.Flush then pcall(U.Flush, true) end
    end)

    local close = CreateFrame("Button", nil, f)
    close:SetWidth(120); close:SetHeight(26)
    close:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    close:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
                        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
                        tile = true, tileSize = 16, edgeSize = 8,
                        insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    close:SetBackdropColor(0.2, 0.18, 0.14, 0.95)
    close:SetBackdropBorderColor(0.45, 0.38, 0.24, 1)
    local ct = close:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    ct:SetPoint("CENTER", close, "CENTER")
    ct:SetText(U.L("关闭"))
    close:SetScript("OnClick", function() f:Hide() end)

    U.MakeDraggable(f, f, {
      canDrag = function() return true end,
      drop = function(pt, relf, rp, x, y) DB.bagSortCfgPos = { pt, rp, x, y } end,
    })
    if DB.bagSortCfgPos then
      local pp = DB.bagSortCfgPos
      f:ClearAllPoints()
      f:SetPoint(pp[1], UIParent, pp[2], pp[3], pp[4])
    end
    U.bagSortCfg = f
    U.bagSortCfgParts = { bags = bags, confirm = cfBtn, start = sbBtn, title = ti, secs = secs }
    f:Hide()
  end
  local p = U.bagSortCfgParts
  local i
  for i = 1, 5 do
    local b = p.bags[i]
    local off = DB.sortSkipBags and DB.sortSkipBags[b.__bag]
    b.state:SetText(U.L(off and "关" or "开"))
    b.state:SetTextColor(off and 0.85 or 0.55, off and 0.45 or 0.95, off and 0.45 or 0.60)
    b:SetBackdropBorderColor(off and 0.5 or 0.85, off and 0.4 or 0.75, off and 0.3 or 0.3, 1)
  end
  local hOn = DB.sortHearthFirst ~= false
  if p.start then
    p.start.txt:SetText(U.L(hOn and "开" or "关"))
    p.start:SetBackdropColor(hOn and 0.12 or 0.14, hOn and 0.24 or 0.13, hOn and 0.13 or 0.11, 0.95)
    p.start:SetBackdropBorderColor(hOn and 0.35 or 0.5, hOn and 0.75 or 0.38, hOn and 0.4 or 0.24, 1)
  end
  local cfOn = DB.sortConfirm ~= false
  if p.confirm then
    p.confirm.txt:SetText(U.L(cfOn and "开" or "关"))
    p.confirm:SetBackdropColor(cfOn and 0.12 or 0.14, cfOn and 0.24 or 0.13, cfOn and 0.13 or 0.11, 0.95)
    p.confirm:SetBackdropBorderColor(cfOn and 0.35 or 0.5, cfOn and 0.75 or 0.38, cfOn and 0.4 or 0.24, 1)
  end
  f:Show()
end


U.BagSortCfgRefresh = function()
  if U.bagSortCfg and U.bagSortCfg:IsShown() then U.OpenBagSortCfg() end
end

function U.DefaultRLTop()
  local gap2 = 6
  local function H(fr, d)
    if not fr or not fr.GetHeight then return d end
    local v = fr:GetHeight()
    if type(v) ~= "number" or v <= 0 then return d end
    local sc = fr.GetScale and fr:GetScale()
    if type(sc) == "number" and sc > 0 then v = v * sc end
    return v
  end
  local chatH = H(U.chatBar, 34)
  local resH = H(G("AIbarRes"), 60)
  local selfH = H(U.castSelf, 18)
  local tgtH = H(U.castTarget, 18)
  local targetH = H(G("AIbarUtiltarget"), 64)
  local jumpH = H(G("AIbarUtiljump"), 64)
  local rlH = H(G("AIbarRL"), 52)
  local sum = chatH + resH + selfH + tgtH + targetH + jumpH + rlH
  local _, vh = U.VisibleRect()
  if not vh or vh <= 0 then vh = 768 end
  local base = 80
  local gh = (U.TouchMode and 24 or 20) + 2
  if base + sum + gh * 6 > vh - 24 then
    gh = math.max(8, (vh - 24 - base - sum) / 6)
  end
  local y = base + chatH + gh + resH + gh + selfH + gh + tgtH + gh
  y = y + targetH + gh + jumpH + gh
  return y, rlH
end

function U.BagOpen()
  local names = { "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2",
                  "ContainerFrame3", "ContainerFrame4", "ContainerFrame5" }
  local i
  for i = 1, #names do
    local f = G(names[i])
    if f and f.IsShown and f:IsShown() then return true end
  end
  return false
end

function U.BagSay(t)
  if DEFAULT_CHAT_FRAME and DEFAULT_CHAT_FRAME.AddMessage then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd8c081" .. U.L(t) .. "|r")
  end
end

function U.ApplyBagSortBtn()
  local b = G("AIbarBagSortBtn")
  if not b then return end
  if DB.sortBtn == false then b:Hide(); return end
  local a = DB.bagSortAnchor
  if U.IsDragging and U.IsDragging(b) then return end
  local editSelNow = U.tuneMode and (DB.tuneSel or 1) == #U.NUDGE
  if DB.bagSortFollow and not U.BagOpen() and not editSelNow then
    b:Hide()
    return
  end
  local anchKey = "d"
  if type(a) == "table" and type(a[1]) == "string" and type(a[2]) == "string"
     and type(a[3]) == "number" and type(a[4]) == "number" then
    anchKey = a[1] .. "," .. a[2] .. "," .. a[3] .. "," .. a[4]
    if b.__anchKey ~= anchKey then
      b:ClearAllPoints()
      b.__anchKey = anchKey
      b:SetPoint(a[1], UIParent, a[2], a[3], a[4])
    end
  else
    -- 默认位置算了就不再每 0.15 秒重算/重设
    local t = GetTime()
    if not (b.__defT and t < b.__defT) then
      b.__defT = t + 1
      local dy, rlH = U.DefaultRLTop()
      b:ClearAllPoints()
      b.__anchKey = nil
      if dy then
        b:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, dy + (rlH or 52) + 8)
      else
        b:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -140, -180)
      end
    end
  end
  if U.sortArm and (U.now or 0) > (U.sortUntil or 0) then U.sortArm = nil end
  if not U.bagSort then
    local want = U.L(U.sortArm and "再次确认" or "整理")
    if b.__lblT ~= want then
      b.__lblT = want
      b.lbl:SetText(want)
    end
  end
  b:Show()
  if b.SetAlpha then pcall(b.SetAlpha, b, 1) end
  if b.EnableMouse then pcall(b.EnableMouse, b, true) end
  -- 老存档里可能存的是 CENTER/TOPRIGHT 之类的相对点，统一改存绝对坐标，避免“框锁在中间”
  if type(a) == "table" and a[1] and a[1] ~= "BOTTOMLEFT" then
    local l2, b2 = b:GetLeft(), b:GetBottom()
    if l2 and b2 then
      DB.bagSortAnchor = { "BOTTOMLEFT", "BOTTOMLEFT", l2, b2 }
    end
  end
end

local function applyHandles(on)
  local k, v
  for k, v in pairs(_G) do
    if type(k) == "string" and string.sub(k, 1, 5) == "AIbar" and type(v) == "table" and v.handle then
      local h = v.handle
      pcall(function()
        if on and v:IsShown() then h:Show() else h:Hide() end
      end)
    end
  end
end
U.ApplyHandles = applyHandles

function U.SetMovable(on)
  DB.move = on and true or false
  U.Geo = true
  if on then handle:Show() else handle:Hide() end
  applyHandles(DB.move)
  if U.ApplyRes then pcall(U.ApplyRes) end
  if U.UpdateCasts then pcall(U.UpdateCasts) end
  if U.ApplyClassBar then pcall(U.ApplyClassBar) end
end

-- ---------- RL 按钮 ----------
local rl = lowFrame(CreateFrame("Button", "AIbarRL", UIParent))
rl:SetWidth(84)
rl:SetHeight(52)
rl:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 8,
  insets = { left = 2, right = 2, top = 2, bottom = 2 },
})
rl:SetBackdropColor(0.30, 0.10, 0.09, 0.92)
rl:SetBackdropBorderColor(0.55, 0.35, 0.30, 1)
local rlTxt = rl:CreateFontString(nil, "OVERLAY", "GameFontNormal")
rlTxt:SetPoint("CENTER", rl, "CENTER")
rlTxt:SetText("|cffffdddd" .. U.L("重载") .. "|r")
U.rlTxt = rlTxt
U.regI18n(function() if U.rlTxt then U.rlTxt:SetText("|cffffdddd" .. U.L("重载") .. "|r") end end)
if DB.rlAnchor then
  rl:SetPoint(DB.rlAnchor[1], UIParent, DB.rlAnchor[2], DB.rlAnchor[3], DB.rlAnchor[4])
else
  rl:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -14, 160)
end

function U.ApplyRL()
  local r = G("AIbarRL")
  if not r then return end
  r:ClearAllPoints()
  if DB.rlAnchor then
    r:SetPoint(DB.rlAnchor[1], UIParent, DB.rlAnchor[2], DB.rlAnchor[3], DB.rlAnchor[4])
  else
    r:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -14, 160)
  end
end

U.MakeDraggable(rl, rl, {
  drop = function(pt, relf, rp, x, y) DB.rlAnchor = { pt, rp, x, y } end,
  onClick = function()
    -- 两次确认：第一次点变成“确认”，3 秒内再点才真的重载
    if not U.rlArm or (U.now or 0) > (U.rlUntil or 0) then
      U.rlArm = true
      U.rlUntil = (U.now or 0) + 3
      if U.rlTxt then U.rlTxt:SetText("|cffffdddd" .. U.L("确认") .. "|r") end
      return
    end
    U.rlArm = nil
    if U.rlTxt then U.rlTxt:SetText("|cffffdddd" .. U.L("重载") .. "|r") end
    if U.Save then U.Save(true) end
    if type(ReloadUI) == "function" then ReloadUI() end
  end,
})

-- 配置按钮：做成小地图旁边那种圆形图标按钮，点开配置面板
local cfgBtn = CreateFrame("Button", "AiBarCfgBtn", UIParent)
cfgBtn:SetWidth(32)
cfgBtn:SetHeight(32)
cfgBtn:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
cfgBtn.icon = cfgBtn:CreateTexture(nil, "BACKGROUND")
cfgBtn.icon:SetTexture("Interface\\Icons\\INV_Misc_Gear_01")
cfgBtn.icon:SetAllPoints(cfgBtn)
if cfgBtn.SetHighlightTexture then pcall(cfgBtn.SetHighlightTexture, cfgBtn, "Interface\\Buttons\\ButtonHilight-Square", "ADD") end
-- 配置面板是 DIALOG 层：按钮如果被拖到屏幕中间，打开面板后会正好被面板盖住，
-- 看起来就像“按钮不见了”。把按钮提到面板之上，永远看得见也点得到。
-- 配置图标压在原生背包/聊天等界面下面：LOW 层，避免盖住背包窗口
if cfgBtn.SetFrameStrata then pcall(cfgBtn.SetFrameStrata, cfgBtn, "LOW") end
if cfgBtn.SetFrameLevel then pcall(cfgBtn.SetFrameLevel, cfgBtn, 1) end
-- 图标按钮不再写字（小地图那块地方小），鼠标悬停给个提示
if cfgBtn.SetScript and GameTooltip then
  cfgBtn:SetScript("OnEnter", function()
    GameTooltip:SetOwner(cfgBtn, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("AiBar 配置"))
    GameTooltip:Show()
  end)
  cfgBtn:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function toggleConfig()
  local cf = G("AIbarConfig")
  if cf then
    if cf:IsShown() then cf:Hide() else cf:Show() end
  end
end

-- 固定在小地图正上方：不能拖动，按下出说明、点一下开关面板
cfgBtn:SetScript("OnMouseDown", function() U.ShowTip(cfgBtn, L("AiBar 配置｜点一下打开面板")) end)
cfgBtn:SetScript("OnMouseUp", function() U.HideTip() end)
cfgBtn:SetScript("OnClick", toggleConfig)

-- 角度：0 度 = 正右，逆时针为正；90 度 = 正上方
U.CfgAngleDeg = 90

function U.ChatCfgRadius()
  local mm = Minimap
  if not mm then return nil end
  local w = tonumber(mm:GetWidth()) or 0
  local h = tonumber(mm:GetHeight()) or 0
  local base = math.max(w, h)
  -- 这个客户端有些框体的尺寸会返回离谱值（0 或整个屏幕），夹一下，免得按钮飞到天边
  if base < 40 or base > 600 then base = 150 end
  local r = base / 2 + 12
  if r < 30 then r = 30 elseif r > 200 then r = 200 end
  return r
end

-- 偏移只算一次并缓存：反复开关面板/显隐按钮时不再重算，按钮就不会一点点挪位
function U.CfgPlace()
  if DB.cfgAnchor then
    cfgBtn:ClearAllPoints()
    cfgBtn:SetPoint(DB.cfgAnchor[1], UIParent, DB.cfgAnchor[2], DB.cfgAnchor[3], DB.cfgAnchor[4])
    return true
  end
  local mm = Minimap
  if not mm then return false end
  if not U.cfgOffX then
    local r = U.ChatCfgRadius() or 95
    local a = math.rad(U.CfgAngleDeg or 90)
    U.cfgOffX, U.cfgOffY = math.cos(a) * r, math.sin(a) * r
  end
  cfgBtn:ClearAllPoints()
  cfgBtn:SetPoint("CENTER", mm, "CENTER", U.cfgOffX, U.cfgOffY)
  return true
end

function U.CfgDefaultPoint()
  if U.CfgPlace() then return end
  cfgBtn:ClearAllPoints()
  cfgBtn:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -104, 160)
end

-- 默认布局：首次安装与“重置位置”都用它。
--   动作条 1 在底部居中；
--   动作条 2/3/4 右对齐竖排，2 在下、4 在上；
--   小按钮（职业 / 跳 / 目 / 配置 / RL）依次排在屏幕中线上。
-- 坐标按当前可见区域的比例算，换分辨率后重新执行一遍即可重新适配。
function U.EnsureNameplates()
  local list = { "nameplateShowEnemies", "nameplateShowAll", "nameplateShowEnemyCombat",
                 "showEnemyNameplates" }
  local i
  local okAny = false
  for i = 1, #list do
    local ok, cur = pcall(GetCVar, list[i])
    if ok and cur ~= nil and cur ~= "" then
      if cur ~= "1" then pcall(SetCVar, list[i], "1") end
      local ok2, now = pcall(GetCVar, list[i])
      if ok2 and now == "1" then okAny = true end
    end
  end
  return okAny
end

function U.ApplyDefaultLayout()
  local w, h = U.VisibleRect()
  if not w or w <= 0 then w = 1024 end
  if not h or h <= 0 then h = 768 end
  local right = -math.floor(w * 0.08)      -- 右边留 8%（保持原样，不再改动动作条位置）
  -- 图标默认 56；屏幕偏矮（<700）时按比例缩小，保证四条加把手放得下
  local icon = 56
  if h < 700 then icon = math.max(40, math.floor(56 * h / 768)) end
  local cell = icon + 8
  local barH = cell * 2 + 4
  local handleH = (U.TouchMode and 24 or 20) + 2   -- 把手高度：上面一条要避开它
  local gap = 10

  -- 动作条 1 贴屏幕底部，2/3/4 依次往上叠（以把手为锚点，避免压住上面那条）。
  -- 屏幕偏矮时按可用高度压缩间距，保证最上面那条连同把手也放得下。
  local y = 2
  local step = barH + handleH + gap
  local avail = h - y - handleH - barH      -- 从顶边倒推出来能用的高度
  if step * 3 > avail then step = math.floor(avail / 3) end
  if step < barH + 2 then step = barH + 2 end -- 再挤也不能让条互相压住
  DB.anchor = { "BOTTOMRIGHT", "BOTTOMRIGHT", right, y }
  DB.bar2Anchor = { "BOTTOMRIGHT", "BOTTOMRIGHT", right, y + step }
  DB.bar3Anchor = { "BOTTOMRIGHT", "BOTTOMRIGHT", right, y + step * 2 }
  DB.bar4Anchor = { "BOTTOMRIGHT", "BOTTOMRIGHT", right, y + step * 3 }

  -- 中线组件：从屏幕底部往上挨着排，按各自实际高度留 6px 间隙，不重叠也不散开
  local gap2 = 6
  local function FH(fr, def)
    if not fr or not fr.GetHeight then return def end
    local v = fr:GetHeight()
    if type(v) ~= "number" or v <= 0 then return def end
    local sc = fr.GetScale and fr:GetScale()
    if type(sc) == "number" and sc > 0 then v = v * sc end
    return v
  end

  -- 间距至少留出一个拖动把手的高度，避免把手压到下一个组件
  if U.ApplyRes then pcall(U.ApplyRes) end
  local chatH = FH(U.chatBar, 34)
  local resH = FH(G("AIbarRes"), 60)
  local selfH = FH(U.castSelf, 18)
  local tgtH = FH(U.castTarget, 18)
  local targetH = FH(G("AIbarUtiltarget"), 64)
  local jumpH = FH(G("AIbarUtiljump"), 64)
  local rlH = FH(G("AIbarRL"), 64)
  local sum = chatH + resH + selfH + tgtH + targetH + jumpH + rlH
  local base = 80
  local gh = (U.TouchMode and 24 or 20) + 2
  if base + sum + gh * 6 > h - 24 then
    gh = math.max(8, (h - 24 - base - sum) / 6)
  end
  local yb = base
  DB.chatAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + chatH + gh
  DB.resAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + resH + gh
  DB.castSelfAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + selfH + gh
  DB.castTargetAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + tgtH + gh
  DB.targetAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + targetH + gh
  DB.jumpAnchor = { "BOTTOM", "BOTTOM", 0, yb }
  yb = yb + jumpH + gh
  DB.rlAnchor = { "BOTTOM", "BOTTOM", 0, yb }

  -- 标记条贴屏幕顶部；聊天偏移归零
  DB.markAnchor = { "TOP", "TOP", 0, -8 }
  DB.markOffX, DB.markOffY = 0, 0
  DB.chatX, DB.chatY = 0, 0
end

-- 把「相对动作条 1」摆放的副条 2~4 改成屏幕绝对坐标。
-- 拖动动作条 1 时调用，位置保持当下不变，但之后不再联动。
-- 只重置指定的几个锚点，其它组件保持不动（每页各自的“重置位置”用）
do
  local KEYS = {
    "anchor", "bar2Anchor", "bar3Anchor", "bar4Anchor", "resAnchor",
    "castSelfAnchor", "castTargetAnchor", "jumpAnchor", "targetAnchor",
    "rlAnchor", "markAnchor", "chatAnchor", "lootAnchor",
    "cfgAnchor", "bagSortAnchor", "markOffX", "markOffY", "chatX", "chatY", "tcX", "tcY",
    "classAnchor",
  }
  function U.ResetAnchors(target)
    local saved = {}
    local i
    for i = 1, #KEYS do
      local k = KEYS[i]
      if not target[k] then saved[k] = DB[k] end
    end
    U.ApplyDefaultLayout()
    local k, v
    for k, v in pairs(saved) do DB[k] = v end
    U.cfgOffX, U.cfgOffY, U.cfgPlaced = nil, nil, nil
    U.Geo = true
    -- 强制副条重新读锚点，避免 __anchSig 缓存让它们“以为位置没变”
    local i
    for i = 2, 4 do
      local fr = U.extraBars and U.extraBars[i]
      if fr then fr.__anchSig = nil end
    end
    if U.ForceBarLayout then pcall(U.ForceBarLayout) end
    if U.ApplyExtra then pcall(U.ApplyExtra) end
    if U.ApplyRes then pcall(U.ApplyRes) end
    if U.ApplyCastAnchors then pcall(U.ApplyCastAnchors) end
    if U.UpdateCasts then pcall(U.UpdateCasts) end
    if U.ApplyUtil then pcall(U.ApplyUtil) end
    if U.ApplyRL then pcall(U.ApplyRL) end
    if U.ApplyMarks then pcall(U.ApplyMarks) end
    if U.ApplyChatBar then pcall(U.ApplyChatBar) end
    if U.ApplyCfgBtn then pcall(U.ApplyCfgBtn) end
    if U.ApplyClassBar then pcall(U.ApplyClassBar) end
    if U.Refresh then pcall(U.Refresh) end
  end
end

function U.DetachDeps()
  local i
  for i = 2, 4 do
    local fr = U.extraBars[i]
    if fr and fr:IsShown() and not U.IsDragging(fr) then
      local a = DB["bar" .. i .. "Anchor"]
      if (not a) or a[5] == "panel" then
        local b = U.BakeAnchor(fr)
        if b then
          fr:ClearAllPoints()
          fr:SetPoint(b[1], UIParent, b[2], b[3], b[4])
          DB["bar" .. i .. "Anchor"] = b
        end
      end
    end
  end
end

function U.ApplyCfgBtn()
  -- 只有第一次（或重置后没摆过）才设锚点；单纯显隐不碰位置
  if not U.cfgPlaced then
    U.cfgPlaced = true
    U.CfgDefaultPoint()
  end
  if DB.cfgBtn ~= false then cfgBtn:Show() else cfgBtn:Hide() end
end

-- 切语言后的提示框：明确告诉玩家“已切到哪种语言”，重载后界面才变
U.LANG_TIP = {
  zh = { title = "语言已切换", l1 = "界面语言已切换为中文", l2 = "重载界面后生效。" },
  en = { title = "Language changed", l1 = "Interface language is now English.", l2 = "Reload the UI to apply." },
}
function U.LangReloadTip(code)
  code = code or U.CurLang()
  local tip = U.LANG_TIP[code] or U.LANG_TIP.en
  local f = _G.AIbarLangTip
  if not f then
    f = CreateFrame("Frame", "AIbarLangTip", UIParent)
    f:SetWidth(330)
    f:SetHeight(156)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 60)
    f:SetFrameStrata("TOOLTIP")
    f:SetFrameLevel(200)
    if f.SetToplevel then f:SetToplevel(true) end
    f:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 12,
      insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    f:SetBackdropColor(0, 0, 0, 0.92)
    f:SetBackdropBorderColor(1, 0.82, 0, 1)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    f.title:SetPoint("TOP", f, "TOP", 0, -18)
    f.l1 = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.l1:SetPoint("TOP", f, "TOP", 0, -48)
    f.l2 = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    f.l2:SetPoint("TOP", f, "TOP", 0, -66)
    local function mk(text, x, fn)
      local b = CreateFrame("Button", nil, f)
      b:SetWidth(122)
      b:SetHeight(28)
      b:SetPoint("BOTTOM", f, "BOTTOM", x, 16)
      b:SetBackdrop({
        bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
      })
      b:SetBackdropColor(0.18, 0.16, 0.12, 0.95)
      b:SetBackdropBorderColor(0.55, 0.46, 0.3, 1)
      b.lbl = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
      b.lbl:SetPoint("CENTER", b, "CENTER", 0, 0)
      b:SetScript("OnClick", fn)
      return b
    end
    f.ok = mk("立即重载", -66, function() ReloadUI() end)
    f.cancel = mk("稍后", 66, function() f:Hide() end)
  end
  f.title:SetText(tip.title)
  f.l1:SetText(tip.l1)
  f.l2:SetText(tip.l2)
  f.ok.lbl:SetText(U.L("立即重载"))
  f.cancel.lbl:SetText(U.L("稍后"))
  f:Show()
end

function U.SetRL(on)
  if on == nil then on = true end
  DB.rlButton = on and true or false
  if on then rl:Show() else rl:Hide() end
end

-- ---------- 循环 ----------
-- 逐帧动画：冷却扇形与平砍条都在这里画，跟手不卡
local function paintSweep(b, now)
  local s, d = b.__cs, b.__cd
  if s and d and d > 0 then
    local left = s + d - now
    if left > 0 then
      setCdFrame(b, left / d)
      if not b.__cdOn then
        b.__cdOn = true
        if b.cdArt then b.cdArt:Show() end
      end
      return
    end
  end
  if b.__cdOn then
    b.__cdOn = false
    b.__cs, b.__cd = nil, nil
    if b.cdArt then b.cdArt:Hide() end
  end
end

local function swingSpeedNow()
  -- 主副手共用一条计时：用实测间隔（两手都算）更贴近实际挥砍节奏，
  -- 没测到之前先用客户端攻速
  if swingSpeed and swingSpeed > 0.5 and swingSpeed < 5 then return swingSpeed end
  if type(UnitAttackSpeed) == "function" then
    local ok, v = pcall(UnitAttackSpeed, "player")
    if ok and type(v) == "number" and v > 0.5 and v < 5 then return v end
  end
  return 2
end

function U.UpdateAnim()
  local now = GetTime()
  U.UpdateFlash()
  local j
  for j = 1, COUNT do paintSweep(U.buttons[j], now) end
  local n
  for n = 2, 4 do
    local fr = U.extraBars[n]
    if fr and fr:IsShown() then
      local k
      for k = 1, COUNT do paintSweep(fr.buttons[k], now) end
    end
  end
  if DB.resSwing and resF:IsShown() then
    local bw = (DB.resWidth or 200) * FS() - 10
    local slots = { 16, 17, 18 }
    if not (U.wpnList and #U.wpnList > 0) then
      -- 没读到武器（提示解析失败/空手）：退回单条计时
      local spd0 = swingSpeedNow()
      local el0 = 0
      if swingOn then
        el0 = now - swingT
        if el0 < 0 then el0 = 0 end
        if el0 > spd0 * 1.6 then swingT = now el0 = 0 end
        if el0 > spd0 then el0 = spd0 end
      end
      U.swingRemain = spd0 - el0
      local bar0 = U.swBars and U.swBars[1]
      if bar0 then
        local frac0 = spd0 > 0 and (el0 / spd0) or 0
        if bar0.__last ~= frac0 then
          bar0.__last = frac0
          bar0:SetWidth(math.max(2, bw * frac0))
        end
      end
      return
    end
    local vi
    for vi = 1, 3 do
      local bar = U.swBars and U.swBars[vi]
      local w = U.wpn and U.wpn[slots[vi]]
      local el, spd = 0, 0
      if w then
        spd = w.eff or w.spd or 2
        if w.last and w.last > 0 then
          el = now - w.last
          if el < 0 then el = 0 end
          -- 没在挥砍就停在空条，不假装重新开始（否则射击时近战条也在动）
          if el > spd then el = spd end
          if el > spd then el = spd end
        end
      end
      if vi == 1 then U.swingRemain = (spd > 0) and (spd - el) or 0 end
      if bar then
        local frac = (spd > 0) and (el / spd) or 0
        if bar.__last ~= frac then
          bar.__last = frac
          bar:SetWidth(math.max(2, bw * frac))
        end
      end
    end
  end
end

do
  -- 图标贴图预加载：换到潜行页时 12 张新图标要在客户端里解码，手机上会卡好几秒。
  -- 这些贴图必须**真的在屏幕上渲染**才会触发加载（之前放到屏幕外+几乎透明，等于没预热），
  -- 所以用 2×2 像素的可见小贴图贴在左下角，肉眼就是一个点，不影响使用。
  U.preTex = {}
  local i
  for i = 1, 12 do
    local t = UIParent:CreateTexture(nil, "BACKGROUND")
    t:SetWidth(2); t:SetHeight(2)
    t:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", 0, 0)
    t:SetAlpha(1)
    t:Show()
    U.preTex[i] = t
  end
end

-- 每步预加载一个槽位：先预热潜行页 73~84（进潜行最容易卡），再预热正常页 1~12
function U.PreloadStep()
  local idx = (U.preIdx or 0) + 1
  -- 先预热潜行页 73~84，再把 1~72 全部过一遍：
  -- 这个客户端第一次用到某张图标才解码，首次战斗/切页会卡，提前铺开
  if idx > 84 then return end
  U.preIdx = idx
  local slot
  if idx <= 12 then slot = idx + 72   -- 73 ~ 84
  else slot = idx - 12 end            -- 1 ~ 72
  local tex = GetActionTexture(slot)
  local t = U.preTex[((idx - 1) % 12) + 1]
  if t and tex then t:SetTexture(tex) end
end

-- 这个客户端没有 os 库（os 是 nil，不是 nil 的字段），
-- 所以不能写 os.clock 甚至 os.clock and ...，必须先用 type(os) 判一下。

local acc, acc2, acc3, accX, acc4, acc5 = 0, 0, 0, 0, 0, 0
local wasStealth = false
local ticker = CreateFrame("Frame")
ticker:SetScript("OnUpdate", function()
  -- 这一帧的时间戳只取一次，下面十几处条件判断共用
  local now = GetTime()
  local gap = U.frameAt and (now - U.frameAt) or 0
  U.frameAt = now

  -- 帧间隔只归一化一次：单帧值 > 1 视为毫秒（手机客户端可能是 16 左右）。
  -- 长按 3 秒、各处节拍累加都用这个 dt，避免毫秒单位把 5 秒存档算成每帧一次。
  local dt = arg1 or 0
  if dt > 1 then dt = dt / 1000 end
  -- 二分排查用：/abc light core 可整块停掉主循环
  if U.off and U.off.core then return end
  -- 后台切回（真实时间跳变）：取消待定的长按，避免自动弹出技能选择框
  if dt > 1 or gap > 1.5 then
    U.pressSlot = nil
    U.pressFresh = nil
    U.pressT = U.now or 0
    U.pressBlock = (U.now or 0) + 0.8
    U.resumeAt = U.now or 0
    dt = 0.05
  end
  U.now = (U.now or 0) + dt
  if U.rlArm and (U.now or 0) > (U.rlUntil or 0) then
    U.rlArm = nil
    if U.rlTxt then U.rlTxt:SetText("|cffffdddd" .. U.L("重载") .. "|r") end
  end
  if DB.bagSortFollow and U.ApplyBagSortBtn then
    U.followT = (U.followT or 0) + dt
    if U.followT > 0.15 then
      U.followT = 0
      pcall(U.ApplyBagSortBtn)
    end
  end
  if U.sortArm and (U.now or 0) > (U.sortUntil or 0) then U.sortArm = nil end
  do
    local bb = G("AIbarBagSortBtn")
    if bb and bb.lbl then
      -- 只在状态变化时改文字/颜色，避免每帧触发字体排版
      local lbl, br, bg, ba
      if U.bagSort then
        local q = U.bagSort
        local pct = ""
        if q.dest and q.i then
          local at = q.i
          if at > #q.dest then at = #q.dest end
          pct = " " .. at .. "/" .. #q.dest
        end
        lbl = U.L("整理中") .. pct
        br, bg = { 1, 0.82, 0.25 }, { 0.22, 0.19, 0.10 }
        ba = 0.55 + 0.35 * math.abs(math.sin((U.now or 0) * 3))
      elseif (U.now or 0) < (U.sortFlash or 0) then
        lbl = U.L("整理")
        br, bg = { 0.3, 0.95, 0.4 }, { 0.14, 0.26, 0.14 }
      elseif (U.now or 0) < (U.sortPress or 0) then
        lbl = U.L(U.sortArm and "再次确认" or "整理")
        br, bg = { 0.85, 0.7, 0.3 }, { 0.10, 0.09, 0.08 }
      else
        lbl = U.L(U.sortArm and "再次确认" or "整理")
        br, bg = { 0.55, 0.44, 0.18 }, { 0.16, 0.15, 0.14 }
      end
      if bb.__lblT ~= lbl then
        bb.__lblT = lbl
        bb.lbl:SetText(lbl)
      end
      local bk = (br and br[1] or 0) * 1000 + (bg and bg[1] or 0) + (ba or -1)
      if bb.__colK ~= bk then
        bb.__colK = bk
        bb:SetBackdropColor(bg[1], bg[2], bg[3], 0.95)
        bb:SetBackdropBorderColor(br[1], br[2], br[3], ba or 1)
      elseif ba and math.abs((bb.__ba or -1) - ba) > 0.05 then
        bb.__ba = ba
        bb:SetBackdropBorderColor(br[1], br[2], br[3], ba)
      end
    end
  end
  if U.bagSort and U.BagSortStep then U.BagSortStep() end
  if U.saveDue and U.now >= U.saveDue then
    U.saveDue = nil
    U.Save(true)
  end
  if not DB.castOn then
    local cs, ct = U.castSelf, U.castTarget
    if cs and cs.IsShown and cs:IsShown() then pcall(cs.Hide, cs) end
    if ct and ct.IsShown and ct:IsShown() then pcall(ct.Hide, ct) end
  end
  if U.pressSlot and U.mouseOK and type(IsMouseButtonDown) == "function" then
    local okd, down = pcall(IsMouseButtonDown, "LeftButton")
    if okd and not down then U.pressSlot = nil end
  end
  if U.pressSlot then
    -- 切回前台前就按下的，一律作废，不再补开选择框
    if (U.pressT or 0) < (U.resumeAt or 0) then
      U.pressSlot = nil
      U.pressFresh = nil
    elseif (U.now - (U.pressT or 0)) > 8 then
      U.pressSlot = nil
      U.pressFresh = nil
    elseif U.now - (U.pressT or 0) >= 3 then
      local ps = U.pressSlot
      U.pressSlot = nil
      if ps and GetActionTexture(ps) and not DB.skillLock then
        U.pressSwapped = true
        U.OpenPicker(ps)
      end
    end
  end


  -- 先存档：这段放在最前面，后面任何一段报错都不会把这次的设置改动丢掉
  -- 定时兜底存盘放到 30 秒：每次 Save 要重写账号/角色/镜像三份存档，
  -- 手机上 5 秒一次会造成周期性卡顿；真正改动都会主动 Save(true)
  acc3 = acc3 + dt
  if acc3 > 30 then
    acc3 = 0
    U.Save()
  end

  -- 分帧推进原生潜游按钮扫描（每次 20 个框体，不再一口气冻住）
  if not U.utilScanDone and DB.modUtil ~= false then U.ScanUtilChunk(20) end

  -- 空闲时慢慢预热两个页面的图标贴图（战斗里不跑，避免影响手感）
  -- 客户端登录后会把原生姿态/形态栏重新显示出来，这里持续压住它，
  -- 避免“刚进游戏先看到原生条、一两秒后才换成自己的”那一下闪烁
  U.cbAcc = (U.cbAcc or 0) + dt
  if U.cbAcc > 0.3 then
    U.cbAcc = 0
    if U.UpdateChatBarVis then pcall(U.UpdateChatBarVis) end
    if U.TickClassBar then pcall(U.TickClassBar) end
  end

  if U.tuneRedo and (U.now or 0) >= U.tuneRedo then
    U.tuneRedo = nil
    if U.tuneMode and U.tuneRefresh then pcall(U.tuneRefresh) end
  end

  U.ebAcc = (U.ebAcc or 0) + dt
  if U.ebAcc > 0.2 then
    U.ebAcc = 0
    if U.BagOpen and U.BagOpen() then U.ThumbSync() end
    if not U.__chatHook then U.HookChatOpen() end
  end

  if U.tipHideAt and now >= U.tipHideAt then
    U.tipHideAt = nil
    if type(GameTooltip.Hide) == "function" then pcall(GameTooltip.Hide, GameTooltip) end
  end


  -- 动作条/技能变化：整帧只刷新一次，而且只换图标文字，不做宠物条/职业条重挂
  if (U.stealthTries or 0) > 0 then
    U.stealthTick = (U.stealthTick or 0) + dt
    if U.stealthTick > 0.2 then
      U.stealthTick = 0
      U.stealthTries = U.stealthTries - 1
      if DB.modBar ~= false then
        resetTexCache()
        U.Refresh(true)
      end
      if U.RefreshExtra then pcall(U.RefreshExtra) end
    end
  end

  if U.barDirty then
    U.barDirty = false
    resetTexCache()
    U.Refresh(true)
    do
      local nb2
      for nb2 = 2, 4 do
        local fr2 = U.extraBars[nb2]
        if fr2 then fr2.__nextTxt = 0 end
      end
    end
    updateExtra()
    U.UpdateStates()
    U.UpdateTint()
  end

  if (U.dragCount or 0) > 0 then U.UpdateDrags() end
  -- 动画帧率减半：手机上肉眼看不出差别，省一半每帧开销
  U.animTick = (U.animTick or 0) + 1
  if U.animTick % 2 == 0 then U.UpdateAnim() end

  acc = acc + dt
  if acc > 0.1 then
    acc = 0
    U.UpdateStates()
    -- 只有条子在显示时才每 0.1 秒推进，其余交给事件
    if U.previewSelf or U.previewTarget or U.castSelf:IsShown() or U.castTarget:IsShown() then
      U.UpdateCasts()
    end
  end

  accX = accX + dt
  if accX > 0.3 then
    accX = 0
    -- 职业标每秒兜底刷新：尺寸/位置改了一定会跟上
    if U.UpdateTargetClass then pcall(U.UpdateTargetClass) end
    updateExtra()
    U.UpdateTint()
    -- 仅战斗：进出战斗要主动显示/隐藏（不能在 updateRes 里等它自己跑）
    if DB.resCombatOnly and U.ApplyRes then
      local inC = (type(UnitAffectingCombat) == "function") and UnitAffectingCombat("player") and true or false
      if inC ~= (resF:IsShown() and true or false) then pcall(U.ApplyRes) end
    end
    if resF:IsShown() then updateRes() end
    local stNow, changed = U.RefreshStealth()
    if changed and stNow ~= wasStealth then
      wasStealth = stNow
      if not U.stSkip then
        resetTexCache()
        U.Refresh(true)   -- 潜行换页只换图标，不做整条重排
      end
    end
  end

  U.preAcc = (U.preAcc or 0) + dt
  if U.preAcc > 0.15 and (U.preIdx or 0) < 24 then
    U.preAcc = 0
    if not UnitAffectingCombat("player") then U.PreloadStep() end
  end

  acc5 = acc5 + dt
  if acc5 > 0.5 then
    acc5 = 0
    -- 施法中已由 0.1 秒档推进；这里只在没有施法条显示时兜底，避免每秒刷 12 次
    if not (U.previewSelf or U.previewTarget or U.castSelf:IsShown() or U.castTarget:IsShown()) then
      U.UpdateCasts(true)
    end
  end

  acc2 = acc2 + dt
  if acc2 > 4 then
    acc2 = 0
    U.Refresh()
  end

  if U.layoutRefresh and (U.now or 0) >= U.layoutRefresh then
    U.layoutRefresh = nil
    if U.ApplyDefaultLayout then pcall(U.ApplyDefaultLayout) end
  end
  if U.PendingClamp then
    local pc = U.PendingClamp
    U.PendingClamp = nil
    U.ClampToScreen(pc)
  end

  acc4 = acc4 + dt
  if acc4 > 3 then
    acc4 = 0
    -- 模块重设是重活（原生框体反复 Hide 会触发客户端布局重建），
    -- 统一放到 15 秒块里，3 秒块只做轻量的帧内判断
    if not (U.off and U.off.mods) and (U.modDirty or now >= (U.modNext or 0)) then
      U.modDirty = nil
      U.modNext = now + 15
      if not U.preStealthDone and U.PreloadStealthIcons then
        pcall(U.PreloadStealthIcons)
      end
      if not U.arrowDone and U.AmplifyArrows then
        local an = U.AmplifyArrows()
        if an and an > 0 then U.arrowDone = true end
      end
      if DB.modUtil ~= false then U.HideUtilNative() end
      U.Geo = true
      U.ApplyModules()
    end
  end

end)

-- ---------- 事件驱动刷新 ----------
-- 换技能 / 学新技能 / 切页 / 进世界时马上重扫图标，不再等 2 秒的兜底轮询。
-- 这些事件都不带参数，直接整条重扫最省事，而且频率很低。
do  -- 用 do 包起来：主块局部变量已接近 200 上限，块内的局部出了块就释放
local barEv = CreateFrame("Frame")
local BAR_EVENTS = { "ACTIONBAR_SLOT_CHANGED", "SPELLS_CHANGED", "PLAYER_LEVEL_UP",
                     "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
                     "PLAYER_ENTERING_WORLD", "BAG_UPDATE", "BAG_UPDATE_COOLDOWN",
                     "UPDATE_SHAPESHIFT_FORMS", "UNIT_DISPLAYPOWER" }
local bei
for bei = 1, #BAR_EVENTS do pcall(barEv.RegisterEvent, barEv, BAR_EVENTS[bei]) end
pcall(barEv.RegisterEvent, barEv, "UPDATE_MACROS")
barEv:SetScript("OnEvent", function()
  if not U.Ready then return end      -- 登录前的事件先忽略，等 loader 初始化完
  -- 换页/换技能时客户端是按“每个格子一条”连发事件的（一页 12 条）。
  -- 以前每条都当场整条刷新，一次换页就重跑十几遍 ApplyPet/AIbarRes，
  -- 这些重挂在客户端侧要好几秒（就是潜行换页卡 2~4 秒的真凶）。
  -- 现在只打标记，主循环下一帧合并成一次轻量刷新。
  if event == "UPDATE_MACROS" then
    U.barDirty = true
    U.actNameCache = {}
    return
  end
  -- 背包变动（喝光/补货）要立刻重算数量和“用光变暗”，不能等 1 秒慢档
  if event == "BAG_UPDATE" or event == "BAG_UPDATE_COOLDOWN" then
    U.itemCnt = nil
    U.texScanAt = nil
    if U.ScanBagItemTex then pcall(U.ScanBagItemTex) end
    if U.CacheActionItems then pcall(U.CacheActionItems) end
    if U.RefreshExtra then pcall(U.RefreshExtra) end
    if U.UpdateTint then pcall(U.UpdateTint) end
    return
  end
  U.barDirty = true
  U.actNameCache = {}                 -- 换过技能，物品名缓存作废
  U.preIdx = 0                        -- 技能变了，预加载要重来
end)
end

-- ---------- 命令 ----------
-- ---------- 背包整理 ----------
local bagSay = U.BagSay

function U.BagSortLinks(bag, slot)
  local link = GetContainerItemLink and GetContainerItemLink(bag, slot)
  return link
end

local function SORT_SUB(class, sub, name)
  local n = string.lower(name or "")
  local function has(k)
    return string.find(n, k, 1, true) ~= nil
  end
  if class == "Consumable" or class == "消耗品" then
    if has("药水") or has("药剂") or has("合剂") or has("potion") then return 1 end
    return 2
  end
  if class == "Trade Goods" or class == "商品" then
    if has("肉") or has("鱼") or has("虾") or has("蛋") or has("奶") or has("蘑菇") then return 30 end
    if has("布") or has("cloth") then return 31 end
    if has("皮") or has("leather") then return 32 end
    if has("矿") or has("锭") or has("ore") or has("bar") then return 33 end
    if has("草") or has("花") or has("根") or has("叶") or has("herb") then return 34 end
    if has("宝石") or has("水晶") or has("gem") then return 35 end
    return 36
  end
  return 0
end

local EQUIP_WORDS = { "剑", "斧", "锤", "匕首", "小刀", "刀", "弓", "枪", "法杖", "魔杖",
  "杖", "拳套", "盾", "头盔", "头巾", "肩", "胸甲", "护甲", "皮甲", "锁甲", "板甲",
  "袍", "手套", "护手", "腰带", "护腕", "护腿", "靴", "鞋", "戒指", "项链", "披风",
  "饰品", "图腾", "圣契", "神像" }

local function nameLooksGear(name)
  if type(name) ~= "string" or name == "" then return false end
  local i
  for i = 1, #EQUIP_WORDS do
    if string.find(name, EQUIP_WORDS[i], 1, true) then return true end
  end
  return false
end

local TYPE_CANDS = {
  equip = { "ITEM_CLASS_WEAPON", "ITEM_CLASS_ARMOR" },
  container = { "ITEM_CLASS_CONTAINER" },
  consume = { "ITEM_CLASS_CONSUMABLE" },
  trade = { "ITEM_CLASS_TRADE_GOODS", "ITEM_CLASS_RECIPE" },
  quest = { "ITEM_CLASS_QUEST" },
}

local TYPE_LIT = {
  ["Armor"] = "equip", ["Weapon"] = "equip", ["护甲"] = "equip", ["武器"] = "equip",
  ["Container"] = "container", ["容器"] = "container",
  ["Consumable"] = "consume", ["消耗品"] = "consume",
  ["Trade Goods"] = "trade", ["商品"] = "trade", ["Recipe"] = "trade", ["配方"] = "trade",
  ["Quest"] = "quest", ["任务物品"] = "quest",
  ["Reagent"] = "reagent", ["材料"] = "reagent",
  ["Projectile"] = "projectile", ["弹药"] = "projectile",
  ["Quiver"] = "container", ["箭袋"] = "container",
  ["Key"] = "quest", ["钥匙"] = "quest",
  ["Junk"] = "junk", ["垃圾"] = "junk",
  ["Miscellaneous"] = "misc", ["杂项"] = "misc",
}

local CAT_RANK2 = { equip = 10, container = 25, consume = 30, trade = 40,
  reagent = 45, projectile = 55, quest = 60, misc = 80, junk = 90 }

local function typeCat(itemType)
  if type(itemType) ~= "string" or itemType == "" then return end
  local c = TYPE_LIT[itemType]
  if c then return c end
  local name, list
  for name, list in pairs(TYPE_CANDS) do
    local i
    for i = 1, #list do
      local v = _G[list[i]]
      if type(v) == "string" and v ~= "" and v == itemType then return name end
    end
  end
end

U.sortInfoCache = {}

function U.SortInfo(link)
  local hit = U.sortInfoCache[link]
  if hit then return hit[1], hit[2], hit[3], hit[4], hit[5], hit[6], hit[7] end
  local id = tonumber(string.match(link or "", "item:(%d+)"))
  local name, quality, itemType, subType, maxStack, eqLoc
  local reliable = false   -- 只缓存客户端真给过物品信息的；兜底猜的分类不缓存
  if type(GetItemInfo) == "function" then
    local ok, a, _, c, _, t, sb, ms, el = pcall(GetItemInfo, id or link)
    if ok and type(a) == "string" then
      name, quality, itemType, subType, maxStack, eqLoc = a, c, t, sb, ms, el
      reliable = true
    end
    if not name then
      local ok2, a2, _, c2, _, _, tc, sc, _, el2 = pcall(GetItemInfo, link)
      if ok2 and type(a2) == "string" then
        name, quality, itemType, subType, eqLoc = a2, c2, tc, sc, el2
        reliable = true
      end
    end
  end
  if not name and type(link) == "string" then
    name = string.match(link, "%[(.-)%]") or link
  end
  if not name then return end
  if type(itemType) ~= "string" or itemType == "" then
    local ok3, a3, _, _, _, _, c3, s3, _, e3 = pcall(GetItemInfo, link)
    if ok3 and type(c3) == "string" then
      itemType, subType = c3, s3
      if (not eqLoc or eqLoc == "") and type(e3) == "string" then eqLoc = e3 end
    end
  end
  local cat
  if type(eqLoc) == "string" and eqLoc ~= "" then
    cat = 10
  else
    local tc = typeCat(itemType)
    if tc then cat = CAT_RANK2[tc] or 80 end
  end
  if not cat then
    if nameLooksGear(name) then cat = 10 else cat = 80 end
  end
  local rec = { name, quality or 0, itemType, subType, cat,
    SORT_SUB(itemType, subType, name), tonumber(maxStack) or 1 }
  if reliable then U.sortInfoCache[link] = rec end
  return rec[1], rec[2], rec[3], rec[4], rec[5], rec[6], rec[7]
end

function U.BagSortBags()
  local list = { 0 }
  DB.sortSkipBags = DB.sortSkipBags or {}
  if DB.sortSkipBags[0] then list = {} end
  local i
  for i = 1, 4 do
    if not DB.sortSkipBags[i] then
      local n = GetContainerNumSlots and GetContainerNumSlots(i) or 0
      if n and n > 0 then list[#list + 1] = i end
    end
  end
  return list
end

function U.BagScreenOrder(bags)
  local out, pos = {}, {}
  local i
  for i = 1, #bags do
    local b = bags[i]
    local f = G("ContainerFrame" .. (b + 1))
    local t, l
    if f and f.GetTop then local ok, v = pcall(f.GetTop, f) if ok then t = v end end
    if f and f.GetLeft then local ok, v = pcall(f.GetLeft, f) if ok then l = v end end
    pos[b] = { top = t, left = l, idx = i }
    out[i] = b
  end
  table.sort(out, function(a, c)
    local pa, pc = pos[a], pos[c]
    if pa.top and pc.top and pa.top ~= pc.top then return pa.top > pc.top end
    if pa.top and not pc.top then return true end
    if pc.top and not pa.top then return false end
    if pa.left and pc.left and pa.left ~= pc.left then return pa.left < pc.left end
    return pa.idx < pc.idx
  end)
  return out
end

local function bagCount(bag, slot)
  local cnt, locked
  if type(GetContainerItemInfo) == "function" then
    local ok, _, c, l = pcall(GetContainerItemInfo, bag, slot)
    if ok then cnt, locked = c, l end
  end
  return tonumber(cnt) or 1, locked and true or false
end

function U.BagRecAt(bag, slot)
  local link = U.BagSortLinks(bag, slot)
  if not link then return nil end
  local name, quality, itemType, subType, cat, srank, maxStack = U.SortInfo(link)
  local cnt, locked = bagCount(bag, slot)
  return {
    bag = bag, slot = slot, link = link,
    name = name or link, quality = quality or 0,
    cat = cat or 80, sub = srank or 0,
    cls = tostring(itemType or "") .. "|" .. tostring(subType or ""),
    maxStack = tonumber(maxStack) or 1, count = cnt, locked = locked,
  }
end

local function cursorBusy()
  return (CursorHasItem and CursorHasItem()) and true or false
end

local function doMove(src, dst)
  if not src or not dst then return false end
  if src.locked then return false end
  pcall(PickupContainerItem, src.bag, src.slot)
  if not cursorBusy() then return false end
  pcall(PickupContainerItem, dst.bag, dst.slot)
  if cursorBusy() then
    pcall(PickupContainerItem, src.bag, src.slot)
  end
  return not cursorBusy()
end

local function snapshotList(dest)
  local list, n = {}, #dest
  local i
  for i = 1, n do list[i] = U.BagRecAt(dest[i].bag, dest[i].slot) end
  return list
end

function U.BagSortStart()
  if type(PickupContainerItem) ~= "function" then bagSay("客户端不支持整理背包"); return end
  if UnitAffectingCombat and UnitAffectingCombat("player") then bagSay("战斗中不能整理背包"); return end
  if U.bagSort then return end
  local bags = U.BagScreenOrder(U.BagSortBags())
  local startBag = 0
  local dest = {}
  local bi, sl
  for bi = 1, #bags do
    local n = GetContainerNumSlots(bags[bi]) or 0
    for sl = 1, n do dest[#dest + 1] = { bag = bags[bi], slot = sl } end
  end
  local items = 0
  local i
  for i = 1, #dest do
    if U.BagSortLinks(dest[i].bag, dest[i].slot) then items = items + 1 end
  end
  U.sortMoves, U.sortSkips = 0, 0
  U.sortInfo = string.format("起点=背包%d 格子=%d 物品=%d", startBag + 1, #dest, items)
  U.sortDbg = string.format("dest=%d items=%d holes=%d", #dest, items, #dest - items)
  if items == 0 then
    bagSay("没有读到背包物品")
    return
  end
  U.bagSort = { dest = dest, moves = 0, maxMoves = #dest * 2 + 12,
    next = (U.now or 0) + 0.05, stall = 0 }
  bagSay("正在整理背包")
end

function U.BagSortStep()
  local q = U.bagSort
  if not q then return end
  if UnitAffectingCombat and UnitAffectingCombat("player") then
    U.bagSort = nil
    bagSay("战斗中不能整理背包")
    return
  end
  local now = U.now or 0
  if now < (q.next or 0) then return end
  if q.verify then
    local v = q.verify
    local rec = U.BagRecAt(v.bag, v.slot)
    if rec and rec.link == v.link then
      q.verify, q.stall = nil, 0
      q.next = now + 0.04
      return
    end
    if now < (v.dl or 0) then return end
    q.verify = nil
    q.unverified = (q.unverified or 0) + 1
    q.stall = (q.stall or 0) + 1
    if q.unverified >= 6 then
      U.bagSort = nil
      U.sortDbg = "unverified"
      bagSay("整理中止：客户端不确认移动")
      return
    end
    q.next = now + 0.05
    return
  end
  if cursorBusy() then
    U.bagSort = nil
    bagSay("整理已停止：光标上有物品")
    return
  end
  if (U.sortMoves or 0) > (q.maxMoves or 999) or (q.stall or 0) > 12 then
    U.bagSort = nil
    bagSay("整理已中止")
    return
  end
  local dest, n = q.dest, #q.dest
  local list = snapshotList(dest)
  local function isHearth(rec)
    if not rec or not rec.link then return false end
    local id = tonumber(string.match(rec.link, "item:(%d+)"))
    return id == 6948 or (string.find(rec.link, "炉石", 1, true) ~= nil)
  end

  -- 炉石固定到「原生背包第一格」，没有原生背包才用顺序第一格
  if DB.sortHearthFirst ~= false then
    local hTarget = 1
    local i2
    for i2 = 1, n do
      if dest[i2].bag == 0 and dest[i2].slot == 1 then hTarget = i2 break end
    end
    local hj
    for i2 = 1, n do
      if isHearth(list[i2]) then hj = i2 break end
    end
    if hj and hj ~= hTarget then
      local first = list[hTarget]
      if not (first and first.locked) then
        if doMove(list[hj], dest[hTarget]) then
          U.sortMoves = (U.sortMoves or 0) + 1
          q.verify = { bag = dest[hTarget].bag, slot = dest[hTarget].slot, link = list[hj].link, dl = now + 1.5 }
          q.next = now + 0.1
          return
        end
      end
    end
  end
  local nItems = n
  -- 排序优先级（数字越小越靠前）：
  -- 装备按品质（灰装当垃圾）→ 消耗品（药水先、食物后）→ 材料（专业材料先）→ 其它 → 垃圾
  local MAT_ORDER = { [34] = 1, [33] = 2, [32] = 3, [31] = 4, [35] = 5, [30] = 6, [36] = 7 }
  local function rankOf(rec)
    if not rec or not rec.link then return 900 end
    local hk = (DB.sortHearthFirst ~= false) and 1 or 0
    if rec.__rk and rec.__rkKey == hk then return rec.__rk end
    if hk == 1 and isHearth(rec) then
      rec.__rk, rec.__rkKey = 0, hk
      return 0
    end
    local name, quality, itemType, subType, cat, sub = U.SortInfo(rec.link)
    local q = tonumber(quality) or 0
    local it = tostring(itemType or "")
    if cat == 10 then
      local rg
      if q <= 0 then rg = 900                  -- 灰色装备按垃圾
      elseif q <= 1 then rg = 500              -- 白装排在材料后面
      else rg = 100 + (6 - math.min(q, 6)) * 5 end
      rec.__rk, rec.__rkKey = rg, hk
      return rg
    end
    local r
    if it == "Consumable" or it == "消耗品" then
      r = (sub == 1) and 300 or 320           -- 药水/药剂/合剂，其次食物
    elseif it == "Trade Goods" or it == "商品" then
      r = 400 + (MAT_ORDER[sub] or 7)
    elseif q <= 0 then
      r = 950                                  -- 灰色杂项
    else
      r = 800
    end
    rec.__rk, rec.__rkKey = r, hk
    return r
  end
  local function orderSwap()
    local si, di
    local i2
    for i2 = 1, nItems do
      local rec = list[i2]
      if rec and not rec.locked then
        local r0 = rankOf(rec)
        local best, bestRank
        local j2
        for j2 = nItems, i2 + 1, -1 do
          local rec2 = list[j2]
          if rec2 and not rec2.locked then
            local r2 = rankOf(rec2)
            if r2 < r0 and (not bestRank or r2 < bestRank) then
              best, bestRank = j2, r2
            end
          end
        end
        if best then
          si, di = i2, best
          break
        end
      end
    end
    if not (si and di) then return false end
    if doMove(list[di], dest[si]) then
      U.sortMoves = (U.sortMoves or 0) + 1
      q.verify = { bag = dest[si].bag, slot = dest[si].slot, link = list[di].link, dl = now + 1.5 }
      q.next = now + 0.1
    else
      q.stall = (q.stall or 0) + 1
      q.next = now + 0.15
    end
    return true
  end

  local hole
  local i
  for i = 1, n do
    if not list[i] then hole = i break end
  end
  if not hole then
    if orderSwap() then return end
    U.bagSort = nil
    U.sortFlash = now + 0.8
    U.sortDbg = string.format("done moves=%d", U.sortMoves or 0)
    bagSay("背包已整理")
    if U.Save then U.Save() end
    return
  end
  local donor, donorRank
  for i = n, hole + 1, -1 do
    local rec = list[i]
    if rec and not rec.locked then
      -- 炉石固定在 1 号格，不当作补空位的来源
      if DB.sortHearthFirst ~= false and isHearth(rec) then
        rec = nil
      end
    end
    if rec and not rec.locked then
      -- 装备 > 消耗品 > 其它：空位优先填优先级最高的那件
      local r = rankOf(rec)
      if not donorRank or r < donorRank then
        donor, donorRank = rec, r
      end
    end
  end
  if not donor then
    if orderSwap() then return end
    U.bagSort = nil
    U.sortFlash = now + 0.8
    U.sortDbg = string.format("done moves=%d", U.sortMoves or 0)
    bagSay("背包已整理")
    if U.Save then U.Save() end
    return
  end
  if doMove(donor, dest[hole]) then
    U.sortMoves = (U.sortMoves or 0) + 1
    q.verify = { bag = dest[hole].bag, slot = dest[hole].slot, link = donor.link, dl = now + 1.5 }
    q.next = now + 0.1
  else
    q.stall = (q.stall or 0) + 1
    q.next = now + 0.15
  end
end

-- ---------- 键位绑定：1~0 - = 映射到动作条第 1~12 格 ----------
do
  local KEYS_BIND = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "0", "-", "=" }
  U.keyButtons = {}
  local i
  for i = 1, 12 do
    local b = CreateFrame("Button", "AIbarKey" .. i, UIParent)
    b:SetWidth(1); b:SetHeight(1)
    b:Hide()
    b.idx = i
    b:SetScript("OnClick", function()
      local pg = (U.Page and U.Page()) or 1
      local slot = (pg - 1) * 12 + i
      if type(GetActionTexture) == "function" and GetActionTexture(slot) then
        if U.AutoTarget then pcall(U.AutoTarget, slot) end
        if U.CastAction then pcall(U.CastAction, slot) end
      elseif type(UnitAffectingCombat) == "function" and not UnitAffectingCombat("player") then
        if U.OpenPicker then pcall(U.OpenPicker, slot) end
      end
    end)
    U.keyButtons[i] = b
  end

  -- 按键设置面板里的条目（配合 Bindings.xml，可自由改键）
  _G.BINDING_HEADER_AIBAR = U.L("AiBar 动作条")
  _G.AIBAR_KeySlot = function(n)
    local b = U.keyButtons and U.keyButtons[n]
    if b then
      local pg = (U.Page and U.Page()) or 1
      local slot = (pg - 1) * 12 + n
      if type(GetActionTexture) == "function" and GetActionTexture(slot) then
        if U.AutoTarget then pcall(U.AutoTarget, slot) end
        if U.CastAction then pcall(U.CastAction, slot) end
      elseif type(UnitAffectingCombat) == "function" and not UnitAffectingCombat("player") then
        if U.OpenPicker then pcall(U.OpenPicker, slot) end
      end
    end
  end
  do
    local n
    for n = 1, 12 do
      _G["BINDING_NAME_AIBAR_SLOT" .. n] = string.format(U.L("AiBar 第%d格"), n)
    end
  end

  U.BindKeys = function(force)
    if type(SetBinding) ~= "function" then return false end
    local j
    for j = 1, #KEYS_BIND do
      local key = KEYS_BIND[j]
      local cmd = "CLICK AIbarKey" .. j
      local cur
      if type(GetBindingAction) == "function" then cur = GetBindingAction(key) end
      -- 不覆盖玩家已有的其它绑定，除非显式 force
      if force or not cur or cur == "" or cur == cmd then
        pcall(SetBinding, key, cmd)
      end
    end
    if type(SaveBindings) == "function" then pcall(SaveBindings) end
    return true
  end

  U.UnbindKeys = function()
    if type(SetBinding) ~= "function" then return false end
    local j
    for j = 1, #KEYS_BIND do
      local key = KEYS_BIND[j]
      local cmd = "CLICK AIbarKey" .. j
      local cur
      if type(GetBindingAction) == "function" then cur = GetBindingAction(key) end
      if cur == cmd then pcall(SetBinding, key) end
    end
    if type(SaveBindings) == "function" then pcall(SaveBindings) end
    return true
  end
end

SLASH_EVALBARCMD1 = "/abc"

local function say(t)
  DEFAULT_CHAT_FRAME:AddMessage("|cff7CECFFAiBar|r " .. U.L(t))
end

-- 统一的队伍角色判断：团队/小队、队长/团长、团队助理
function U.GroupRole()
  local raid = type(GetNumRaidMembers) == "function" and (GetNumRaidMembers() or 0) > 0
  local party = type(GetNumPartyMembers) == "function" and (GetNumPartyMembers() or 0) > 0
  local leader = false
  local officer = false
  if raid then
    leader = type(IsRaidLeader) == "function" and IsRaidLeader() and true or false
    officer = type(IsRaidOfficer) == "function" and IsRaidOfficer() and true or false
  elseif party then
    leader = type(IsPartyLeader) == "function" and IsPartyLeader() and true or false
  end
  return raid, party, leader, officer
end

-- ---------- 团队：就位确认 / 开怪倒计时 ----------
do
  local f = CreateFrame("Frame", "AIbarPull", UIParent)
  f:SetWidth(360)
  f:SetHeight(420)
  -- 放在屏幕中上方的空档里，并压低透明度，避免开怪倒计时糊住视野
  do
    local _, vh = U.VisibleRect()
    if not vh or vh <= 0 then vh = 768 end
    local py = math.min(math.floor(vh * 0.30), math.floor(vh / 2 - 170))
    if py < 20 then py = 20 end
    f:SetPoint("CENTER", UIParent, "CENTER", 0, py)
  end
  if f.SetAlpha then f:SetAlpha(0.55) end
  f:SetFrameStrata("TOOLTIP")
  local t = f:CreateTexture(nil, "ARTWORK")
  t:SetPoint("CENTER", f, "CENTER", 0, 0)
  t:SetWidth(168)    -- 原 240，缩小 30%
  t:SetHeight(210)   -- 原 300
  f:Hide()
  U.pullF, U.pullTex = f, t
  local function pullShow(n)
    U.pullTex:SetTexture("Interface\\AddOns\\AIbar\\tex\\pull" .. tostring(n))
  end

  function U.PullSay(msg)
    local raid = type(GetNumRaidMembers) == "function" and (GetNumRaidMembers() or 0) > 0
    local party = type(GetNumPartyMembers) == "function" and (GetNumPartyMembers() or 0) > 0
    if not raid and not party then return end   -- 单人没有可喊的频道
    if type(SendChatMessage) == "function" then
      pcall(SendChatMessage, msg, raid and "RAID" or "PARTY")
    end
  end

  function U.PullTick()
    if not U.pullEnd then return end
    local left = math.ceil(U.pullEnd - (U.now or 0))
    if left > 0 then
      if left ~= U.pullLast then
        U.pullLast = left
        pullShow(left)
      end
    else
      if U.pullLast ~= 0 then
        U.pullLast = 0
        pullShow("go")
        U.PullSay("GO！")
      end
      if (U.now or 0) > U.pullEnd + 1.2 then
        U.pullEnd = nil
        f:Hide()
      end
    end
  end

  function U.PullStart(sec)
    sec = tonumber(sec) or 5
    U.pullEnd = (U.now or 0) + sec
    U.pullLast = nil
    pullShow(sec)
    f:Show()
    -- 只在结束时喊一次 GO，不逐秒刷屏
    U.PullTick()
  end

  f:SetScript("OnUpdate", function() U.PullTick() end)

  -- 队长发起 / 队员确认，一个按钮自动判断
  function U.ReadyAction()
    local raid, party, leader, officer = U.GroupRole()
    local isLeader = leader or (raid and officer)
    -- 结果打到聊天框，但 2 秒内只打一行，防止狂点刷屏
    local function tell(msg)
      local now = U.now or 0
      if U.lastReadyAt and now - U.lastReadyAt < 2 then return end
      U.lastReadyAt = now
      say(msg)
    end
    if not raid and not party then
      tell(L("就位确认：单人无效，需要先组队"))
      return
    end
    if isLeader then
      if type(DoReadyCheck) == "function" then pcall(DoReadyCheck) end
      tell(L("就位确认：已发起"))
    else
      if type(ConfirmReadyCheck) == "function" then pcall(ConfirmReadyCheck, 1) end
      tell(L("就位确认：已确认就位"))
    end
  end
end

-- ---------- 快速标记条 ----------
-- 客户端自带 Interface\TargetingFrame\UI-RaidTargetingIcon_1..8 贴图；
-- 点同一个图标 = 取消标记。只有队长/助理能改标记，普通队员点了客户端会静默忽略。
-- 包成函数执行：主块局部变量已经到 200 上限
;(function()
  local N, STEP = 8, 52
  local enMark = (U.CurLang() == "en")
  local clearW = enMark and 58 or 44
  local readyW = enMark and 58 or 44
  local pullW = enMark and 78 or 60
  local f = CreateFrame("Frame", "AIbarMarks", UIParent)
  f:SetWidth(2 + N * STEP + clearW + 8 + readyW + 4 + pullW + 10)
  f:SetHeight(54)
  f:SetFrameStrata("MEDIUM")
  f:SetMovable(true)
  f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  f:SetBackdropColor(0.05, 0.05, 0.06, 0.85)
  f:SetBackdropBorderColor(0.42, 0.39, 0.34, 1)
  U.markF = f

  -- 单人随便标；组队/团队只允许队长（团队就是团长/助理）标
  local function canMark()
    local raid, party, leader, officer = U.GroupRole()
    if not raid and not party then return true end
    if raid then return leader or officer end
    return leader
  end
  local function markDenied()
    if not U.markWarned then
      U.markWarned = true
      say(L("标记：组队/团队里只有队长、团长和助理能打标记"))
    end
  end

  -- 点击反馈：按下时叠一层白色高光，随后淡出
  local function feedback(b)
    if not b then return end
    if not b.__pick then
      local t = b:CreateTexture(nil, "OVERLAY")
      t:SetAllPoints(b)
      t:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
      if t.SetBlendMode then t:SetBlendMode("ADD") end
      t:SetAlpha(0)
      b.__pick = t
    end
    b.__pick:SetAlpha(0.85)
    if b.__pickFade then return end
    b.__pickFade = true
    b:SetScript("OnUpdate", function()
      local a = (b.__pick and b.__pick:GetAlpha() or 0) - 0.06
      if a <= 0 then
        if b.__pick then b.__pick:SetAlpha(0) end
        b.__pickFade = false
        b:SetScript("OnUpdate", nil)
      else
        b.__pick:SetAlpha(a)
      end
    end)
  end

  local btns = {}
  local function paint()
    local cur = 0
    if UnitExists("target") and type(GetRaidTargetIndex) == "function" then
      cur = tonumber(GetRaidTargetIndex("target")) or 0
    end
    if not canMark() then
      if f.SetAlpha then f:SetAlpha(0.45) end
    else
      if f.SetAlpha then f:SetAlpha(1) end
    end
    if cur == (U.markLast or -1) then return end
    U.markLast = cur
    local k
    for k = 1, N do
      if btns[k] then
        if k == cur then btns[k].hl:Show() else btns[k].hl:Hide() end
      end
    end
  end

  local i
  for i = 1, N do
    local b = CreateFrame("Button", nil, f)
    b:SetWidth(44)
    b:SetHeight(44)
    b:SetPoint("LEFT", f, "LEFT", 2 + (i - 1) * STEP, 0)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetAllPoints(b)
    t:SetTexture("Interface\\AddOns\\AIbar\\tex\\mark" .. i)
    local hl = b:CreateTexture(nil, "OVERLAY")
    hl:SetAllPoints(b)
    hl:SetTexture("Interface\\Buttons\\ButtonHilight-Square")
    if hl.SetBlendMode then hl:SetBlendMode("ADD") end
    hl:Hide()
    b.hl = hl
    b:SetScript("OnClick", function()
      feedback(b)
      if not UnitExists("target") then return end
      if not canMark() then markDenied(); return end
      local cur = type(GetRaidTargetIndex) == "function" and tonumber(GetRaidTargetIndex("target")) or 0
      if cur == i then
        SetRaidTarget("target", 0)
      else
        SetRaidTarget("target", i)
      end
      U.markLast = -1
      paint()
    end)
    btns[i] = b
  end
  U.markBtns = btns

  -- 清除按钮：把当前目标身上的标记去掉
  local clr = CreateFrame("Button", nil, f)
  clr:SetWidth(clearW)
  clr:SetHeight(44)
  clr:SetPoint("LEFT", f, "LEFT", 2 + N * STEP, 0)
  local cl = clr:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
  cl:SetPoint("CENTER", clr, "CENTER", 0, 0)
  cl:SetText("|cffff5555" .. U.L("清") .. "|r")
  if U.regI18n then U.regI18n(function() cl:SetText("|cffff5555" .. U.L("清") .. "|r") end) end
  clr:SetScript("OnClick", function()
    feedback(clr)
    if not canMark() then markDenied(); return end
    if UnitExists("target") then
      SetRaidTarget("target", 0)
      U.markLast = -1
      paint()
    end
  end)
  U.markClear = clr

  -- 就位确认 / 开怪倒计时：挂在标记条尾部
  local xTail = 2 + N * STEP + clearW + 8
  local function mkTeamBtn(text, x, w, fn)
    local b = CreateFrame("Button", nil, f)
    b:SetWidth(w)
    b:SetHeight(44)
    b:SetPoint("LEFT", f, "LEFT", x, 0)
    b:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 8,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
    b:SetBackdropBorderColor(0.55, 0.46, 0.3, 1)
    local t = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t:SetPoint("CENTER", b, "CENTER", 0, 0)
    t:SetText(U.L(text))
    b.lbl = t
    b:SetScript("OnClick", function()
      feedback(b)
      fn()
    end)
    return b
  end
  U.markReadyBtn = mkTeamBtn("就位", xTail, readyW, function() U.ReadyAction() end)
  U.markPullBtn = mkTeamBtn("倒计时", xTail + readyW + 4, pullW, function() U.PullStart(5) end)
  if U.regI18n then
    local rb, pb = U.markReadyBtn, U.markPullBtn
    U.regI18n(function()
      if rb and rb.lbl then rb.lbl:SetText(U.L("就位")) end
      if pb and pb.lbl then pb.lbl:SetText(U.L("倒计时")) end
    end)
  end

  -- 按文字实际宽度重排尾部按钮，彻底避免中/英/缩写互相压字
  do
    local function fitW(fs, minW)
      local w = 0
      if fs and fs.GetStringWidth then
        local ok, v = pcall(fs.GetStringWidth, fs)
        if ok and type(v) == "number" then w = v end
      end
      return math.max(minW, w + 18)
    end
    local x = 2 + N * STEP
    clr:ClearAllPoints()
    clr:SetWidth(fitW(cl, 44))
    clr:SetPoint("LEFT", f, "LEFT", x, 0)
    x = x + clr:GetWidth() + 6
    if U.markReadyBtn then
      U.markReadyBtn:ClearAllPoints()
      U.markReadyBtn:SetWidth(fitW(U.markReadyBtn.lbl, 44))
      U.markReadyBtn:SetPoint("LEFT", f, "LEFT", x, 0)
      x = x + U.markReadyBtn:GetWidth() + 4
    end
    if U.markPullBtn then
      U.markPullBtn:ClearAllPoints()
      U.markPullBtn:SetWidth(fitW(U.markPullBtn.lbl, 50))
      U.markPullBtn:SetPoint("LEFT", f, "LEFT", x, 0)
      x = x + U.markPullBtn:GetWidth()
    end
    f:SetWidth(x + 8)
  end

  -- 拖动统一交给 U.MakeDraggable：RL、跳跃、目标按钮都用这套，
  -- 它会自己算光标位移并在松手时回调 drop（不依赖坏掉的 StartMoving）
  do
    local kids = { f:GetChildren() }
    local i
    for i = 1, #kids do
      local b = kids[i]
      if b then
        U.MakeDraggable(f, b, {
          noClamp = true,   -- 标记条允许拖到任何位置（不做屏幕边缘夹取）
          drop = function(pt, relf, rp, x, y)
            DB.markAnchor = { pt, rp or pt, x or 0, y or 0 }
            DB.markOffX, DB.markOffY = 0, 0
            U.Save()
          end,
        })
      end
    end
  end

  function U.ApplyMarks()
    f:ClearAllPoints()
    local a = DB.markAnchor
    if type(a) == "table" and a[1] then
      f:SetPoint(a[1], UIParent, a[2] or a[1],
        (a[3] or 0) + (DB.markOffX or 0), (a[4] or 0) + (DB.markOffY or 0))
    else
      f:SetPoint("TOP", UIParent, "TOP", 0, -8)
    end
    f:SetScale(DB.markScale or 1)
    if DB.markOn ~= false then f:Show() else f:Hide() end
    U.markLast = -1
    paint()
  end

  local acc = 0
  local ticker = CreateFrame("Frame")
  ticker:SetScript("OnUpdate", function()
    if not f:IsShown() then return end
    local d = arg1 or 0
    if d > 1 then d = d / 1000 end   -- 客户端可能给毫秒
    acc = acc + d
    if acc < 0.3 then return end
    acc = 0
    paint()
  end)
end)()

SlashCmdList["EVALBARCMD"] = function(msg)
  msg = string.lower(msg or "")
  msg = string.gsub(msg, "^%s*(.-)%s*$", "%1")
  if msg == "skin" then DB.skin = not DB.skin
  elseif msg == "rt" then
    -- 就地重置：清空 → 按默认表重建 → 立刻套用默认布局
    local k
    for k in pairs(DB) do DB[k] = nil end
    local dc = _G.AIbarDBC
    if type(dc) == "table" then
      for k in pairs(dc) do dc[k] = nil end
    end
    if type(D) == "table" then
      for k, v in pairs(D) do
        if type(v) == "table" and U.CopyTable then DB[k] = U.CopyTable(v) else DB[k] = v end
      end
    end
    if U.FirstInstallLayout then pcall(U.FirstInstallLayout) end
    if U.EnsureNameplates then U.EnsureNameplates() end
    DB.npInit = true
    if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
    if U.SyncPanel then pcall(U.SyncPanel) end
    if U.Save then pcall(U.Save, true) end
    if DEFAULT_CHAT_FRAME then
      DEFAULT_CHAT_FRAME:AddMessage("|cffff6666AiBar 已重置为默认设置|r（语言等设置需要 /reload 才生效）")
    end
    return
  elseif msg == "np on" then
    U.EnsureNameplates()
    say("已尝试打开敌方姓名版")
    return
  elseif msg == "sw" then
    local i
    for i = 1, #(U.wpnList or {}) do
      local sl = U.wpnList[i]
      local w = U.wpn[sl]
      say(string.format("槽%d 速度%.2f 上次%.2f 猜=%s",
        sl, w.eff or w.spd or 0, w.last or 0, tostring(w.guessed)))
    end
    if not U.wpnList or #U.wpnList == 0 then say("没识别到武器（走单条兜底）") end
    local j
    for j = 1, 3 do
      local b = U.swBars and U.swBars[j]
      if b then say(string.format("条%d 宽%.1f 显示=%s", j, b:GetWidth(), tostring(b:IsShown()))) end
    end
    return
  elseif msg == "cls" then
    local names = { "ShapeshiftBarFrame", "StanceBar", "StanceBarFrame", "PetActionBarFrame", "PetActionBar" }
    local i
    for i = 1, #names do
      local f = G(names[i])
      if f then
        say(string.format("%s 显示=%s 父=%s Show已被改=%s",
          names[i], tostring(f:IsShown()), tostring(f.GetParent and f:GetParent() and (f:GetParent():GetName() or "?")),
          tostring(f.__aiOrigShow ~= nil)))
      else
        say(names[i] .. " 不存在")
      end
    end
    return
  elseif msg == "bind" then
    if U.BindKeys then U.BindKeys(true) end
    say("已绑定 1~0 - = 到第 1~12 格（按键 1 2 3 ... 0 - =）")
    return
  elseif msg == "unbind" then
    if U.UnbindKeys then U.UnbindKeys() end
    say("已解除 AIbar 的按键绑定")
    return
  elseif msg == "np" then
    local list = { "nameplateShowEnemies", "nameplateShowAll", "nameplateShowEnemyCombat",
                   "showEnemyNameplates", "nameplateShowFriends" }
    local i
    for i = 1, #list do
      local ok, v = pcall(GetCVar, list[i])
      say(list[i] .. " = " .. tostring(ok and v or "无此变量"))
    end
    return
  elseif msg == "sort" then U.BagSortStart(); return
  elseif msg == "sortdbg" then
    say(tostring(U.sortInfo or ""))
    say("整理统计：" .. tostring(U.sortDbg) .. " moves=" .. tostring(U.sortMoves) ..
        " skips=" .. tostring(U.sortSkips) .. " running=" .. tostring(U.bagSort ~= nil))
    local shown = 0
    local s2
    for s2 = 1, (GetContainerNumSlots(0) or 0) do
      local lk = U.BagSortLinks(0, s2)
      if lk and shown < 6 then
        shown = shown + 1
        local nm, _, cls, sub, cat = U.SortInfo(lk)
        say(s2 .. ". " .. tostring(nm) .. " [" .. tostring(cls) .. "] rank=" .. tostring(cat))
      end
    end
    local bad = 0
    local b2
    for b2 = 0, 4 do
      local n2 = GetContainerNumSlots(b2) or 0
      local s3
      for s3 = 1, n2 do
        local lk = U.BagSortLinks(b2, s3)
        if lk then
          local nm, _, cls, sub, cat = U.SortInfo(lk)
          if (cat or 70) >= 70 and bad < 6 then
            bad = bad + 1
            say("未知类 背包" .. (b2 + 1) .. "-" .. s3 .. " " .. tostring(nm) ..
                " [" .. tostring(cls) .. "]")
          end
        end
      end
    end
    if bad == 0 then say("没有未知分类的物品") end
    return
  elseif msg == "bag" or msg:sub(1, 4) == "bag " then
    DB.sortSkipBags = DB.sortSkipBags or {}
    local n = tonumber(msg:sub(5))
    if n then
      if n < 0 or n > 4 then say(L("背包编号 0~4")); return end
      DB.sortSkipBags[n] = (not DB.sortSkipBags[n]) or nil
      say(L("背包") .. n .. (DB.sortSkipBags[n] and L("：不整理") or L("：参与整理")))
      U.Save(true)
    else
      local st = {}
      local i
      for i = 0, 4 do st[#st + 1] = i .. (DB.sortSkipBags[i] and "×" or "√") end
      say(L("整理背包 0~4：") .. table.concat(st, " "))
    end
    return
  elseif msg == "sortstop" then
    U.bagSort = nil
    say(L("整理已停止"))
  elseif msg == "move" then U.SetMovable(not DB.move)
  elseif msg == "macro" then
    local gen, char = 0, 0
    if type(GetNumMacros) == "function" then
      local ok, a, b = pcall(GetNumMacros)
      if ok then gen, char = tonumber(a) or 0, tonumber(b) or 0 end
    end
    say(L("宏：通用") .. " " .. gen .. " / " .. L("角色") .. " " .. char ..
        L("；GetMacroInfo ") .. (type(GetMacroInfo) == "function" and L("可用") or L("不可用")))
    return
  elseif msg == "pc" then
    if DB.pcMode == nil then DB.pcMode = "pc"
    elseif DB.pcMode == "pc" then DB.pcMode = "touch"
    else DB.pcMode = nil end
    U.TouchMode = U.IsTouchClient()
    U.Save(true)
    say(L("平台模式：") .. (DB.pcMode == "pc" and L("电脑") or DB.pcMode == "touch" and L("触屏") or L("自动")) ..
        L("（尺寸需要 /reload 或点重载按钮后生效）"))
    return
  elseif msg == "light" then
    U.LightMode(true)
    say("轻量模式：关掉闪光/资源文字/周期重设")
    return
  elseif string.sub(msg, 1, 6) == "light " then
    local which = string.sub(msg, 7)
    if which == "all" then
      U.LightMode(true)
      say("全关")
    elseif which == "on" then
      U.LightMode(false)
      say("全开")
    else
      U.off = U.off or {}
      U.off[which] = not U.off[which]
      say(which .. "：" .. (U.off[which] and L("关") or L("开")))
    end
    return
  elseif string.sub(msg, 1, 4) == "lang" then
    local which = string.sub(msg, 6)
    if which == "zh" or which == "en" or which == "auto" then
      DB.lang = which
      U.Save(true)
      say(L("语言 / language: ") .. which .. L("（/reload 后界面生效）"))
    else
      say("用法：/abc lang zh | en | auto")
    end
    return
  elseif msg == "lock" then
    DB.skillLock = not DB.skillLock
    U.Save(true)
    say(L("技能锁定：") .. (DB.skillLock and L("开（非空格不能换技能，空位还能加）") or L("关")))
    return
  elseif msg == "chatbar" then
    DB.chatBar = (DB.chatBar == false)
    U.ApplyChatBar()
    U.Save(true)
    say(L("聊天快捷按钮：") .. (DB.chatBar ~= false and L("开") or L("关")))
    return
  elseif msg == "help" or msg == "" then
    say("/ab　打开配置面板")
    say("/abc skin　背景开/关")
    say("/abc move　进入/退出移动模式")
    say("/abc pc　平台模式：自动 / 电脑 / 触屏")
    say("/abc chatbar　聊天框上方快捷频道按钮 开/关")
    say("/abc lock　技能锁定 开/关（非空格不能换，空位仍可加）")
    say("/abc lang zh|en|auto　界面语言")
    say("/abc sort　整理背包")
    say("/abc bag N　第 N 个背包是否参与整理（0=原生背包）")
    say("/abc bags　查看各背包整理开关")
    say("/abc sortdbg　整理统计（排查用）")
    say("/abc sortstop　强制停止整理")
    say("/abc rt　恢复默认设置（清空存档，不可撤销）")
    say("/abc cls　原生姿态栏/宠物栏状态（排查用）")
    say("/abc bind　把 1~0 - = 绑到动作条第 1~12 格")
    say("/abc unbind　解除上面的绑定")
    say("/abc np　姓名版相关 CVar 当前值")
    say("操作：空格子左键选技能/宏/物品；有技能短按施放，长按 3 秒或右键换技能")
    say("界面：打开「移动」后拖动各组件；「配置」按钮随时可拖；改动即时生效")
    say("界面：「模块」页关掉哪块就还回原生")
    return
  else
    say("/abc skin | move | pc | chatbar | lock | lang | sort | bag | bags | sortdbg | rt | np | bind | unbind | help")
    return
  end
  U.Refresh()
  say("已应用")
end

-- 进出潜行要立刻换页，不能等 0.2 秒节拍
local auraEv = CreateFrame("Frame")
pcall(auraEv.RegisterEvent, auraEv, "UNIT_AURA")
pcall(auraEv.RegisterEvent, auraEv, "UNIT_BUFF")
auraEv:SetScript("OnEvent", function()
  if arg1 ~= nil and arg1 ~= "player" then return end
  local t0 = GetTime()
  local st, changed = U.RefreshStealth()
  if changed and st ~= wasStealth then
    wasStealth = st
    if not U.stSkip and DB.modBar ~= false then
      resetTexCache()
      U.Refresh(true)   -- 潜行换页只换图标，不做整条重排
    end
    -- 进出潜行后立刻重算染色，别等 0.1/0.3 秒的节拍
    if U.UpdateTint then pcall(U.UpdateTint) end
    if U.RefreshExtra then pcall(U.RefreshExtra) end
    U.stealthTries = 2   -- 客户端换图标有延迟：只补刷两次，避免首次进潜行反复整条重算
  end
end)

U.lootEv = CreateFrame("Frame")
U.lootEv:RegisterEvent("LOOT_OPENED")
U.lootEv:RegisterEvent("LOOT_SLOT_CHANGED")
U.lootEv:SetScript("OnEvent", function()
  if U.Ready and U.ApplyLootFrame then pcall(U.ApplyLootFrame) end
end)

local loader = CreateFrame("Frame")
loader:RegisterEvent("PLAYER_LOGIN")
loader:RegisterEvent("PLAYER_LOGOUT")
loader:SetScript("OnEvent", function()
  -- 退出/重载前再落一次盘：手机端很可能等不到 5 秒的定时保存就被切掉
  if event == "PLAYER_LOGOUT" then U.Save(true); return end
  if event ~= "PLAYER_LOGIN" then return end
  U.Restore()
  pcall(U.LoadCharProfile)
  if (DB.barVer or 0) < 5 then
    DB.barVer = 5
    DB.bar2Anchor, DB.bar3Anchor, DB.bar4Anchor = nil, nil, nil
  end
  -- 职业栏进出模块页，编辑页的选中序号会错位：一次性归零
  if (DB.classVer or 0) < 2 then
    DB.classVer = 2
    DB.tuneSel, DB.nudgeSel = nil, nil
  end
  if (DB.finVer or 0) < 3 then
    DB.finVer = 3
    DB.finCache = {}
    if U.ClearFinCache then pcall(U.ClearFinCache) end
  end
  -- 老存档：动作条整体往屏幕底部沉一次（用户反馈位置偏高）
  if (DB.sinkVer or 0) < 1 then
    DB.sinkVer = 1
    local keys = { "anchor", "bar2Anchor", "bar3Anchor", "bar4Anchor" }
    local i
    for i = 1, 4 do
      local a = DB[keys[i]]
      if type(a) == "table" and tonumber(a[4]) then
        a[4] = math.max(0, a[4] - 40)
      end
    end
  end
  U.ReI18n()
  if U.ApplyMarks then U.ApplyMarks() end
  -- 配置按钮已锁死在小地图右下：把老存档里的坐标/角度全部清掉（账号、角色、镜像三处）
  if (DB.btnVer or 0) < 3 then
    DB.btnVer = 3
    DB.cfgAnchor = nil
    DB.cfgAngle = nil
    if type(AIbarDBC) == "table" then
      AIbarDBC.cfgAnchor = nil
      AIbarDBC.cfgAngle = nil
    end
    local mt = mirrorTable()
    if type(mt) == "table" then
      mt.cfgAnchor = nil
      mt.cfgAngle = nil
    end
    -- 这里不落盘：登录时还没跑“首次安装”判断，提前 Save 会把 seq 抬起来误判成老用户
  end
  -- 面板在 Restore 之前就建好了，这里按真实存档重新套缩放和数值
  if AIbarConfig and DB.cfgScale then
    AIbarConfig:SetScale(DB.cfgScale)
  end
  if U.cfgScaleLabel then
    U.cfgScaleLabel:SetText(string.format("%.1f", DB.cfgScale or 1))
  end
  -- 全新安装（一份存档都没有）才套用默认布局；老用户保留自己的摆位
  -- 不看 DB.seq：登录过程中可能已经保存过一次，seq 会变成 1，导致首装不套默认布局
  if not DB.anchor and not DB.resAnchor and not DB.bar2Anchor then
    U.ApplyDefaultLayout()
    U.BootSkip = true          -- 默认坐标是可信的，跳过启动越界修正
    U.layoutRefresh = (U.now or 0) + 1.5   -- 尺寸就绪后再排一次，避免职业标压住重载
    -- 动作条 2/3/4 默认规格与 FirstInstallLayout 保持一致：6 列 × 2 行、图标 72
    DB.bars = DB.bars or {}
    local bn
    local ih = 72
    for bn = 1, 4 do
      DB.bars[bn] = { cols = 6, slots = 12, icon = ih, gap = 8 }
    end
    DB.cols, DB.icon, DB.gap = 6, ih, 8
  end
  if DB.rlAnchor then
    rl:ClearAllPoints()
    rl:SetPoint(DB.rlAnchor[1], UIParent, DB.rlAnchor[2], DB.rlAnchor[3], DB.rlAnchor[4])
  end
  U.SetRL(DB.rlButton)
  DB.move = false          -- 每次登录/重载都从“已锁定”开始
  U.SetMovable(false)
  U.ApplyCfgBtn()
  if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end

  if DB.__reset then
    DB.__reset = nil
    say("AiBar 已重置为默认设置")
    U.Save(true)
  end
  -- 默认打开敌方姓名版（只设一次，之后玩家自己改了就不再管）
  if not DB.npInit then
    if U.EnsureNameplates() then DB.npInit = true end
  end
  U.FixOffscreen()
  if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
  -- 登录不再往聊天框打任何提示（用户要求干净）

  -- 启动时若动作条在屏幕外，拉回屏幕内
  if panel then
    local L, T = panel:GetLeft(), panel:GetTop()
    local W, H = UIParent:GetWidth(), UIParent:GetHeight()
    if not L or not T or L < -40 or T > H + 40 or L > W - 40 or T < -40 then
      DB.anchor = nil
      panel:ClearAllPoints()
      panel:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, 8)
    end
  end
  U.ApplyNative()
  if U.ApplyRes then pcall(U.ApplyRes) end
  U.ApplyCastAnchors()
  if U.UpdateCasts then pcall(U.UpdateCasts) end
  U.ApplyChatBar()
  U.KeepThumb()
  U.HookChatOpen()
  if U.AmplifyArrows then pcall(U.AmplifyArrows) end
  U.UpdateTargetClass()
  if U.ScanBagItemTex then U.ScanBagItemTex() end
  if U.ScanWeapons then pcall(U.ScanWeapons) end
  if U.LayoutRes then pcall(U.LayoutRes) end
  U.Refresh()
  -- 动作条保持在 MEDIUM：比各种设置/对话框低，打开选项时不会被动作条压住
  do
    local names = { "AIbarPanel", "AIbarExtra2", "AIbarExtra3", "AIbarExtra4",
                    "AIbarUtiljump", "AIbarUtiltarget", "AIbarRL" }
    local i
    for i = 1, #names do
      local fr = G(names[i])
      if fr and fr.SetFrameStrata then pcall(fr.SetFrameStrata, fr, "MEDIUM") end
    end
  end
  U.LayoutReady = true   -- 启动摆位结束：之后不再自动回位/吸附
  U.Ready = true         -- 之后才允许动作条事件触发刷新
end)
do  -- 施法条（自己 / 目标）
local CBW, CBH = 240, 18

-- 职业色（原版没有 RAID_CLASS_COLORS，自己带一份）
local CLASSCOL = {
  WARRIOR = { 0.78, 0.61, 0.43 },
  PALADIN = { 0.96, 0.55, 0.73 },
  HUNTER  = { 0.67, 0.83, 0.45 },
  ROGUE   = { 1.00, 0.96, 0.41 },
  PRIEST  = { 1.00, 1.00, 1.00 },
  SHAMAN  = { 0.00, 0.44, 0.87 },
  MAGE    = { 0.41, 0.80, 0.94 },
  WARLOCK = { 0.58, 0.51, 0.79 },
  DRUID   = { 1.00, 0.49, 0.04 },
}

local function unitColor(unit, fallback)
  if type(UnitClass) == "function" then
    local ok, _, class = pcall(UnitClass, unit)
    if ok and class and CLASSCOL[class] then return CLASSCOL[class] end
  end
  return fallback
end

local function readCast(unit)
  local fns = { UnitCastingInfo, UnitChannelInfo }
  local i
  for i = 1, 2 do
    local fn = fns[i]
    if type(fn) == "function" then
      local ret = { pcall(fn, unit) }
      if ret[1] then
        local name, tex, nums = nil, nil, {}
        local k
        for k = 2, #ret do
          local v = ret[k]
          if type(v) == "string" then
            if string.find(v, "Interface\\", 1, true) then
              if not tex then tex = v end
            elseif v ~= "" and not name then
              name = v
            end
          elseif type(v) == "number" then
            nums[#nums + 1] = v
          end
        end
        if name and #nums >= 2 then
          local st, sp = nums[1], nums[2]
          -- 有的客户端给毫秒：比当前时间大太多就是毫秒
          if sp > GetTime() + 300 then st, sp = st / 1000, sp / 1000 end
          if sp > st and sp - st > 0.05 then
            return { name = name, tex = tex, startT = st, stopT = sp }
          end
        end
      end
    end
  end
  return nil
end

local function makeBar(key, defY, r, g, b)
  local f = lowFrame(CreateFrame("Frame", "AIbarCast" .. key, UIParent))
  if f.SetFrameStrata then pcall(f.SetFrameStrata, f, "BACKGROUND") end
  f:SetWidth(CBW)
  f:SetHeight(CBH)
  f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, defY)
  f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  f:SetBackdropColor(0.04, 0.04, 0.05, 0.9)
  f:SetBackdropBorderColor(0.35, 0.33, 0.30, 1)

  f.fill = f:CreateTexture(nil, "ARTWORK")
  f.fill:SetHeight(CBH - 4)
  f.fill:SetWidth(2)
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
  f.fill:SetTexture(r, g, b, 0.85)

  f.icon = f:CreateTexture(nil, "OVERLAY")
  f.icon:SetWidth(CBH - 4)
  f.icon:SetHeight(CBH - 4)
  f.icon:SetPoint("LEFT", f, "LEFT", 2, 0)
  f.icon:Hide()

  f.txt = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.txt:SetPoint("LEFT", f, "LEFT", 8, 0)
  f.txt:SetText("")

  f.time = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  f.time:SetPoint("RIGHT", f, "RIGHT", -4, 0)
  f.time:SetText("")

  f:EnableMouse(true)
  f.castKey = key
  U.MakeDraggable(f, f, {
    canDrag = function() return DB.move end,
    drop = function()
      local pt, rel, rp, x, y = f:GetPoint(1)
      if pt and x and y then DB["cast" .. key .. "Anchor"] = { pt, rp or pt, x, y } end
      U.UpdateCasts()
    end,
  })
  f:Hide()
  return f
end

U.castSelf = makeBar("Self", 470, 0.95, 0.80, 0.25)
U.castSelf.castDefCol = { 0.95, 0.80, 0.25 }
U.castSelf.castDefY = 470
U.castTarget = makeBar("Target", 500, 0.85, 0.25, 0.25)
U.castTarget.castDefCol = { 0.85, 0.25, 0.25 }
U.castTarget.castDefY = 500

-- 隐藏原生施法条（自己 / 目标 / 宠物），由我们的代替
local NATIVE_CAST = { "CastingBarFrame", "TargetFrameSpellBar", "PetCastingBarFrame",
                      "FocusFrameSpellBar" }
local nci
for nci = 1, #NATIVE_CAST do
  local nf = G(NATIVE_CAST[nci])
  if nf then U.Kill(nf) end
end

-- 移动模式下的占位：画成满格填充，不然半透明空条根本看不见
local function paintIdleGhost(f, unit)
  local W = math.max(120, math.min(520, (unit == "target" and DB.castTW or DB.castW) or CBW))
  local H = math.max(10, math.min(40, (unit == "target" and DB.castTH or DB.castH) or CBH))
  f:SetWidth(W)
  f:SetHeight(H)
  f.fill:ClearAllPoints()
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
  f.fill:SetWidth(W - 4)
  f.fill:SetHeight(H - 4)
  local col = unitColor(unit, f.castDefCol)
  f.fill:SetTexture(col[1], col[2], col[3], 0.75)
  if f.SetBackdropBorderColor and f.__bkKey ~= colKey then
    f.__bkKey = colKey
    f:SetBackdropBorderColor(col[1] * 0.8, col[2] * 0.8, col[3] * 0.8, 1)
  end
  f.icon:Hide()
  f.txt:SetText("")
  f.time:SetText("")
  f:Show()
  if f.SetAlpha then f:SetAlpha(0.45) end
end

local function paintBar(f, unit, info)
  -- 拖动中不要隐藏，否则收不到松手事件、位置存不上会弹回
  local cfgF0 = G("AIbarConfig")
  local moveShow = DB.move and cfgF0 and cfgF0:IsShown() and true or false
  if not info then
    if U.IsDragging and U.IsDragging(f) then return end
    if moveShow then paintIdleGhost(f, unit) else f:Hide() end
    return
  end
  local now = GetTime()
  local left = info.stopT - now
  if left <= 0 then
    if U.IsDragging and U.IsDragging(f) then return end
    if moveShow then paintIdleGhost(f, unit) else f:Hide() end
    return
  end
  if f.SetAlpha then f:SetAlpha(1) end
  local dur = info.stopT - info.startT
  if dur <= 0 then dur = 0.01 end
  -- 消耗式：条一开始是满的，随时间变短
  local frac = left / dur
  if frac < 0 then frac = 0 elseif frac > 1 then frac = 1 end
  local sc = math.max(0.6, math.min(2.0, DB.castScale or 1))
  local W = math.max(120, math.min(520, DB.castW or CBW))
  local H = math.max(10, math.min(40, DB.castH or CBH))
  local rev = DB.castReverse
  if unit == "target" then
    sc = math.max(0.6, math.min(2.0, DB.castTScale or 1))
    W = math.max(120, math.min(520, DB.castTW or CBW))
    H = math.max(10, math.min(40, DB.castTH or CBH))
    rev = DB.castTReverse
  end
  local dim = sc .. "|" .. W .. "|" .. H
  if f.__dim ~= dim then
    f.__dim = dim
    f:SetScale(sc)
    f:SetWidth(W)
    f:SetHeight(H)
    f.fill:SetHeight(H - 4)
    f.fill:ClearAllPoints()
    f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
    f.icon:SetWidth(H - 4)
    f.icon:SetHeight(H - 4)
    f.txt:SetPoint("LEFT", f, "LEFT", H + 2, 0)
  end
  -- 默认消耗式（满→空）；反转后从左往右填充（空→满）
  local fw2 = rev and (1 - frac) or frac
  local fwid = math.max(2, (W - 4) * fw2)
  if f.__fw ~= fwid then f.__fw = fwid f.fill:SetWidth(fwid) end
  local col = unitColor(unit, f.castDefCol)
  local colKey = col[1] .. "," .. col[2] .. "," .. col[3]
  if f.__colKey ~= colKey then
    f.__colKey = colKey
    f.fill:SetTexture(col[1], col[2], col[3], 0.85)
  end
  if f.SetBackdropBorderColor then
    f:SetBackdropBorderColor(col[1] * 0.8, col[2] * 0.8, col[3] * 0.8, 1)
  end
  local iconTex = info.tex or "Interface\\Icons\\INV_Misc_QuestionMark"
  if f.__iconTex ~= iconTex then f.__iconTex = iconTex f.icon:SetTexture(iconTex) end
  f.icon:Show()
  local nameT = info.name or ""
  if f.__nameT ~= nameT then f.__nameT = nameT f.txt:SetText(nameT) end
  f.time:SetText(string.format("%.1f", left))
  -- 位置
  if not U.IsDragging(f) then
    local anch = DB["cast" .. f.castKey .. "Anchor"]
    local akey = anch and (anch[1] .. anch[2] .. anch[3] .. anch[4]) or ("d" .. tostring(f.castDefY))
    if f.__anchKey ~= akey then
      f.__anchKey = akey
      f:ClearAllPoints()
      if anch then
        f:SetPoint(anch[1], UIParent, anch[2], anch[3], anch[4])
      else
        f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, f.castDefY)
      end
    end
  end
  f:Show()
end

local function idleBar(f, label, unit)
  f.__dim, f.__fw, f.__nameT = nil, nil, nil   -- 空闲样式改过排版，下次施法要重设
  local W = math.max(120, math.min(520, (unit == "target" and DB.castTW or DB.castW) or CBW))
  local H = math.max(10, math.min(40, (unit == "target" and DB.castTH or DB.castH) or CBH))
  local rev = (unit == "target") and DB.castTReverse or DB.castReverse
  f:SetWidth(W)
  f:SetHeight(H)
  f.fill:SetHeight(H - 4)
  f.fill:ClearAllPoints()
  f.fill:SetPoint("TOPLEFT", f, "TOPLEFT", 2, -2)
  f.icon:SetWidth(H - 4)
  f.icon:SetHeight(H - 4)
  f:SetScale(math.max(0.6, math.min(2.0, (unit == "target" and DB.castTScale or DB.castScale) or 1)))
  if U.IsDragging(f) then return end
  f:ClearAllPoints()
  local anch = DB["cast" .. f.castKey .. "Anchor"]
  if anch then
    f:SetPoint(anch[1], UIParent, anch[2], anch[3], anch[4])
  else
    f:SetPoint("BOTTOM", UIParent, "BOTTOM", 0, f.castDefY)
  end
  f.fill:SetWidth(math.max(2, W - 4))
  f.icon:Hide()
  f.txt:SetPoint("LEFT", f, "LEFT", 8, 0)
  f.txt:SetText(label)
  f.time:SetText("")
  f:Show()
end

-- 施法相关事件：一有变化就刷，省掉空闲轮询
local castEv = CreateFrame("Frame", "AIbarCastEv")
local CAST_EVENTS = { "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_STOP",
  "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
  "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_CHANNEL_STOP",
  "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_SUCCEEDED",
  "PLAYER_TARGET_CHANGED" }
local cei
for cei = 1, #CAST_EVENTS do
  castEv:RegisterEvent(CAST_EVENTS[cei])
end
castEv:SetScript("OnEvent", function()
  if DB.castOn then U.UpdateCasts() end
  if event == "PLAYER_TARGET_CHANGED" and U.UpdateTargetClass then U.UpdateTargetClass() end
end)

-- 施法条位置：拖动时存进 DB，但以前没有任何地方读回来，重登就回到默认位置。
function U.ApplyCastAnchors()
  local list = { { U.castSelf, DB.castSelfAnchor }, { U.castTarget, DB.castTargetAnchor } }
  local i
  for i = 1, #list do
    local f, a = list[i][1], list[i][2]
    if f and a and not U.IsDragging(f) then
      f:ClearAllPoints()
      f:SetPoint(a[1], UIParent, a[2], a[3], a[4])
    end
  end
end

function U.UpdateCasts(idle)
  if idle and not U.previewSelf and not U.previewTarget
     and not (U.castSelf and U.castSelf:IsShown())
     and not (U.castTarget and U.castTarget:IsShown()) then
    return
  end
  if not DB.castOn or DB.modCast == false then
    U.castSelf:Hide()
    U.castTarget:Hide()
      return
  end
  if U.castSelf.SetAlpha then U.castSelf:SetAlpha(1) end
  if U.castTarget.SetAlpha then U.castTarget:SetAlpha(1) end
  local sp, st = readCast("player"), readCast("target")
  -- 预览：模拟一次 3 秒施法
  local now2 = GetTime()
  if U.previewSelf then
    local ph = now2 % 3
    sp = { name = "预览", startT = now2 - ph, stopT = now2 - ph + 3 }
  end
  if U.previewTarget then
    local ph2 = now2 % 3
    st = { name = "预览", startT = now2 - ph2, stopT = now2 - ph2 + 3 }
  end
  paintBar(U.castSelf, "player", sp)
  paintBar(U.castTarget, "target", st)
end


end

do  -- 选择器
-- AIbar 选择器：技能 / 宏 / 物品
local U = AIbar
local COLS, ROWS = 7, 5
local PAGE_SIZE = COLS * ROWS

local f = CreateFrame("Frame", "AIbarPicker", UIParent)
f:SetWidth(COLS * 66 + 16)
f:SetHeight(ROWS * 66 + 134)
f:SetPoint("CENTER", UIParent, "CENTER", 0, 30)
-- 以前为了被背包盖住用 LOW；背包整合已删，这个面板要能压在其它窗口上面
f:SetFrameStrata("DIALOG")
if f.SetFrameLevel then f:SetFrameLevel(120) end
f:SetMovable(true)
f:EnableMouse(true)
f:RegisterForDrag("LeftButton")
f:SetScript("OnDragStart", function() this:StartMoving() end)
f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
f:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 12,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
f:SetBackdropColor(0.05, 0.05, 0.06, 0.96)
f:SetBackdropBorderColor(0.6, 0.5, 0.32, 1)

local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOP", f, "TOP", 0, -10)
title:SetText("|cffFFD200" .. L("选择一个技能 / 宏 / 物品") .. "|r")
U.regI18n(function() title:SetText("|cffFFD200" .. L("选择一个技能 / 宏 / 物品") .. "|r") end)

local state = { mode = "spell", page = 1, slot = 1, list = {}, showAll = false }

local function mkBtn(parent, text, x, y, w, h, fn)
  local b = CreateFrame("Button", nil, parent)
  b:SetWidth(w); b:SetHeight(h)
  b:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
  b:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  b:SetBackdropColor(0.18, 0.16, 0.12, 0.92)
  b:SetBackdropBorderColor(0.5, 0.42, 0.28, 1)
  local l = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  l:SetPoint("CENTER", b, "CENTER", 0, 0)
  l:SetText(text)
  b.lbl = l
  b:SetScript("OnClick", fn)
  return b
end

local tabs = {}
local function setMode(m)
  if state.mode ~= m then state.page = 1 end
  state.mode = m
  local i
  for i = 1, #tabs do
    if tabs[i].key == m then
      tabs[i]:SetBackdropColor(0.3, 0.26, 0.16, 0.95)
    else
      tabs[i]:SetBackdropColor(0.18, 0.16, 0.12, 0.92)
    end
  end
  U.RefreshPicker()
end

local tabDefs = { { "spell", "技能" }, { "macro", "宏" }, { "item", "物品" } }
local t
for t = 1, 3 do
  local d = tabDefs[t]
  tabs[t] = mkBtn(f, d[2], 8 + (t - 1) * 86, -30, 80, 28, function()
    setMode(this.key)
  end)
  tabs[t].key = d[1]
end

local cells = {}
local c
for c = 1, PAGE_SIZE do
  local b = CreateFrame("Button", nil, f)
  b:SetWidth(60); b:SetHeight(60)
  local col = (c - 1) % COLS
  local row = math.floor((c - 1) / COLS)
  b:SetPoint("TOPLEFT", f, "TOPLEFT", 9 + col * 66, -(66 + row * 66))
  b.slotArt = b:CreateTexture(nil, "BACKGROUND")
  b.slotArt:SetAllPoints(b)
  b.slotArt:SetTexture("Interface\\Buttons\\UI-Quickslot2")
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetPoint("TOPLEFT", b, "TOPLEFT", 3, -3)
  b.icon:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -3, 3)
  b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  b.cnt = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.cnt:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -2, 2)
  b.cnt:SetTextColor(1, 1, 1)
  if b.cnt.SetFont then
    local fn = b.cnt:GetFont()
    if fn then b.cnt:SetFont(fn, 12, "OUTLINE") end
  end

  b.hl = b:CreateTexture(nil, "HIGHLIGHT")
  b.hl:SetAllPoints(b)
  b.hl:SetTexture(1, 1, 1, 0.2)
  b:SetScript("OnClick", function()
    if this.entry and this.entry.assign then
      this.entry.assign()
      U.Refresh()
      if U.RefreshExtra then U.RefreshExtra() end
      f:Hide()
    end
  end)
  b:SetScript("OnEnter", function()
    if this.entry and this.entry.label then
      GameTooltip:SetOwner(this, "ANCHOR_RIGHT")
      GameTooltip:AddLine(this.entry.label, 1, 1, 1)
      GameTooltip:Show()
    end
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  cells[c] = b
end

local pageLbl = f:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
pageLbl:SetPoint("TOP", f, "TOP", -46, -(66 + ROWS * 66 + 4))

-- 「全部」：临时把背包里所有东西都列出来（默认还是只列能用的消耗品/装备）
local bAll
bAll = mkBtn(f, "全部", COLS * 66 - 92, -(66 + ROWS * 66 - 2), 84, 24, function()
  state.showAll = not state.showAll
  state.page = 1
  if state.showAll then
    bAll:SetBackdropColor(0.32, 0.27, 0.15, 0.98)
    bAll:SetBackdropBorderColor(0.85, 0.7, 0.3, 1)
  else
    bAll:SetBackdropColor(0.18, 0.16, 0.12, 0.92)
    bAll:SetBackdropBorderColor(0.5, 0.42, 0.28, 1)
  end
  U.RefreshPicker()
end)
bAll:Hide()
U.pickerAllBtn = bAll

mkBtn(f, "上一页", 9, -(66 + ROWS * 66 + 28), 104, 32, function()
  if state.page > 1 then state.page = state.page - 1; U.RefreshPicker() end
end)
mkBtn(f, "下一页", 119, -(66 + ROWS * 66 + 28), 104, 32, function()
  if state.page * PAGE_SIZE < #state.list then state.page = state.page + 1; U.RefreshPicker() end
end)
mkBtn(f, "清空", COLS * 66 - 208, -(66 + ROWS * 66 + 28), 92, 32, function()
  local slot = state and state.slot
  if not slot then return end
  if type(PickupAction) == "function" then
    pcall(PickupAction, slot)
    if type(ClearCursor) == "function" then pcall(ClearCursor) end
  end
  U.Refresh()
  if U.RefreshExtra then U.RefreshExtra() end
end)

mkBtn(f, "关闭", COLS * 66 - 100, -(66 + ROWS * 66 + 28), 92, 32, function() f:Hide() end)

-- ---- 数据 ----
local function collectSpells()
  local out = {}
  if not GetNumSpellTabs then return out end
  local tab = 1
  local n = GetNumSpellTabs()
  while tab <= n do
    local nm, tex, off, num = GetSpellTabInfo(tab)
    if num and off then
      local k
      for k = 1, num do
        local id = off + k
        local bt = (type(BOOKTYPE_SPELL) == "string") and BOOKTYPE_SPELL or "spell"
        local okn, sname = pcall(GetSpellName, id, bt)
        if not okn or type(sname) ~= "string" or sname == "" then
          okn, sname = pcall(GetSpellName, id)
        end
        if okn and type(sname) == "string" and sname ~= "" then
          local ic = nil
          if type(GetSpellTexture) == "function" then
            local okt, v = pcall(GetSpellTexture, id, bt)
            if okt and type(v) == "string" and v ~= "" then ic = v end
            if not ic then
              okt, v = pcall(GetSpellTexture, id)
              if okt and type(v) == "string" and v ~= "" then ic = v end
            end
          end
          ic = ic or tex
          local nmLocal = sname
          out[#out + 1] = {
            icon = ic,
            label = nmLocal,
            assign = function()
              if type(PickupSpell) == "function" then pcall(PickupSpell, id, bt) end
              if type(PlaceAction) == "function" then pcall(PlaceAction, state.slot) end
              if type(ClearCursor) == "function" then pcall(ClearCursor) end
            end,
          }
        end
      end
    end
    tab = tab + 1
  end
  return out
end

local macroCache, macroCacheAt = nil, 0
local function collectMacros()
  -- 宏很少变：30 秒内复用上一次的结果，避免每次切页签扫 72×3 次
  if macroCache and GetTime() - macroCacheAt < 30 then return macroCache end
  local out = {}
  if type(GetNumMacros) ~= "function" or type(GetMacroInfo) ~= "function" then return out end
  -- EH_Bar 的写法：GetNumMacros 返回 通用数 + 角色专用数，两者要相加
  local okn, na, nc = pcall(GetNumMacros)
  local total = 0
  if okn then
    total = (tonumber(na) or 0) + (tonumber(nc) or 0)
  end
  -- 有的客户端把角色宏放在更大的下标上，直接扫到 72 个兜底
  if total < 72 then total = 72 end
  local seen = {}
  local i
  for i = 1, total do
    local oki, mn, mt = pcall(GetMacroInfo, i)
    if not (oki and type(mn) == "string" and mn ~= "") then
      -- 有的客户端角色宏要带第二个参数
      oki, mn, mt = pcall(GetMacroInfo, i, true)
    end
    if not (oki and type(mn) == "string" and mn ~= "") then
      oki, mn, mt = pcall(GetMacroInfo, i, 1)
    end
    if oki and type(mn) == "string" and mn ~= "" and not seen[mn] then
      seen[mn] = true
      local idx = i
      out[#out + 1] = {
        icon = mt or "Interface\\Icons\\INV_Misc_Note_01",
        label = mn,
        assign = function()
          if type(PickupMacro) == "function" then pcall(PickupMacro, idx) end
          if type(PlaceAction) == "function" then pcall(PlaceAction, state.slot) end
          if type(ClearCursor) == "function" then pcall(ClearCursor) end
        end,
      }
    end
  end
  macroCache, macroCacheAt = out, GetTime()
  return out
end

-- 动作条只能放“能使用/装备”的东西：材料、配方、任务物品放上去也点不动，直接不列。
local NOT_ON_BAR = {
  "材料", "施法材料", "商品", "Trade Goods", "Reagent",
  "配方", "食谱", "图纸", "Recipe",
  "容器", "背包", "Container", "Bag",
  "箭袋", "Quiver", "弹药", "Projectile",
  "任务物品", "任务", "Quest",
  "货币", "Money",
}

local function classIsBad(cls)
  if type(cls) ~= "string" or cls == "" then return false end
  local i
  for i = 1, table.getn(NOT_ON_BAR) do
    if string.find(cls, NOT_ON_BAR[i], 1, true) then return true end
  end
  return false
end

local function itemClassOf(link)
  if type(link) ~= "string" or type(GetItemInfo) ~= "function" then return nil end
  local iid = tonumber(string.match(link, "item:(%d+)"))
  if not iid then return nil end
  local ok, _n, _l, _q, _il, _rl, cls = pcall(GetItemInfo, iid)
  if ok and type(cls) == "string" then return cls end
  return nil
end

-- 类别不可靠（这个客户端很多物品的 GetItemInfo 还没缓存，返回 nil），
-- 再看提示框：有「使用」或装备部位才算能用；配方（教你…）、任务物品、背包、材料都没有。
local EQUIP_WORDS = { "主手", "副手", "单手", "双手", "头部", "颈部", "肩部", "背部",
  "胸部", "手腕", "手套", "腰部", "腿部", "脚", "手指", "饰品", "盾牌", "副手物品",
  "Main Hand", "Off Hand", "One-Hand", "Two-Hand", "Head", "Neck", "Shoulder", "Back",
  "Chest", "Wrist", "Hands", "Waist", "Legs", "Feet", "Finger", "Trinket", "Shield" }

local function itemUsableFromBag(bag, slot)
  if type(GameTooltip) ~= "table" or type(GameTooltip.SetBagItem) ~= "function" then return true end
  pcall(GameTooltip.SetOwner, GameTooltip, UIParent, "ANCHOR_NONE")
  local ok = pcall(GameTooltip.SetBagItem, GameTooltip, bag, slot)
  if not ok then return true end
  local txt = ""
  local i
  for i = 1, 16 do
    local fs = G("GameTooltipTextLeft" .. i)
    local t = fs and fs.GetText and fs:GetText()
    if type(t) == "string" and t ~= "" then txt = txt .. "\n" .. t end
  end
  pcall(GameTooltip.Hide, GameTooltip)
  if txt == "" then return true end                 -- 读不到就放行，别误伤
  -- 施法材料/材料/商品：一律不放
  if string.find(txt, "施法材料", 1, true) then return false end
  if string.find(txt, "材料", 1, true) then return false end
  if string.find(txt, "Reagent", 1, true) then return false end
  if string.find(txt, "Trade Goods", 1, true) then return false end
  if string.find(txt, "任务物品", 1, true) then return false end
  if string.find(txt, "教你", 1, true) then return false end      -- 配方/图纸
  if string.find(txt, "使用", 1, true) then return true end
  if string.find(txt, "Use:", 1, true) then return true end
  local k
  for k = 1, #EQUIP_WORDS do
    if string.find(txt, EQUIP_WORDS[k], 1, true) then return true end
  end
  return false
end

local function collectItems()
  local out = {}
  local bag
  for bag = 0, 4 do
    local slots = GetContainerNumSlots(bag) or 0
    local s
    for s = 1, slots do
      local tex, count = GetContainerItemInfo(bag, s)
      if tex then
        local link = GetContainerItemLink(bag, s)
        local cls = itemClassOf(link)
        local bad = false
        if not state.showAll then
          bad = classIsBad(cls) or (not itemUsableFromBag(bag, s))
        end
        if not bad then
          local nm = "物品"
          if type(link) == "string" then
            local n2 = string.match(link, "%[(.-)%]")
            if n2 and n2 ~= "" then nm = n2 end
          end
          local cnt = tonumber(count) or 1
          local b2, s2 = bag, s
          out[#out + 1] = {
            icon = tex,
            label = nm .. " x" .. cnt,
            count = cnt,
            assign = function()
              if type(PickupContainerItem) == "function" then pcall(PickupContainerItem, b2, s2) end
              if type(PlaceAction) == "function" then pcall(PlaceAction, state.slot) end
              if type(ClearCursor) == "function" then pcall(ClearCursor) end
              -- 放上去时就知道物品 id，顺手记住：以后背包空了也能判定“用光”
              local iid = type(link) == "string" and tonumber(string.match(link, "item:(%d+)"))
              if iid and tex then
                local k2 = state.slot .. "|" .. tex
                U.slotItem[k2] = iid
                DB.slotItem = DB.slotItem or {}
                DB.slotItem[k2] = iid
              end
            end,
          }
        end
      end
    end
  end
  return out
end
U.collectItems = collectItems

function U.RefreshPicker()
  if bAll then
    if state.mode == "item" then bAll:Show() else bAll:Hide() end
  end
  if state.mode == "spell" then state.list = collectSpells()
  elseif state.mode == "macro" then state.list = collectMacros()
  else state.list = collectItems() end

  local start = (state.page - 1) * PAGE_SIZE
  local c2
  for c2 = 1, PAGE_SIZE do
    local cell = cells[c2]
    local e = state.list[start + c2]
    if e then
      cell.entry = e
      cell.icon:SetTexture(e.icon)
      cell.cnt:SetText(e.count and tostring(e.count) or "")
      cell:Show()
    else
      cell.entry = nil
      cell.icon:SetTexture(nil)
      cell.cnt:SetText("")
      cell:Hide()
    end
  end
  local pages = math.ceil(#state.list / PAGE_SIZE)
  if pages < 1 then pages = 1 end
  if state.mode == "macro" and #state.list == 0 then
    pageLbl:SetText("|cffff8888" .. L("客户端没有提供宏列表，直接用技能即可") .. "|r")
  else
    pageLbl:SetText(L("第 ") .. state.page .. " / " .. pages .. L(" 页 · 共 ") .. #state.list .. L(" 项"))
  end
end

function U.OpenPicker(slot)
  state.slot = slot
  setMode(state.mode or "spell")
  f:Show()
end

f:Hide()

end

-- ---------- 微调高亮：选中的组件在外面套一圈闪的金边 ----------
do
  local hl = CreateFrame("Frame", "AIbarTuneHL", UIParent)
  -- 金框必须在面板之上，否则组件被拖到面板范围内就“消失”了；
  -- 光框不吃鼠标，所以不会挡住真实按钮的点击
  if hl.SetFrameStrata then hl:SetFrameStrata("TOOLTIP") end
  if hl.SetFrameLevel then hl:SetFrameLevel(90) end
  if hl.EnableMouse then pcall(hl.EnableMouse, hl, false) end
  hl:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 26,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  hl:SetBackdropColor(1, 0.84, 0.30, 0.10)
  hl:SetBackdropBorderColor(1, 0.84, 0.30, 0.9)
  hl:Hide()
  hl:SetScript("OnUpdate", function()
    local a = 0.8 + 0.2 * math.sin((U.now or 0) * 6)
    hl:SetBackdropBorderColor(1, 0.86, 0.20, a)
    hl:SetBackdropColor(1, 0.86, 0.20, 0.24 + 0.10 * math.sin((U.now or 0) * 6))
  end)
  U.tuneHL = hl
end

function U.TuneHide()
  if U.tuneHL then U.tuneHL:Hide() end
end

-- 组件索引 -> 名字（金框中间显示用）
function U.TuneName(i)
  if not i then return nil end
  if U.NUDGE and U.NUDGE[i] then return U.NUDGE[i][1] end
  local extra = { "职业标", "聊天按钮", "标记" }
  local k = i - #(U.NUDGE or {})
  return extra[k]
end

-- 取框体在屏幕上的 BOTTOMLEFT + 宽高（拿不到就返回 nil）
function U.TuneRect(fr)
  if not fr or not fr.GetLeft then return nil end
  local l, b = fr:GetLeft(), fr:GetBottom()
  if not l or not b then return nil end
  local r = fr.GetRight and fr:GetRight()
  local t = fr.GetTop and fr:GetTop()
  local w = (r and (r - l)) or fr:GetWidth()
  local h = (t and (t - b)) or fr:GetHeight()
  if not w or not h or w <= 0 or h <= 0 then return nil end
  return l, b, w, h
end

-- 把高亮框套到目标上；拿不到坐标就藏起来
-- 组件隐藏时按存档锚点算位置，保证编辑模式还能看到金框
function U.TuneRectByAnchor(fr, key)
  if not fr or not key then return nil end
  local a = DB[key]
  if type(a) ~= "table" or type(a[3]) ~= "number" or type(a[4]) ~= "number" then
    if key ~= "bagSortAnchor" then return nil end
    local uw, uh = U.VisibleRect()
    if not uw or uw < 100 then uw = 1024 end
    if not uh or uh < 100 then uh = 768 end
    local w2 = (fr.GetWidth and fr:GetWidth()) or 56
    local h2 = (fr.GetHeight and fr:GetHeight()) or 56
    if w2 < 40 then w2 = 56 end
    if h2 < 40 then h2 = 56 end
    return uw - 140 - w2, uh - 180 - h2, w2, h2
  end
  local w = (fr.GetWidth and fr:GetWidth()) or 40
  local h = (fr.GetHeight and fr:GetHeight()) or 40
  if not w or not h or w <= 0 or h <= 0 then w, h = 54, 54 end
  -- 组件隐藏时框体常被算成 1px：按按钮实际大小兜底，别画出一个小点
  if w < 40 then w = 54 end
  if h < 40 then h = 54 end
  -- 施法条/资源条是细长条，不能用按钮的 54 兜底
  if key == "castSelfAnchor" then
    w, h = (DB.castW or 240), (DB.castH or 18)
  elseif key == "castTargetAnchor" then
    w, h = (DB.castTW or 240), (DB.castTH or 18)
  elseif key == "resAnchor" then
    w = DB.resWidth or 200
    h = (fr and fr.GetHeight and fr:GetHeight()) or 0
    if not h or h < 20 then h = 60 end
  end
  local l, b
  local pt = a[1]
  if pt == "BOTTOMLEFT" then l, b = a[3], a[4]
  elseif pt == "BOTTOM" then l, b = a[3] - w / 2, a[4]
  elseif pt == "TOP" then l, b = a[3] - w / 2, a[4] - h
  elseif pt == "LEFT" then l, b = a[3], a[4] - h / 2
  elseif pt == "RIGHT" then l, b = a[3] - w, a[4] - h / 2
  elseif pt == "CENTER" then l, b = a[3] - w / 2, a[4] - h / 2
  elseif pt == "BOTTOMRIGHT" then l, b = a[3] - w, a[4]
  elseif pt == "TOPLEFT" then l, b = a[3], a[4] - h
  elseif pt == "TOPRIGHT" then l, b = a[3] - w, a[4] - h
  else return nil end
  return l, b, w, h
end

function U.TuneHighlight(fr, idx)
  local hl = U.tuneHL
  if not hl or U.tuneDragging then return end
  local l, b, w, h
  if fr and fr:IsShown() then
    l, b, w, h = U.TuneRect(fr)
  end
  if not l and idx and U.NUDGE and U.NUDGE[idx] then
    l, b, w, h = U.TuneRectByAnchor(fr, U.NUDGE[idx][3])
  end
  if not l then U.TuneHide(); return end
  hl:ClearAllPoints()
  hl:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - 2, b - 2)
  hl:SetWidth(w + 4)
  hl:SetHeight(h + 4)
  if hl.txt then hl.txt:SetText(U.L(U.TuneName(idx) or "")) end
  hl:Show()
end

-- 微调目标名 -> 框体（组件在 U.NUDGE，另外三个单独列）
function U.TuneFrame(i)
  local t = U.NUDGE and U.NUDGE[i]
  if t then return getglobal(t[2]) end
  return nil
end

-- 配置面板很大（几百个框体），改成第一次打开时再建，减少登录时的开销
do  -- 配置面板
local U = AIbar
local DB = AIbarDB

local W, H = 360, 526
local p = CreateFrame("Frame", "AIbarConfig", UIParent)
p:SetWidth(360)
p:SetHeight(560)
p:SetPoint("CENTER", UIParent, "CENTER", 0, 40)
p:SetFrameStrata("DIALOG")
p:SetMovable(true)
p:EnableMouse(true)
p:RegisterForDrag("LeftButton")
p:SetScript("OnDragStart", function() this:StartMoving() end)
p:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
p:SetBackdrop({
  bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
  edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
  tile = true, tileSize = 16, edgeSize = 12,
  insets = { left = 4, right = 4, top = 4, bottom = 4 },
})
-- 配置页整体放大：在设备自适应系数上再乘 1.15，按钮和文字一起变大，手机上更好点
p:SetScale(math.min(1.4, (DEV_S or 1) * (U.TouchMode and 1.15 or 1.0)))
p:SetBackdropColor(0.05, 0.05, 0.06, 0.96)
p:SetBackdropBorderColor(0.42, 0.39, 0.34, 1)

local title = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
title:SetPoint("TOPLEFT", p, "TOPLEFT", 14, -10)
local function titleText()
  return "|cffd8c081" .. L("AiBar 配置") .. "|r |cff888888v1.0.8 by Hxy|r"
end
title:SetText(titleText())
U.regI18n(function() title:SetText(titleText()) end)

-- ===== 布局常量 =====
local PADX = 16          -- 左右内边距
local ROW = 36           -- 行高
local SGAP = 26          -- 分区标题到下一行的距离
local TOP = -84          -- 内容起始 y
local pages = { {}, {}, {}, {}, {} }
local curTab = 1

local tabBtns = {}

local function reg(o) if o then table.insert(pages[curTab], o) end return o end

local function mkBtn(text, x, y, w, h, fn, noReg)
  local key = text
  text = L(text)
  local b = CreateFrame("Button", nil, p)
  b:SetWidth(w); b:SetHeight(h)
  b:SetPoint("TOPLEFT", p, "TOPLEFT", x, y)
  b:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
  b:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
  b.lbl = b:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  b.lbl:SetPoint("CENTER", b, "CENTER")
  b.lbl:SetText(text)
  U.regI18n(function() b.lbl:SetText(L(key)) end)
  b:SetScript("OnClick", fn)
  b:SetScript("OnEnter", function() this:SetBackdropColor(0.24, 0.22, 0.19, 0.98) end)
  b:SetScript("OnLeave", function()
    if b.isSel then return end
    this:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
  end)
  if not noReg then reg(b) end
  return b
end

local widgets = {}
-- 开关按钮统一排版：名字靠左、开关字样靠右，纵向对齐
-- 开关状态不再用「开/关」文字（手机上字挤在名字右边很难看），
-- 改成整块按钮的边框：开着是绿框，关掉是原来的灰框。
local TOGGLE_ON = { 0.25, 0.95, 0.45 }
local TOGGLE_OFF = { 0.4, 0.37, 0.33 }

local function setToggle(b, name, on)
  if not b then return end
  b.lbl:ClearAllPoints()
  b.lbl:SetPoint("CENTER", b, "CENTER", 0, 0)
  if b.lbl.SetJustifyH then b.lbl:SetJustifyH("CENTER") end
  b.lbl:SetText(L(name))
  local c = on and TOGGLE_ON or TOGGLE_OFF
  b:SetBackdropBorderColor(c[1], c[2], c[3], 1)
end

local function syn()
  local i
  for i = 1, #widgets do widgets[i]() end
  -- 连续点 +/- 时合并写盘，1.2 秒后再落盘，避免每次都调三次 SaveVariables
  if U.SaveSoon then U.SaveSoon() end
end
-- 面板缩放：右上角 - / +（记在 cfgScale，下次打开沿用）
local function applyPanelScale(v)
  v = math.max(0.7, math.min(2.0, v))
  v = math.floor(v * 10 + 0.5) / 10   -- 只保留一位小数，避免累加误差
  local cur = DB.cfgScale or 1.15
  local ds = v - cur
  DB.cfgScale = v
  -- 面板锚点通常是 CENTER：按尺寸差把锚点挪一半，视觉上左上角不动
  local pt, rel, rp, x, y = p:GetPoint(1)
  if pt ~= "CENTER" then pt, rel, rp, x, y = "CENTER", nil, UIParent, 0, 0 end
  x, y = x or 0, y or 0
  p:SetScale(v)
  if ds ~= 0 and pt == "CENTER" then
    local W2, H2 = p:GetWidth() or 0, p:GetHeight() or 0
    p:ClearAllPoints()
    p:SetPoint("CENTER", rp or UIParent, "CENTER", x + W2 * ds / 2, y - H2 * ds / 2)
  end
  U.Save(true)
end
if DB.cfgScale then
  p:SetScale(DB.cfgScale)
else
  -- 老存档里没有这个值：按默认缩放写回去，重载后就不会跳
  DB.cfgScale = math.min(1.4, (DEV_S or 1) * (U.TouchMode and 1.15 or 1.0))
end
local scLabel
U.cfgScaleLabel = nil
local function updateScaleLabel()
  if scLabel then
    scLabel:SetText(string.format("%.1f", DB.cfgScale or 1))
  end
end
do
  scLabel = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  U.cfgScaleLabel = scLabel
  scLabel:SetPoint("RIGHT", p, "TOPRIGHT", -78, -19)
  scLabel:SetText(string.format("%.1f", DB.cfgScale or 1))
  local bSM = mkBtn("-", 0, 0, 28, 26, function()
    applyPanelScale((DB.cfgScale or 1.15) - 0.1)
    updateScaleLabel()
  end, true)
  bSM:ClearAllPoints(); bSM:SetPoint("TOPRIGHT", p, "TOPRIGHT", -42, -6)
  local bSP = mkBtn("+", 0, 0, 28, 26, function()
    applyPanelScale((DB.cfgScale or 1.15) + 0.1)
    updateScaleLabel()
  end, true)
  bSP:ClearAllPoints(); bSP:SetPoint("TOPRIGHT", p, "TOPRIGHT", -8, -6)

  -- 语言放标题行右侧，紧挨缩放
  local langBtns = {}
  local li
  local opts = { { "zh", "ZH" }, { "en", "EN" } }
  for li = 1, #opts do
    local code, name = opts[li][1], opts[li][2]
    local b = mkBtn(name, 0, 0, 44, 26, function()
      DB.lang = code
      U.Save(true)
      -- 立刻按新语言重套一遍，别等 /reload 后有的字还是中文
      if U.ReI18n then pcall(U.ReI18n) end
      if p:IsShown() then pcall(syn) end
      U.LangReloadTip(code)
    end, true)
    b:ClearAllPoints()
    b:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 122 + (li - 1) * 48, 16)
    langBtns[li] = { code = code, b = b }
  end
  widgets[#widgets + 1] = function()
    local cur = U.CurLang()
    local k
    for k = 1, #langBtns do
      local e = langBtns[k]
      if e.code == cur then
        e.b:SetBackdropColor(0.55, 0.44, 0.18, 1)
        e.b:SetBackdropBorderColor(1, 0.86, 0.35, 1)
      else
        e.b:SetBackdropColor(0.14, 0.13, 0.12, 0.95)
        e.b:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
      end
    end
  end
end

local function touch()
  U.Geo = true
  U.modDirty = true
  syn()
  U.ApplyChatBar()
  U.ApplyNative()
  U.Refresh()
end

local function section(text, y)
  local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("TOPLEFT", p, "TOPLEFT", PADX, y - 8)
  fs:SetText("|cffb99a55" .. L(text) .. "|r")
  U.regI18n(function() fs:SetText("|cffb99a55" .. L(text) .. "|r") end)
  reg(fs)
  return fs
end

-- 加宽时保持中心不变：把左/右锚点换算成 BOTTOM 居中锚点
function U.CenterForWidth(key)
  local fr, akey
  if key == "castW" then fr, akey = U.castSelf, "castSelfAnchor"
  elseif key == "castTW" then fr, akey = U.castTarget, "castTargetAnchor"
  elseif key == "resWidth" then fr, akey = G("AIbarRes"), "resAnchor"
  else return end
  local a = DB[akey]
  if not fr or not a then return end
  if a[1] == "BOTTOM" and a[2] == "BOTTOM" then return end
  local uw = UIParent:GetWidth() or 0
  local sc = fr.GetScale and fr:GetScale() or 1
  if type(sc) ~= "number" or sc <= 0 then sc = 1 end
  local w
  if key == "resWidth" then
    w = ((DB.resWidth or 200) * (FS and FS() or 1) - 10) * sc
  else
    w = math.max(120, math.min(520, DB[key] or 240)) * sc
  end
  local H = (fr:GetHeight() or 0) * sc
  local pt, x, y = a[1], a[3], a[4]
  local nx, ny
  local L, T = fr:GetLeft(), fr:GetTop()
  if L and T then
    nx = L + w / 2 - uw / 2
    ny = T - H
  elseif pt == "BOTTOMLEFT" then
    nx = x + w / 2 - uw / 2
    ny = y
  elseif pt == "BOTTOMRIGHT" then
    nx = uw / 2 + x - w / 2
    ny = y
  else
    return
  end
  DB[akey] = { "BOTTOM", "BOTTOM", nx, ny }
end

local function stepper(y, label, key, min, max, step, suffix)
  local lb = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lb:SetPoint("TOPLEFT", p, "TOPLEFT", PADX, y - 20)
  lb:SetText(L(label))
  U.regI18n(function() lb:SetText(L(label)) end)
  reg(lb)
  local val = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  val:SetPoint("TOPRIGHT", p, "TOPRIGHT", -124, y - 20)   -- 靠右对齐，紧挨 -/+ 按钮
  reg(val)
  local bM = mkBtn("-", 246, y - 8, 40, 30, function()
    if U.CenterForWidth then pcall(U.CenterForWidth, key) end
    DB[key] = math.max(min, DB[key] - step)
    touch()
  end)
  local bP = mkBtn("+", 290, y - 8, 40, 30, function()
    if U.CenterForWidth then pcall(U.CenterForWidth, key) end
    DB[key] = math.min(max, DB[key] + step)
    touch()
  end)
  widgets[#widgets + 1] = function()
    val:SetText(tostring(DB[key]) .. (suffix or ""))
  end
  return bM, bP
end

-- ===== 第 1 页:动作条 =====
curTab = 1
local y = TOP

-- 行1：选哪条
local barSel = {}
local bi
for bi = 1, 4 do
  barSel[bi] = mkBtn("第" .. bi .. "条", 14 + (bi - 1) * 84, y - 10, 80, 28, function()
    DB.curBar = bi
    touch()
  end)
end
y = y - ROW

local function stepperCfg(yy, label, field, min, max, step)
  local labelKey = label
  local lb = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  lb:SetPoint("TOPLEFT", p, "TOPLEFT", PADX, yy - 20)
  lb:SetText(L(labelKey))
  U.regI18n(function() lb:SetText(L(labelKey)) end)
  reg(lb)
  local val = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  val:SetPoint("TOPRIGHT", p, "TOPRIGHT", -124, yy - 20)
  reg(val)
  mkBtn("-", 246, yy - 8, 40, 30, function()
    local c = U.BarCfg(DB.curBar or 1)
    c[field] = math.max(min, c[field] - step)
    touch()
  end)
  mkBtn("+", 290, yy - 8, 40, 30, function()
    local c = U.BarCfg(DB.curBar or 1)
    c[field] = math.min(max, c[field] + step)
    touch()
  end)
  widgets[#widgets + 1] = function()
    val:SetText(tostring(U.BarCfg(DB.curBar or 1)[field]))
  end
end

stepperCfg(y, "每行数量", "cols", 1, 12, 1); y = y - ROW
stepperCfg(y, "格子数量", "slots", 1, 12, 1); y = y - ROW
stepperCfg(y, "图标尺寸", "icon", 44, 96, 4); y = y - ROW
stepperCfg(y, "格子间距", "gap", 0, 20, 2); y = y - ROW

local bSkin = mkBtn("背景", 14, y - 8, 80, 30, function() DB.skin = not DB.skin; touch() end)
local bSimple = mkBtn("简洁", 98, y - 8, 80, 30, function()
  local on = (DB.hideEmpty and DB.hideMacroName)
  DB.hideEmpty = not on
  DB.hideMacroName = not on
  touch()
end)
local bLockSkill = mkBtn("锁定", 182, y - 8, 80, 30, function()
  DB.skillLock = not DB.skillLock
  touch()
end)
local bReset = mkBtn("重置", 266, y - 8, 80, 30, function()
  if not U.barResetArm or (U.now or 0) > (U.barResetUntil or 0) then
    U.barResetArm = true
    U.barResetUntil = (U.now or 0) + 3
    bReset.lbl:SetText("|cffffcc55" .. L("再次确认") .. "|r")
    return
  end
  U.barResetArm = nil
  bReset.lbl:SetText(L("重置"))
  local cb2 = DB.curBar or 1
  local c2 = U.BarCfg(cb2)
  c2.cols, c2.slots, c2.icon, c2.gap = 6, 12, 72, 8
  local ak = (cb2 == 1) and "anchor" or ("bar" .. cb2 .. "Anchor")
  U.ResetAnchors({ [ak] = true })
  syn()
end)
y = y - ROW
local bShowBar = mkBtn("显示", 14, y - 8, 80, 30, function()
  local cb = DB.curBar or 1
  if cb == 1 then return end
  local k = "bar" .. cb
  DB[k] = not DB[k]
  touch()
end)
y = y - ROW

local PAGE1_H = -y + 70

widgets[#widgets + 1] = function()
  local cb = DB.curBar or 1
  local i2
  for i2 = 1, 4 do
    local bt = barSel[i2]
    if i2 == cb then
      bt.isSel = true
      bt:SetBackdropColor(0.55, 0.44, 0.18, 1)
      bt:SetBackdropBorderColor(1, 0.86, 0.35, 1)
      bt.lbl:SetText("|cffffe08a▶ " .. L("第" .. i2 .. "条") .. "|r")
    else
      bt.isSel = false
      bt:SetBackdropColor(0.14, 0.13, 0.12, 0.95)
      bt:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
      bt.lbl:SetText(L("第" .. i2 .. "条"))
    end
  end
  setToggle(bSkin, "背景", DB.skin)
  setToggle(bSimple, "简洁", (DB.hideEmpty and DB.hideMacroName))
  setToggle(bLockSkill, "锁定", DB.skillLock)
  local cb2 = DB.curBar or 1
  if cb2 == 1 then
    bShowBar.lbl:SetText("|cff888888" .. L("常开") .. "|r")
    bShowBar:SetBackdropBorderColor(0.35, 0.35, 0.35, 1)
  else
    local on = DB["bar" .. cb2] and true or false
    bShowBar.lbl:SetText(L(on and "打开" or "关闭"))
    local c = on and TOGGLE_ON or TOGGLE_OFF
    bShowBar:SetBackdropBorderColor(c[1], c[2], c[3], 1)
  end
end

-- ===== 第 2 页:资源 =====
-- 整页包在函数里，避免主块再吃 200 个 local 名额
local PAGE2_H = (function()
curTab = 2
local y = TOP

local MODS = {
  { k = "power",  on = "resPower",  label = "资源条" },
  { k = "swing",  on = "resSwing",  label = "平砍"   },
  { k = "combo",  on = "resCombo",  label = "连击点" },
  { k = "self",   on = "resSelf",   label = "自己血" },
  { k = "target", on = "resTarget", label = "目标血" },
  { k = "pet",    on = "resPet",    label = "宠物血" },
  { k = "shard",  on = "resShard",  label = "碎片"   },
}
local resSel = 1
local function modSel() return MODS[resSel] end
-- 选中「平砍」时用子项：主手/副手/远程
local function curKey()
  local m = modSel()
  if m.k == "swing" then
    local n0 = U.swingSub or 1
    if n0 == 2 then return "swing2", "resSwing2" end
    if n0 == 3 then return "swing3", "resSwing3" end
  end
  return m.k, m.on
end

DB.resTxt = DB.resTxt or {}

section("显示", y); y = y - SGAP

local bRBg = mkBtn("背景", 14, y - 8, 80, 30, function() DB.resBg = not DB.resBg; touch() end)
local bRCb = mkBtn("仅战斗", 98, y - 8, 80, 30, function() DB.resCombatOnly = not DB.resCombatOnly; touch() end)
local bRReset
bRReset = mkBtn("重置位置", 182, y - 8, 80, 30, function()
  if not U.resResetArm or (U.now or 0) > (U.resResetUntil or 0) then
    U.resResetArm = true
    U.resResetUntil = (U.now or 0) + 3
    bRReset.lbl:SetText("|cffffcc55" .. L("再次确认") .. "|r")
    return
  end
  U.resResetArm = nil
  bRReset.lbl:SetText(L("重置位置"))
  U.ResetAnchors({ resAnchor = true })
  syn()
end)
U.bRReset = bRReset
y = y - ROW

section("模块", y); y = y - SGAP

local chips = {}
local function chipRefresh()
  local i
  for i = 1, #chips do
    local b = chips[i]
    local on = DB[MODS[i].on] ~= false
    if i == resSel then
      b:SetBackdropColor(0.55, 0.44, 0.18, 1)
      b:SetBackdropBorderColor(1, 0.86, 0.35, 1)
    else
      b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
      b:SetBackdropBorderColor(on and 0.25 or 0.4, on and 0.95 or 0.37, on and 0.45 or 0.33, 1)
    end
    b.lbl:SetText((on and "" or "|cff888888") .. L(MODS[i].label) .. "|r")
  end
end

local i
local chipRows = math.ceil(#MODS / 4)
for i = 1, #MODS do
  local idx = i
  local r = math.floor((i - 1) / 4)
  local c = (i - 1) % 4
  chips[i] = mkBtn(MODS[i].label, 14 + c * 84, y - 8 - r * 32, 80, 30, function()
    resSel = idx
    chipRefresh()
    syn()
  end)
end
y = y - chipRows * 32 - 4

-- 调节区四行：缩放 / 高度 / 宽度 / 透明度，右边竖排 上 / 文 / 下
local yA = y

local function rowLabel(txt, off)
  local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  fs:SetPoint("TOPLEFT", p, "TOPLEFT", PADX, yA - off - 20)
  fs:SetText(L(txt))
  U.regI18n(function() fs:SetText(L(txt)) end)
  reg(fs)
  return fs
end
local function rowValue(off)
  local fs = p:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  fs:SetPoint("TOPRIGHT", p, "TOPRIGHT", -182, yA - off - 20)
  reg(fs)
  return fs
end
local function rowStep(off, fnMinus, fnPlus)
  mkBtn("-", 184, yA - off - 8, 36, 30, fnMinus)
  mkBtn("+", 224, yA - off - 8, 36, 30, fnPlus)
end

-- 缩放
rowLabel("缩放", 76)
local vScale = rowValue(76)
rowStep(76, function()
  DB.resScale = math.max(0.6, math.floor((DB.resScale - 0.1) * 10 + 0.5) / 10); touch()
end, function()
  DB.resScale = math.min(1.6, math.floor((DB.resScale + 0.1) * 10 + 0.5) / 10); touch()
end)

-- 高度（文字高度，按选中的条）
rowLabel("高度", 0)
local vHeight = rowValue(0)
rowStep(0, function()
  local k0 = curKey()
  local isSw = (k0 == "swing" or k0 == "swing2" or k0 == "swing3")
  local minH = isSw and 4 or 12
  DB.resH = DB.resH or {}
  DB.resH[k0] = math.max(minH, (DB.resH[k0] or minH) - 2)
  if U.resRefresh then pcall(U.resRefresh) end
  touch()
end, function()
  local k0 = curKey()
  local isSw = (k0 == "swing" or k0 == "swing2" or k0 == "swing3")
  local maxH = isSw and 10 or 40
  DB.resH = DB.resH or {}
  DB.resH[k0] = math.min(maxH, (DB.resH[k0] or 12) + 2)
  if U.resRefresh then pcall(U.resRefresh) end
  touch()
end)

-- 一条横线分隔：上面是每条（高度），下面是整条公共
do
  local ln = p:CreateTexture(nil, "ARTWORK")
  ln:SetTexture(0.62, 0.54, 0.34, 0.7)
  ln:SetWidth(348); ln:SetHeight(1)
  ln:SetPoint("TOPLEFT", p, "TOPLEFT", 6, yA - 44)
  reg(ln)
end

-- 宽度
rowLabel("宽度", 38)
local vWidth = rowValue(38)
rowStep(38, function()
  if U.CenterForWidth then pcall(U.CenterForWidth, "resWidth") end
  DB.resWidth = math.max(160, DB.resWidth - 20)
  touch()
end, function()
  if U.CenterForWidth then pcall(U.CenterForWidth, "resWidth") end
  DB.resWidth = math.min(420, DB.resWidth + 20)
  touch()
end)

-- 透明度
rowLabel("透明度", 114)
local vAlpha = rowValue(114)
rowStep(114, function()
  DB.resAlpha = math.max(0.3, math.floor((DB.resAlpha - 0.1) * 10 + 0.5) / 10); touch()
end, function()
  DB.resAlpha = math.min(1, math.floor((DB.resAlpha + 0.1) * 10 + 0.5) / 10); touch()
end)

-- 分组：上面三条是整条公共设置，最后一条是每条私有的高度
-- 右边四个键按行对齐：启/文/上/下
local bOn = mkBtn("启", 266, yA - 8, 80, 30, function()
  local k0, on0 = curKey()
  if DB[on0] == nil then DB[on0] = true end
  DB[on0] = not DB[on0]
  touch()
end)
local bTxt = mkBtn("文", 266, yA - 46, 80, 30, function()
  local k0 = curKey()
  DB.resTxt[k0] = not DB.resTxt[k0]
  touch()
end)
local bUp = mkBtn("上", 266, yA - 84, 80, 30, function()
  local m = modSel()
  local k0 = curKey()
  U.FixResData()
  local o = DB.resOrder
  local k
  for k = 2, #o do
    if o[k] == k0 then o[k], o[k - 1] = o[k - 1], o[k]; touch(); return end
  end
end)
local bDn = mkBtn("下", 266, yA - 122, 80, 30, function()
  local m = modSel()
  local k0 = curKey()
  U.FixResData()
  local o = DB.resOrder
  local k
  for k = 1, #o - 1 do
    if o[k] == k0 then o[k], o[k + 1] = o[k + 1], o[k]; touch(); return end
  end
end)

y = yA - 152

-- 平砍子项：主手 / 副手 / 远程（只在选中「平砍」时出现）
local function subSel(n)
  -- 没装备的那一项不可点
  local sl0 = (n == 1 and 16) or (n == 2 and 17) or 18
  if not (U.WpnActive and U.WpnActive(sl0)) then return end
  U.swingSub = n
  if U.resRefresh then pcall(U.resRefresh) end
end
local bS1 = mkBtn("主手", 14, y - 6, 62, 30, function() subSel(1) end)
local bS2 = mkBtn("副手", 80, y - 6, 62, 30, function() subSel(2) end)
local bS3 = mkBtn("远程", 146, y - 6, 62, 30, function() subSel(3) end)
U.resSub = { b1 = bS1, b2 = bS2, b3 = bS3 }
y = y - 44

local function resRefresh()
  if U.resResetArm and (U.now or 0) > (U.resResetUntil or 0) then
    U.resResetArm = nil
    bRReset.lbl:SetText(L("重置位置"))
  end
  chipRefresh()
  local m = modSel()
  local k0, on0 = curKey()
  setToggle(bOn, "启", DB[on0] ~= false)
  setToggle(bRBg, "背景", DB.resBg, "显", "隐")
  setToggle(bRCb, "仅战斗", DB.resCombatOnly)
  vScale:SetText(tostring(DB.resScale))
  vHeight:SetText(tostring((DB.resH and DB.resH[k0]) or 12))
  local subOn = (m.k == "swing")
  if U.resSub then
    local subs = { U.resSub.b1, U.resSub.b2, U.resSub.b3 }
    local i4
    for i4 = 1, 3 do
      local b = subs[i4]
      if b then
        if subOn and curTab == 2 and p:IsShown() then b:Show() else b:Hide() end
        local sl0 = (i4 == 1 and 16) or (i4 == 2 and 17) or 18
        local equipped = (U.WpnActive and U.WpnActive(sl0)) and true or false
        if not equipped then
          b:SetBackdropColor(0.09, 0.09, 0.08, 0.9)
          b:SetBackdropBorderColor(0.22, 0.21, 0.2, 1)
          if b.lbl and b.lbl.SetTextColor then b.lbl:SetTextColor(0.45, 0.44, 0.42) end
        elseif (U.swingSub or 1) == i4 then
          b:SetBackdropColor(0.55, 0.44, 0.18, 1)
          b:SetBackdropBorderColor(1, 0.86, 0.35, 1)
          if b.lbl and b.lbl.SetTextColor then b.lbl:SetTextColor(1, 1, 1) end
        else
          b:SetBackdropColor(0.14, 0.13, 0.12, 0.95)
          b:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
          if b.lbl and b.lbl.SetTextColor then b.lbl:SetTextColor(1, 1, 1) end
        end
      end
    end
  end
  vWidth:SetText(tostring(DB.resWidth) .. " px")
  vAlpha:SetText(tostring(DB.resAlpha))
  if DB.resTxt[k0] then
    bTxt:SetBackdropColor(0.55, 0.44, 0.18, 1)
    bTxt:SetBackdropBorderColor(1, 0.86, 0.35, 1)
  else
    bTxt:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
    bTxt:SetBackdropBorderColor(0.4, 0.37, 0.33, 0.95)
  end
end
U.resRefresh = resRefresh
widgets[#widgets + 1] = resRefresh

chipRefresh()
return -y + 54
end)()


-- ===== 第 3 页:施法条 =====
-- 整页包在一个函数里，避免主块再吃 200 个 local 的名额
local PAGE4_H = (function()
curTab = 3
local y = TOP

section("施法条", y); y = y - SGAP

local castSel = 1
local castGroups = { {}, {} }
local bCastSelf, bCastTgt, bRev

local function castTabRefresh()
  local k, g
  local onPage = p:IsShown() and curTab == 3
  for g = 1, 2 do
    local show = onPage and (castSel == g)
    for k = 1, #castGroups[g] do
      local o = castGroups[g][k]
      if o then
        if show then o:Show() else o:Hide() end
      end
    end
  end
  local sel = { bCastSelf, bCastTgt }
  for k = 1, 2 do
    local bt = sel[k]
    if bt then
      if k == castSel then
        bt:SetBackdropColor(0.55, 0.44, 0.18, 1)
        bt:SetBackdropBorderColor(1, 0.86, 0.35, 1)
      else
        bt:SetBackdropColor(0.14, 0.13, 0.12, 0.95)
        bt:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
      end
    end
  end
end
U.castTabRefresh = castTabRefresh

-- 第一行：自己 / 目标 选择 + 预览（两条一起预览）
bCastSelf = mkBtn("自己施法条", 14, y - 8, 104, 30, function()
  castSel = 1
  castTabRefresh()
  syn()
end)
bCastTgt = mkBtn("目标施法条", 122, y - 8, 104, 30, function()
  castSel = 2
  castTabRefresh()
  syn()
end)
local bPrev = mkBtn("预览", 230, y - 8, 80, 30, function()
  local on = not (U.previewSelf and U.previewTarget)
  U.previewSelf = on
  U.previewTarget = on
  U.UpdateCasts()
  syn()
end)
widgets[#widgets + 1] = function()
  setToggle(bPrev, "预览", U.previewSelf and U.previewTarget, "中", "")
end
y = y - ROW

local yRows = y

do
  local n0 = #pages[curTab]
  stepper(y, "宽度", "castW", 120, 520, 20, " px"); y = y - ROW
  stepper(y, "高度", "castH", 10, 40, 2, " px"); y = y - ROW
  local i
  for i = n0 + 1, #pages[curTab] do castGroups[1][#castGroups[1] + 1] = pages[curTab][i] end
end

y = yRows

do
  local n0 = #pages[curTab]
  stepper(y, "目标宽度", "castTW", 120, 520, 20, " px"); y = y - ROW
  stepper(y, "目标高度", "castTH", 10, 40, 2, " px"); y = y - ROW
  local i
  for i = n0 + 1, #pages[curTab] do castGroups[2][#castGroups[2] + 1] = pages[curTab][i] end
end

-- 底行：重置位置 / 锁定 / 反转（反转跟当前选择）
local bCastReset
bCastReset = mkBtn("重置位置", 14, y - 8, 104, 30, function()
  if not U.castResetArm or (U.now or 0) > (U.castResetUntil or 0) then
    U.castResetArm = true
    U.castResetUntil = (U.now or 0) + 3
    bCastReset.lbl:SetText("|cffffcc55" .. L("再次确认") .. "|r")
    return
  end
  U.castResetArm = nil
  bCastReset.lbl:SetText(L("重置位置"))
  U.ResetAnchors({ castSelfAnchor = true, castTargetAnchor = true })
  syn()
end)
U.bCastReset = bCastReset
bRev = mkBtn("反转", 122, y - 8, 80, 30, function()
  if castSel == 1 then
    DB.castReverse = not DB.castReverse
  else
    DB.castTReverse = not DB.castTReverse
  end
  touch()
end)
widgets[#widgets + 1] = function()
  setToggle(bRev, (castSel == 1) and "反转" or "目标反转",
            (castSel == 1) and DB.castReverse or DB.castTReverse)
end
y = y - ROW - 6

castTabRefresh()
return -y + 70
end)()

-- 每个模块的“应用”实现，统一由 U.ModSet 调用
U.MODDEF = {
  modBar = function(on)
    if on then
      U.modBarOn = nil
      U.lastSig = nil
      local pnl0 = G("AIbarPanel")
      if pnl0 and type(DB.anchor) == "table" and DB.anchor[1] then
        pnl0:ClearAllPoints()
        pnl0:SetPoint(DB.anchor[1], UIParent, DB.anchor[2], DB.anchor[3], DB.anchor[4])
      end
      if U.Refresh then pcall(U.Refresh, true) end
      if U.ApplyCastAnchors then pcall(U.ApplyCastAnchors) end
      if U.ApplyChatBar then pcall(U.ApplyChatBar) end
      if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
    end
  end,
  modRes = function(on)
    DB.resOn = on
    if U.ApplyRes then pcall(U.ApplyRes) end
  end,
  modCast = function(on)
    DB.castOn = on
    if not on then
      if U.castSelf then pcall(U.castSelf.Hide, U.castSelf) end
      if U.castTarget then pcall(U.castTarget.Hide, U.castTarget) end
    end
    if U.UpdateCasts then pcall(U.UpdateCasts) end
  end,
  modUtil = function(on)
    if U.ApplyUtil then pcall(U.ApplyUtil) end
  end,
  classBar = function(on)
    if U.ApplyClassBar then pcall(U.ApplyClassBar) end
  end,
  targetClass = function(on)
    if U.UpdateTargetClass then pcall(U.UpdateTargetClass) end
  end,
  chatBar = function(on)
    if U.ApplyChatBar then pcall(U.ApplyChatBar) end
    if U.UpdateChatBarVis then pcall(U.UpdateChatBarVis) end
  end,
  markOn = function(on)
    if U.ApplyMarks then pcall(U.ApplyMarks) end
  end,
  cfgBtn = function(on)
    if U.ApplyCfgBtn then pcall(U.ApplyCfgBtn) end
  end,
  sortBtn = function(on)
    if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
  end,
  funcBtn = function(on)
    if type(U_MobileModShow) == "function" then pcall(U_MobileModShow, on) end
  end,
  rlButton = function(on)
    if U.SetRL then pcall(U.SetRL, on) end
  end,
}

-- ===== 第 4 页:模块开关 =====
curTab = 4
y = TOP

section("模块开关", y); y = y - SGAP

U.modBtns = {}
function U.modPaint()
  local i
  for i = 1, #U.modBtns do
    local e = U.modBtns[i]
    if e.b.__disabled then
      e.b:SetBackdropColor(0.12, 0.12, 0.12, 0.95)
      e.b:SetBackdropBorderColor(0.30, 0.30, 0.30, 1)
      if e.b.lbl and e.b.lbl.SetTextColor then e.b.lbl:SetTextColor(0.5, 0.5, 0.5) end
    else
    local pick = U.MOD2TUNE[e.key]
    local seli = DB.tuneSel or 1
    local hit = pick and ((e.key == "modBar" and seli <= 4) or (e.key == "modCast" and (seli == 9 or seli == 10))
      or (e.key == "auxOn" and (seli == 6 or seli == 7)) or seli == pick)
    if U.tuneMode and curTab == 4 and hit then
      e.b:SetBackdropColor(0.55, 0.44, 0.18, 1)
      e.b:SetBackdropBorderColor(1, 0.86, 0.35, 1)
    else
      setToggle(e.b, e.label, DB[e.key] ~= false)
      e.b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
    end
    end
  end
end

U.MOD2TUNE = {
  modBar = 1, modRes = 5, modCast = 9,
  classBar = 12,
  targetClass = 14, chatBar = 15, markOn = 16,
  rlButton = 8, jumpOn = 6, targetOn = 7, auxOn = 6, cfgBtn = 11, sortBtn = 13,
}

local function modBtn(label, key, x, w)
  local b
  b = mkBtn(label, x, y - 8, w, 30, function()
    if b.__disabled then return end
    if U.tuneMode and curTab == 4 and U.tuneSelect and U.MOD2TUNE[key] then
      if key == "auxOn" then
        U.tuneSelect((DB.tuneSel or 6) == 6 and 7 or 6)
        syn()
        return
      elseif key == "modBar" then
        -- 重复点「动作条」在 1–4 条之间轮换
        local cur = DB.tuneSel or 1
        local nxt = 1
        if cur >= 1 and cur <= 4 then nxt = (cur % 4) + 1 end
        U.tuneSelect(nxt)
      elseif key == "modCast" then
        -- 「施法条」在自己条 / 目标条之间来回切
        U.tuneSelect((DB.tuneSel or 1) == 9 and 10 or 9)
      else
        U.tuneSelect(U.MOD2TUNE[key])
      end
      syn()
      return
    end
    -- 统一入口：所有模块都走 U.ModSet，不允许这里各自 Hide/Show
    U.ModSet(key, not U.ModOn(key))
    touch()
  end)
  U.modBtns[#U.modBtns + 1] = { b = b, label = label, key = key }
  return b
end

-- 四列网格，和下面「微调」的四列（14/98/182/266，宽 80）对齐
local MW = 80
local function modCell(label, key, col)
  return modBtn(label, key, 14 + (col - 1) * 84, MW)
end
modCell("动作条", "modBar", 1)
modCell("资源条", "modRes", 2)
modCell("施法条", "modCast", 3)
modCell("职业标", "targetClass", 4)
y = y - ROW
modCell("聊天栏", "chatBar", 1)
modCell("标记栏", "markOn", 2)
modCell("配置按钮", "cfgBtn", 3)
modCell("重载", "rlButton", 4)
y = y - ROW
modCell("辅助", "auxOn", 1)
local bAuxHide
modCell("快捷键", "funcBtn", 2)
modCell("整理", "sortBtn", 3)
modCell("职业栏", "classBar", 4)
widgets[#widgets + 1] = U.modPaint
y = y - ROW

-- 微调：先选组件，再用方向键一点一点挪
U.tuneSecFont = section("编辑", y); y = y - SGAP

U.NUDGE = {
  { "第1条", "AIbarPanel", "anchor" },
  { "第2条", "AIbarExtra2", "bar2Anchor" },
  { "第3条", "AIbarExtra3", "bar3Anchor" },
  { "第4条", "AIbarExtra4", "bar4Anchor" },
  { "资源条", "AIbarRes", "resAnchor" },
  { "跳跃", "AIbarUtiljump", "jumpAnchor" },
  { "目标", "AIbarUtiltarget", "targetAnchor" },
  { "重载", "AIbarRL", "rlAnchor" },
  { "自己条", "AIbarCastSelf", "castSelfAnchor" },
  { "目标条", "AIbarCastTarget", "castTargetAnchor" },
  { "配置", "AiBarCfgBtn", "cfgAnchor" },
  { "职业栏", "AIbarClass", "classAnchor" },
  { "整理", "AIbarBagSortBtn", "bagSortAnchor" },
}


function U.DoNudge(dx, dy)
  local t = U.NUDGE[DB.nudgeSel or 1]
  if not t then return end
  local fr = getglobal(t[2])
  if not fr then return end
  local L, B = fr:GetLeft(), fr:GetBottom()
  if not L or not B then
    -- 组件隐藏（例如跟随背包时整理按钮收起）时坐标拿不到：按存档锚点算
    local a = DB[t[3]]
    if type(a) == "table" and type(a[3]) == "number" and type(a[4]) == "number" then
      if a[1] == "BOTTOMLEFT" or a[1] == "BOTTOMRIGHT" then
        L, B = a[3], a[4]
      elseif a[1] == "CENTER" then
        L = a[3] - (fr:GetWidth() or 0) / 2
        B = a[4] - (fr:GetHeight() or 0) / 2
      end
    end
  end
  if not L or not B then return end
  L, B = L + dx, B + dy
  DB[t[3]] = { "BOTTOMLEFT", "BOTTOMLEFT", L, B }
  fr:ClearAllPoints()
  fr:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", L, B)
  U.Geo = true
end

;(function()
-- 组件（U.NUDGE）以外再加三个：职业标 / 聊天按钮 / 标记，走 U.MicroNudge
local COMP = #U.NUDGE
local MICRO = { { "tc", "职业标" }, { "chat", "聊天按钮" }, { "mark", "标记" } }
local TOTAL = COMP + #MICRO
local JUMP, TARGET = 6, 7   -- 「跳跃」「目标」也能在这里调大小
-- 「职业栏」的编辑序号（按名字取，避免以后插一项就错位）
local CLASSSEL
do
  local ci
  for ci = 1, #U.NUDGE do
    if U.NUDGE[ci][1] == "职业栏" then CLASSSEL = ci end
  end
end

local function sel()
  local i = DB.tuneSel or 1
  if i < 1 or i > TOTAL then i = 1 end
  return i
end
local function isMicro(i) return i > COMP end
local function nameOf(i)
  if i > COMP then return MICRO[i - COMP][2] end
  return U.NUDGE[i][1]
end
local function applySel(i)
  DB.tuneSel = i
  if i > COMP then U.micro = MICRO[i - COMP][1] else DB.nudgeSel = i end
end
local function frameOf(i)
  if i > COMP then
    local key = MICRO[i - COMP][1]
    if key == "tc" then
      -- 职业标是挂在目标头像上的小徽标，没目标时还没建出来：
      -- 退一步用目标框本体，至少能先选中它
      local fr = getglobal("AIbarTargetClass")
      if fr and fr:IsShown() then return fr end
      return getglobal("TargetFrame")
    end
    if key == "chat" then return getglobal("AIbarChatBar") end
    return getglobal("AIbarMarks")
  end
  return getglobal(U.NUDGE[i][2])
end

U.tuneMode = false

local sizeBtns = {}
local bFollow, bSortCfg
local tuneExtras = {}
local tags = {}
local ctr, valTxt, modeBtn, banner, bannerB, bannerC, bannerBar
local catch = {}

-- 缩放：职业标 / 聊天 / 标记 各走各的字段，按钮只在选中它们时出现
local function scaleStep(plus)
  local i = sel()
  local d = plus and 0.1 or -0.1
  if i == JUMP or i == TARGET then
    local key = (i == JUMP) and "jumpScale" or "targetScale"
    DB[key] = math.max(0.6, math.min(2.4, math.floor(((DB[key] or 1) + d) * 10 + 0.5) / 10))
    touch()
  elseif i == CLASSSEL then
    DB.classScale = math.max(0.6, math.min(2.4, math.floor(((DB.classScale or 1) + d) * 10 + 0.5) / 10))
    U.classSig = nil
    if U.ApplyClassBar then pcall(U.ApplyClassBar) end
    touch()
  elseif isMicro(i) then
    local key = MICRO[i - COMP][1]
    if key == "mark" then
      DB.markScale = math.min(2.4, math.max(0.6, (DB.markScale or 1) + d))
      if U.ApplyMarks then U.ApplyMarks() end
    elseif key == "chat" then
      DB.chatScale = math.min(2.2, math.max(0.6, (DB.chatScale or 1) + d))
      U.ApplyChatBar()
    else
      -- 以默认 26 为基准：往下 2 级、往上 5 级（每级 2px）
      local base = 26
      DB.tcSize = math.min(base + 10, math.max(base - 4, (DB.tcSize or base) + (plus and 2 or -2)))
      U.UpdateTargetClass()
    end
    touch()
  end
end
local function microShow()
  local t = U.MicroTarget()
  if t == "mark" then
    DB.markOn = not (DB.markOn ~= false)
    if U.ApplyMarks then U.ApplyMarks() end
  elseif t == "chat" then
    DB.chatBar = not (DB.chatBar ~= false)
  else
    DB.targetClass = not DB.targetClass
    U.UpdateTargetClass()
  end
  touch()
end

-- 点屏幕上的组件来选中：每个对象盖一个透明按钮，只在微调模式里出现
local function ensureCatch()
  if catch[1] then return end
  local i
  for i = 1, TOTAL do
    local idx = i
    local c = CreateFrame("Button", "AIbarTuneCatch" .. i, UIParent)
    if c.SetFrameStrata then c:SetFrameStrata("HIGH") end
    c:SetBackdrop({
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 16, edgeSize = 10,
      insets = { left = 2, right = 2, top = 2, bottom = 2 },
    })
    c:SetBackdropBorderColor(1, 0.86, 0.25, 0.9)
    if c.SetFrameLevel then c:SetFrameLevel(200 + i) end
    c:SetScript("OnClick", function()
      applySel(idx)
      syn()
    end)
    catch[i] = c

    -- 每个对象一个小名牌
    local t = CreateFrame("Frame", "AIbarTuneName" .. i, UIParent)
    if t.SetFrameStrata then t:SetFrameStrata("TOOLTIP") end
    if t.SetFrameLevel then t:SetFrameLevel(400 + i) end
    t:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      tile = true, tileSize = 16,
      insets = { left = 4, right = 4, top = 2, bottom = 2 },
    })
    t.txt = t:CreateFontString(nil, "OVERLAY")
    t.txt:SetPoint("CENTER", t, "CENTER", 0, 0)
    t:Hide()
    tags[i] = t
  end
end

local catchOn = false
local function placeCatch()
  local on = U.tuneMode and p:IsShown() and curTab == 4
  -- 没开过微调模式就不建；已经全收起时也不再空转 15 次
  if not catch[1] then
    if not on then catchOn = false; return end
    ensureCatch()
  end
  if not on and not catchOn then return end
  catchOn = on
  local i
  for i = 1, TOTAL do
    local c = catch[i]
    local l, b, w, h
    if on then
      local fr0 = frameOf(i)
      l, b, w, h = U.TuneRect(fr0)
      -- 隐藏或尺寸异常（1px）时按存档锚点算，否则会出现小点/错位框
      if (not l) or (w and w < 24) or (h and h < 14) then
        local l2, b2, w2, h2 = U.TuneRectByAnchor(fr0, U.NUDGE[i] and U.NUDGE[i][3])
        if l2 then l, b, w, h = l2, b2, w2, h2 end
      end
    end
    if l then
      -- 稍微放大热区，20 多像素的小徽标也点得到；
      -- 施法条是细长条，热区只放大 1px，否则框比条子高一大截
      local pad = 4
      local nm0 = U.NUDGE[i] and U.NUDGE[i][1]
      if nm0 == "自己条" or nm0 == "目标条" then pad = 1 end
      c:ClearAllPoints()
      c:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", l - pad, b - pad)
      c:SetWidth(w + pad * 2)
      c:SetHeight(h + pad * 2)
      c:Show()
      -- 已选中的组件放行鼠标，能直接拖动它本身（不必再拖别的映射框）
      if i == (DB.tuneSel or 1) then
        if c.EnableMouse then pcall(c.EnableMouse, c, false) end
      else
        if c.EnableMouse then pcall(c.EnableMouse, c, true) end
      end
    else
      c:Hide()
    end

    local tag = tags[i]
    if tag then
      if l then
        local sel = (i == (DB.tuneSel or 1))

        -- 职业标是个小徽标；没有徽标时会退回整块目标框，
        -- 名牌不能按目标框大小算，按名义尺寸 26 缩在右上角
        local tl, tb, tw, th = l, b, w, h
        if i == COMP + 1 then
          local bd = getglobal("AIbarTargetClass")
          if not (bd and bd:IsShown()) then
            local sz = 26
            tl = l + w - sz
            tb = b + h - sz
            tw, th = sz, sz
          end
        end
        if tw < 64 then
          local cx = tl + tw / 2
          tl = cx - 32
          tw = 64
        end
        if th < 22 then
          local cy = tb + th / 2
          tb = cy - 11
          th = 22
        end
        local vert = th > tw * 1.4

        -- 先按 UTF-8 拆字，字号要保证整串塞得进框体
        local txt = L(nameOf(i))
        local chars, k = {}, 1
        local n = #txt
        while k <= n do
          local c = string.byte(txt, k)
          local step = 1
          if c >= 240 then step = 4 elseif c >= 224 then step = 3 elseif c >= 192 then step = 2 end
          chars[#chars + 1] = string.sub(txt, k, k + step - 1)
          k = k + step
        end
        -- 职业标 / 跳跃 / 目标 这些都只显示一个字，字号能放大
        if (i == COMP + 1 or i == JUMP or i == TARGET) and #chars > 1 then
          local ch = (i == COMP + 1) and chars[#chars] or chars[1]
          chars = { ch }
          txt = ch
        end
        local cnt = #chars
        if cnt < 1 then cnt = 1 end

        -- 基础字号跟框体走，再按“整串要放得下”收紧
        local base = vert and (tw * 0.62) or (th * 0.60)
        local fs = math.min(48, math.max(10, base))
        if sel then fs = fs + 3 end
        if vert then
          fs = math.min(fs, (th - 6) / cnt, tw - 4)
        else
          fs = math.min(fs, (tw - 6) / cnt, th - 4)
        end
        fs = math.max(8, math.floor(fs + 0.5))

        local bf = GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()
        if bf then tag.txt:SetFont(bf, fs, "OUTLINE") end
        tag.txt:SetText(vert and table.concat(chars, "\n") or txt)

        if sel then
          tag.txt:SetTextColor(1, 0.86, 0.25)
          tag:SetBackdropColor(0.03, 0.03, 0.04, 0.72)
        else
          tag.txt:SetTextColor(1, 0.95, 0.80)
          tag:SetBackdropColor(0.03, 0.03, 0.04, 0.42)
        end

        local tf2 = frameOf(i)
        if tf2 and tf2.GetFrameStrata and tag.SetFrameStrata then
          pcall(tag.SetFrameStrata, tag, tf2:GetFrameStrata())
          pcall(tag.SetFrameLevel, tag, tf2:GetFrameLevel())
        end
        tag:ClearAllPoints()
        tag:SetPoint("CENTER", UIParent, "BOTTOMLEFT", tl + tw / 2, tb + th / 2)
        if vert then
          tag:SetWidth(math.min(tw, fs + 10))
          tag:SetHeight(math.min(th, cnt * (fs + 2) + 6))
        else
          tag:SetWidth(math.min(tw, math.max(24, (tag.txt:GetStringWidth() or (fs * cnt)) + 8)))
          tag:SetHeight(math.min(th, fs + 8))
        end
        tag:Show()
      else
        tag:Hide()
      end
    end
  end
end

local function refresh()
  local i = sel()
  applySel(i)
  if U.tuneMode then ensureCatch() end
  if ctr then ctr:SetText("|cffffe08a" .. L(nameOf(i)) .. "|r") end
  local micro = isMicro(i)
  local isSort = (i == #U.NUDGE)
  local k
  local onPage = U.tuneMode and p:IsShown() and curTab == 4
  for k = 1, #sizeBtns do
    -- 职业标/聊天/标记多一个「显示」；跳/目只调大小
    local canSize = micro or i == JUMP or i == TARGET or i == CLASSSEL
    local show = onPage and canSize and not isSort and (k <= 2 or micro)
    if show then sizeBtns[k]:Show() else sizeBtns[k]:Hide() end
  end
  local active = U.tuneMode and p:IsShown() and curTab == 4
  if U.tuneMode and i == #U.NUDGE and U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
  if bAuxHide then
    if U.tuneMode and (i == JUMP or i == TARGET) then
      local sk = (i == TARGET) and "targetOn" or "jumpOn"
      bAuxHide.lbl:SetText(L(DB[sk] == false and "显示" or "隐藏"))
      bAuxHide:Show()
    else
      bAuxHide:Hide()
    end
  end
  local curFr = frameOf(i)
  local k2
  for k2 = 1, #tuneExtras do
    local o = tuneExtras[k2]
    if o == bFollow or o == bSortCfg then
      if active and isSort then o:Show() else o:Hide() end
    elseif o and o ~= sizeBtns[1] and o ~= sizeBtns[2] and o ~= sizeBtns[3] then
      if active then o:Show() else o:Hide() end
    end
  end
  if active and isSort then
    if DB.bagSortFollow then
      bFollow:SetBackdropColor(0.30, 0.25, 0.10, 0.95)
      bFollow:SetBackdropBorderColor(0.85, 0.7, 0.3, 1)
    else
      bFollow:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
      bFollow:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
    end
  end
  if U.page4H and curTab == 4 and p.SetHeight then
    p:SetHeight(active and U.page4H or U.page4Compact)
  end
  if active then U.TuneHighlight(curFr, i) else U.TuneHide() end
  if banner and bannerBar then
    if active then
      banner:SetText(L("编辑模式"))
      bannerB:SetText(L("点屏幕上的组件选中"))
      bannerC:SetText(L("当前：") .. L(nameOf(i)))
      bannerBar:Show()
    else
      bannerBar:Hide()
    end
  end
  placeCatch()
  if valTxt then
    if i == JUMP or i == TARGET then
      valTxt:SetText(L(nameOf(i)) .. "  " .. L("大小") .. " " .. string.format("%.1f", DB[(i == JUMP) and "jumpScale" or "targetScale"] or 1))
    elseif i == CLASSSEL then
      valTxt:SetText(L(nameOf(i)) .. "  " .. L("大小") .. " " .. string.format("%.1f", DB.classScale or 1))
    elseif not micro then
      valTxt:SetText(L("方向键每次移动") .. " " .. tostring(U.tuneStep or 5) .. " px")
    else
      local key = MICRO[i - COMP][1]
      local tx, ty
      if key == "tc" then tx, ty = DB.tcX or 0, DB.tcY or 0
      elseif key == "chat" then tx, ty = DB.chatX or 0, DB.chatY or 0
      else tx, ty = DB.markOffX or 0, DB.markOffY or 0 end
      valTxt:SetText("X " .. tostring(tx) .. "    Y " .. tostring(ty))
    end
  end
end
U.tuneRefresh = refresh

-- 供面板里的模块键调用：选中某个对象
function U.tuneSelect(idx)
  if not idx then return end
  applySel(idx)
  if U.modPaint then pcall(U.modPaint) end
  if U.tuneRefresh then pcall(U.tuneRefresh) end
end

local function step(dx, dy)
  local i = sel()
  local d = U.tuneStep or 5
  if isMicro(i) then U.MicroNudge(dx * d, dy * d) else U.DoNudge(dx * d, dy * d) end
  U.Geo = true
  touch()
  refresh()
end

-- 解锁移动（原「动作条」页）+ 微调模式
local bMove = mkBtn("解锁移动", 14, y - 8, 104, 30, function()
  local on = not DB.move
  U.moveArmed = on and true or false
  U.SetMovable(on)
  -- 解锁移动统一控制资源条 / 施法条能不能拖
  if U.ApplyRes then pcall(U.ApplyRes) end
  if U.UpdateCasts then pcall(U.UpdateCasts) end
  touch()
end)
widgets[#widgets + 1] = function()
  setToggle(bMove, "解锁移动", DB.move)
end
modeBtn = mkBtn("编辑模式", 122, y - 8, 104, 30, function()
  U.tuneMode = not U.tuneMode
  if U.tuneMode then
    -- 首次打开时组件可能还没套用布局/还没显示，先整体应用一次再摆框，
    -- 否则会按上一次的（或 1px 的）尺寸画框，看起来像小点/错位
    if U.ApplyRes then pcall(U.ApplyRes) end
    if U.ApplyCastAnchors then pcall(U.ApplyCastAnchors) end
    if U.ApplyUtil then pcall(U.ApplyUtil) end
    if U.ApplyMarks then pcall(U.ApplyMarks) end
    if U.ApplyChatBar then pcall(U.ApplyChatBar) end
    if U.UpdateCasts then pcall(U.UpdateCasts) end
    if U.tuneRefresh then pcall(U.tuneRefresh) end
    U.tuneRedo = (U.now or 0) + 0.3   -- 下一拍再摆一次，等客户端把框体尺寸给出来
  end
  syn()     -- 让按钮边框跟着亮/灭，别一直绿
end)
local bModReset
bModReset = mkBtn("重置位置", 230, y - 8, 104, 30, function()
  if not U.modResetArm or (U.now or 0) > (U.modResetUntil or 0) then
    U.modResetArm = true
    U.modResetUntil = (U.now or 0) + 3
    bModReset.lbl:SetText("|cffffcc55" .. U.L("再次确认") .. "|r")
    return
  end
  U.modResetArm = nil
  bModReset.lbl:SetText(U.L("重置位置"))
  U.ResetAnchors({
    jumpAnchor = true, targetAnchor = true, rlAnchor = true, classAnchor = true,
    markAnchor = true, chatAnchor = true, cfgAnchor = true, bagSortAnchor = true,
    markOffX = true, markOffY = true, chatX = true, chatY = true, tcX = true, tcY = true,
  })
  syn()
end)
U.bModReset = bModReset
widgets[#widgets + 1] = function()
  setToggle(modeBtn, "编辑模式", U.tuneMode)
end
y = y - ROW

-- 屏幕上方中间的大字提示（微调模式开着时显示）
-- 面板本身占着屏幕中间，压到正中会盖住十字格，所以放在顶部中间的空白带
bannerBar = CreateFrame("Frame", "AIbarTuneBannerBar", UIParent)
-- 层级放低：微调提示只在面板下面显示，不能盖住配置面板
if bannerBar.SetFrameStrata then bannerBar:SetFrameStrata("MEDIUM") end
if bannerBar.SetFrameLevel then bannerBar:SetFrameLevel(30) end
bannerBar:SetWidth(900)
bannerBar:SetHeight(156)
bannerBar:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
bannerBar:Hide()
-- 三行各建一个 FontString，锚点都居中，保证每行都居中
banner = bannerBar:CreateFontString(nil, "OVERLAY")
banner:SetPoint("CENTER", bannerBar, "CENTER", 0, 46)
bannerB = bannerBar:CreateFontString(nil, "OVERLAY")
bannerB:SetPoint("CENTER", bannerBar, "CENTER", 0, 0)
bannerC = bannerBar:CreateFontString(nil, "OVERLAY")
bannerC:SetPoint("CENTER", bannerBar, "CENTER", 0, -46)
do
  local bf = GameFontNormal and GameFontNormal.GetFont and GameFontNormal:GetFont()
  local bs = { banner, bannerB, bannerC }
  local k
  for k = 1, 3 do
    local t = bs[k]
    if bf and t.SetFont then t:SetFont(bf, 40, "OUTLINE") end
    t:SetTextColor(1, 0.86, 0.25, 0.55)
    t:SetText("")
  end
end
U.tuneBanner = bannerBar



-- 十字格 3×3：四角是步进（5/10/20/40），四边是方向键，中间显示当前对象
U.tuneStep = U.tuneStep or 5
local STEPS = { 5, 10, 20, 40 }
local stepBtns = {}
local function stepCell(x, yy, val)
  local b = mkBtn(tostring(val), x, yy, 74, 30, function()
    U.tuneStep = val
    syn()
  end)
  tuneExtras[#tuneExtras + 1] = b
  stepBtns[#stepBtns + 1] = { v = val, b = b }
end

local y0 = y

stepCell(57, y0 - 23, 5)
tuneExtras[#tuneExtras + 1] = mkBtn("↑", 143, y0 - 38, 74, 30, function() step(0, 1) end)
stepCell(229, y0 - 23, 10)

tuneExtras[#tuneExtras + 1] = mkBtn("←", 65, y0 - 68, 74, 30, function() step(-1, 0) end)
ctr = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
ctr:SetPoint("TOPLEFT", p, "TOPLEFT", 143, y0 - 68)
ctr:SetWidth(74); ctr:SetHeight(30)
if ctr.SetJustifyH then ctr:SetJustifyH("CENTER") end
if ctr.SetJustifyV then ctr:SetJustifyV("MIDDLE") end
reg(ctr)
tuneExtras[#tuneExtras + 1] = ctr
tuneExtras[#tuneExtras + 1] = mkBtn("→", 221, y0 - 68, 74, 30, function() step(1, 0) end)

stepCell(57, y0 - 113, 20)
tuneExtras[#tuneExtras + 1] = mkBtn("↓", 143, y0 - 98, 74, 30, function() step(0, -1) end)
stepCell(229, y0 - 113, 40)

y = y0 - 145

widgets[#widgets + 1] = function()
  local k
  for k = 1, #stepBtns do
    local e = stepBtns[k]
    if e.v == (U.tuneStep or 5) then
      e.b:SetBackdropColor(0.55, 0.44, 0.18, 1)
      e.b:SetBackdropBorderColor(1, 0.86, 0.35, 1)
    else
      e.b:SetBackdropColor(0.16, 0.15, 0.14, 0.95)
      e.b:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
    end
  end
end

valTxt = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
valTxt:SetPoint("LEFT", U.tuneSecFont or p, "LEFT", 120, 0)
reg(valTxt)
tuneExtras[#tuneExtras + 1] = valTxt
y = y - 10

-- 只有职业标/聊天/标记、跳/目用得到，选其它组件时隐藏
sizeBtns[1] = mkBtn("缩小", 14, y - 8, 80, 30, function() scaleStep(false); refresh() end)
sizeBtns[2] = mkBtn("放大", 98, y - 8, 80, 30, function() scaleStep(true); refresh() end)
sizeBtns[3] = mkBtn("显示", 182, y - 8, 80, 30, function() microShow(); refresh() end)
bAuxHide = mkBtn("隐藏", 182, y - 8, 80, 30, function()
  local si = DB.tuneSel or 6
  local key = (si == 8) and "targetOn" or "jumpOn"
  DB[key] = (DB[key] == false) and true or false
  U.Geo = true
  if U.ApplyModules then pcall(U.ApplyModules) end
  refresh()
end)
bAuxHide:Hide()
U.bAuxHide = bAuxHide
bFollow = mkBtn("跟随背包", 14, y - 8, 80, 30, function()
  DB.bagSortFollow = not DB.bagSortFollow
  if U.ApplyBagSortBtn then pcall(U.ApplyBagSortBtn) end
  if U.SaveSoon then pcall(U.SaveSoon) end
  if U.Flush then pcall(U.Flush, true) end
  refresh()
end)
bSortCfg = mkBtn("整理设置", 98, y - 8, 80, 30, function()
  local cf = U.bagSortCfg
  if cf and cf:IsShown() then cf:Hide(); return end
  if U.OpenBagSortCfg then pcall(U.OpenBagSortCfg) end
end)
tuneExtras[#tuneExtras + 1] = bFollow
tuneExtras[#tuneExtras + 1] = bSortCfg
tuneExtras[#tuneExtras + 1] = sizeBtns[1]
tuneExtras[#tuneExtras + 1] = sizeBtns[2]
tuneExtras[#tuneExtras + 1] = sizeBtns[3]
y = y - ROW

widgets[#widgets + 1] = refresh
refresh()
end)()



local PAGE5_H = -y + 70
U.page4H = PAGE5_H
U.page4Compact = PAGE5_H - 162   -- 关掉微调模式时少掉十字格/数值/缩放键

-- ===== 第 5 页:说明 =====
U.page6H = (function()
  curTab = 5
  local HS_ZH = {
    "【模块页 · 模块开关】",
    "点一下切换开关，绿边=开。",
    "配置按钮：关掉后仍可用 /ab 打开面板。",
    "解锁移动：各组件出现「拖动」，直接拖。",
    "编辑模式：点屏幕上组件选中，",
    "重复点「动作条」在第1~4条之间切换，其他类似",
    "重置位置：二次确认，恢复默认位置。",
    "快捷键60 秒无操作自动关闭。命令 /mm。",
    "",
    "",
    "【目标按钮】",
    "点击：在可攻击目标间切换。",
    "近战优先近的、面向放宽；",
    "远程优先有距离的、避开贴脸。",
    "超出距离不选：近战约 11 码，远程约 28 码。",
    "目标死亡/友善/没有目标：点一下重选。",
    "长按 0.5 秒锁定：文字变「锁」、边框变红，屏幕中间提示「目标已锁定」/「已解锁」（只有自己按才弹）；",
    "再长按一次或目标死亡即解除。",
    "",
    "【背包整理】",
    "开背包点「整理」，3 秒内再点一次确认。",
    "跟随背包：只在背包打开时显示。",
    "整理设置：选背包/起点/是否二次确认。",
    "",
    "【常用命令】",
    "/ab 打开面板　/abc help 全部命令",
    "/abc move 移动模式　/abc lock 技能锁定",
    "/abc sort 整理　/abc bags 背包开关",
    "/abc lang zh|en|auto 语言　/abc rt 恢复默认",
    "",
    "【常见问题】",
    "动作条不见：模块页看「动作条」是否关了。",
    "切不到怪：超距离/不在面向/已锁定。",
    "整理按钮位置不对：编辑模式选中「整理」再拖。",
  }
  local HS_EN = {
    "[Modules - switches]",
    "Tap to toggle; green border = on.",
    "Config: off still opens the panel by /ab.",
    "Unlock move: drag handles appear, drag directly.",
    "Edit mode: tap a component to select it,",
    "Tap Bar again to cycle bars 1-4, others similar.",
    "Reset: confirm twice, restores default pos.",
    "Hotkey auto-off after 60s. Command /mm.",
    "",
    "",
    "[Target button]",
    "Tap: cycles attackable targets.",
    "Melee: prefer close, wider facing cone.",
    "Ranged: prefer some distance, avoid hugging.",
    "Out of range skipped (melee 11yd, ranged 28yd).",
    "Dead / friendly / no target: tap to re-target.",
    "Hold 0.5s to lock: label Lock, red border;",
    "hold again or target dies to unlock.",
    "",
    "[Bag sort]",
    "Open bag, tap Sort, tap again within 3s.",
    "Follow bag: only show while bag is open.",
    "Sort settings: bags / start bag / confirm.",
    "",
    "[Commands]",
    "/ab config   /abc help all commands",
    "/abc move   /abc lock   /abc sort",
    "/abc bags   /abc lang zh|en|auto   /abc rt",
    "",
    "[FAQ]",
    "No action bar: check Bar switch on Modules page.",
    "Cannot target: out of range / not facing / locked.",
    "Sort button misplaced: Edit mode, select Sort, drag.",
  }
  -- 字号取按钮字体小一号，行高按字号算；面板高度固定，行数由高度反推
  local fn, fsz = nil, 12
  if GameFontNormal and GameFontNormal.GetFont then
    local ok, a, b = pcall(GameFontNormal.GetFont, GameFontNormal)
    if ok then fn, fsz = a, b end
  end
  local FSZ = (tonumber(fsz) or 12) - 1
  local LH = FSZ + 5
  local PANEL_H = 420
  local TEXT_H = PANEL_H - 210
  local PER = math.max(6, math.floor(TEXT_H / LH))
  local page = 1

  local function list()
    if U.CurLang() == "zh" then return HS_ZH end
    return HS_EN
  end

  local y = TOP
  section("说明", y); y = y - SGAP


  local tf = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  tf:SetPoint("TOPLEFT", p, "TOPLEFT", PADX, y - 4)
  tf:SetWidth(322)
  tf:SetHeight(TEXT_H)
  if fn then pcall(tf.SetFont, tf, fn, FSZ, "OUTLINE") end
  if tf.SetJustifyH then tf:SetJustifyH("LEFT") end
  if tf.SetJustifyV then tf:SetJustifyV("TOP") end
  reg(tf)

  local pager = p:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  pager:SetPoint("TOPLEFT", p, "TOPLEFT", PADX + 240, y - 4 - PER * LH - 16)
  reg(pager)

  local function paint()
    local cur = list()
    local total = math.max(1, math.ceil(#cur / PER))
    if page > total then page = total end
    local from = (page - 1) * PER + 1
    local lines = {}
    local i
    for i = from, from + PER - 1 do
      if cur[i] then lines[#lines + 1] = cur[i] end
    end
    tf:SetText(table.concat(lines, "\n"))
    if pager.SetText then pager:SetText(page .. "/" .. total) end
  end

  local pb = mkBtn("上一页", 14, y - 4 - PER * LH - 10, 80, 30, function()
    page = math.max(1, page - 1)
    paint()
  end)
  local nb = mkBtn("下一页", 98, y - 4 - PER * LH - 10, 80, 30, function()
    page = math.min(math.max(1, math.ceil(#list() / PER)), page + 1)
    paint()
  end)
  pb:ClearAllPoints()
  pb:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 14, 58)
  nb:ClearAllPoints()
  nb:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 98, 58)
  pager:ClearAllPoints()
  pager:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 254, 68)
  paint()
  U.regI18n(function()
    if pb and pb.lbl then pb.lbl:SetText(U.L("上一页")) end
    if nb and nb.lbl then nb.lbl:SetText(U.L("下一页")) end
    page = 1
    paint()
  end)
  return PANEL_H
end)()

-- ===== 选项卡(无关闭按钮) =====
local TABS = { "动作条", "资源条", "施法条", "模块", "说明" }
local TAB_H = { PAGE1_H, PAGE2_H, PAGE4_H, PAGE5_H, U.page6H }

local function switchTab(i)
  -- 预览不随切页关闭，只能手动关
  curTab = i
  if p.SetHeight then p:SetHeight(TAB_H[i] or 560) end
  local n, k
  for n = 1, #TABS do
    local list = pages[n]
    for k = 1, #list do
      local o = list[k]
      if n == i then
        if o.Show then pcall(o.Show, o) end
      else
        if o.Hide then pcall(o.Hide, o) end
      end
    end
  end
  if U.tuneRefresh then pcall(U.tuneRefresh) end
  if U.castTabRefresh then pcall(U.castTabRefresh) end
  if U.resRefresh then pcall(U.resRefresh) end
  if U.ClearResetArms then pcall(U.ClearResetArms) end
  for n = 1, #TABS do
    local tb = tabBtns[n]
    if tb then
      if n == i then tb:SetBackdropColor(0.32, 0.27, 0.15, 0.98)
      else tb:SetBackdropColor(0.14, 0.13, 0.12, 0.95) end
    end
  end
end
U.SwitchTab = switchTab

local ti
for ti = 1, #TABS do
  local b = mkBtn(TABS[ti], 14 + (ti - 1) * 67, -46, 62, 32, function()
    switchTab(ti)
  end, true)
  tabBtns[ti] = b
end

-- 底部按钮
local function doResetLayout()
  -- 重置 = 回到默认布局（和首次安装一致）：动作条 1 底部居中、2/3/4 右侧竖排、小按钮排中线
  DB.castSelfAnchor = nil
  DB.castTargetAnchor = nil
  U.ApplyDefaultLayout()
  U.Geo = true
  U.cfgOffX, U.cfgOffY, U.cfgPlaced, DB.cfgAnchor = nil, nil, nil, nil
  U.ApplyCfgBtn()
  U.ApplyUtil()
  U.ApplyCastAnchors()   -- 施法条也回到默认位置
  U.Refresh()
  -- 面板大小不属于“布局”，重置时不动它，避免点一次重置尺寸就变一下
  syn()
end

-- 首次安装：清掉所有组件锚点，全部回到默认布局
function U.FirstInstallLayout()
  DB.anchor = nil
  DB.bar2Anchor, DB.bar3Anchor, DB.bar4Anchor = nil, nil, nil
  DB.resAnchor = nil
  DB.castSelfAnchor, DB.castTargetAnchor = nil, nil
  DB.jumpAnchor, DB.targetAnchor = nil, nil
  DB.rlAnchor = nil
  DB.markAnchor = nil
  DB.markOffX, DB.markOffY = 0, 0
  DB.chatX, DB.chatY = 0, 0
  DB.lootAnchor = nil
  DB.cfgAnchor = nil
  DB.classAnchor = nil
  DB.mmPos = nil
  DB.bagSortCfgPos = nil
  DB.chatAnchor = nil
  DB.tcX, DB.tcY = 0, 0
  -- 形状/大小回默认
  DB.bars = nil
  DB.cols, DB.icon, DB.gap = 6, 72, 8
  DB.utilScale = 1
  DB.jumpScale, DB.targetScale, DB.markScale = 1, 1, 1
  DB.castScale, DB.castTScale = 1, 1
  DB.castW, DB.castH = 240, 18
  DB.castTW, DB.castTH = 240, 18
  DB.resScale, DB.resWidth = 1, 200
  DB.cfgScale = math.min(1.4, (DEV_S or 1) * (U.TouchMode and 1.15 or 1.0))
  DB.tcSize = 26
  DB.chatScale = 1
  -- 模块开关全部恢复开启，保证首装后所有组件都显示
  DB.modBar, DB.modCast, DB.modRes = true, true, true
  DB.classBar, DB.classScale, DB.classAnchor = true, 1, nil
  DB.castOn, DB.resOn = true, true
  DB.jumpOn, DB.targetOn, DB.targetClass = true, true, true
  DB.auxOn = true
  DB.chatBar, DB.markOn = true, true
  DB.rlButton, DB.cfgBtn, DB.skin = true, true, false   -- 背景默认关
  DB.chatHide = nil   -- 首次安装：所有聊天频道按钮恢复显示
  if type(applyPanelScale) == "function" then applyPanelScale(DB.cfgScale)
  elseif AIbarConfig then AIbarConfig:SetScale(DB.cfgScale) end
  if U.cfgScaleLabel and U.cfgScaleLabel.SetText then
    U.cfgScaleLabel:SetText(string.format("%.1f", DB.cfgScale or 1))
  end
  U.cfgOffX, U.cfgOffY, U.cfgPlaced, DB.cfgAnchor = nil, nil, nil, nil
  U.ApplyCfgBtn()
  U.ApplyDefaultLayout()
  U.ApplyMarks()
  U.ApplyUtil()
  U.ApplyRL()
  U.ApplyCastAnchors()
  if U.UpdateCasts then pcall(U.UpdateCasts) end
  U.ApplyChatBar()
  U.ApplyLootFrame()
  U.Geo = true
  if U.ForceBarLayout then pcall(U.ForceBarLayout) end
  do
    local i
    for i = 2, 4 do
      local fr = U.extraBars and U.extraBars[i]
      if fr then fr.__anchSig = nil end
    end
  end
  U.Refresh()
  -- 让面板上的开关/数值按钮立刻跟组件状态一致（不然会出现“条显示了但按钮还是关”）
  if type(syn) == "function" then pcall(syn) end
  U.Save(true)
end

U.SyncPanel = syn

-- 切页时把各页“再次确认”状态复位
function U.ClearResetArms()
  local list = {
    { b = U.bRReset, arm = "resResetArm" },
    { b = U.bCastReset, arm = "castResetArm" },
    { b = U.bModReset, arm = "modResetArm" },
  }
  local i
  for i = 1, #list do
    local e = list[i]
    if e.b and e.b.lbl then
      U[e.arm] = nil
      e.b.lbl:SetText(U.L("重置位置"))
    end
  end
end
U.firstArm = 0
local bFirst
bFirst = mkBtn("首次安装", 0, 0, 104, 34, function()
  if not U.firstArm or (U.now or 0) > (U.firstUntil or 0) then
    U.firstArm = true
    U.firstUntil = (U.now or 0) + 3
    bFirst.lbl:SetText("|cffffcc55" .. U.L("再次确认") .. "|r")
    return
  end
  U.firstArm = nil
  bFirst.lbl:SetText(U.L("首次安装"))
  U.FirstInstallLayout()
  syn()
end, true)
bFirst:ClearAllPoints()
bFirst:SetPoint("BOTTOMLEFT", p, "BOTTOMLEFT", 14, 12)
p:SetScript("OnUpdate", function()
  if U.firstArm and (U.now or 0) > (U.firstUntil or 0) then
    U.firstArm = nil
    bFirst.lbl:SetText(U.L("首次安装"))
  end
end)

local bClose = mkBtn("关闭", 0, 0, 128, 34, function() p:Hide() end, true)
U.bClose = bClose
bClose:ClearAllPoints()
bClose:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -14, 12)

switchTab(1)
p:SetScript("OnShow", function()
  syn()
  switchTab(curTab or 1)
end)
p:SetScript("OnHide", function()
  if U.Save then U.Save(true) end
  -- 关面板就退出微调模式，否则下次打开时模块键只会“选中”不能开关
  U.tuneMode = false
  -- 关面板就退出解锁移动，避免拖动把手留在屏幕上
  U.moveArmed = false
  if U.SetMovable then pcall(U.SetMovable, false) end
  if U.modPaint then pcall(U.modPaint) end
  -- 预览保持开着（手动关）
  if U.tuneRefresh then pcall(U.tuneRefresh) end
  if U.tuneRefresh then pcall(U.tuneRefresh) end
  if U.SyncPanel then pcall(U.SyncPanel) end
  if U.TuneHide then U.TuneHide() end
end)


SLASH_EVALBARCFG1 = "/ab"
SlashCmdList["EVALBARCFG"] = function()
  if p:IsShown() then
    p:Hide()
  else
    syn()
    p:Show()
  end
end

p:Hide()
end

-- ---------- 修饰键功能按钮（原 MobileMod，已并入主插件） ----------
DB.mmMode = DB.mmMode or "shift"

local MM = { forceRight = false }
MobileMod = MobileMod or MM
local MODES = { shift = "Shift", ctrl = "Ctrl", alt = "Alt", right = "右键" }
local ORDER = { "shift", "ctrl", "alt", "right" }
local ITEMS = {
  { key = "shift", label = "Shift" },
  { key = "ctrl", label = "Ctrl" },
  { key = "alt", label = "Alt" },
  { key = "right", label = "右键" },
  { key = "off", label = "全部关闭" },
}

local orig = {
  shift = _G.IsShiftKeyDown,
  ctrl = _G.IsControlKeyDown,
  alt = _G.IsAltKeyDown,
}
local forced = { shift = false, ctrl = false, alt = false }

local function wrap(key, gname)
  local fn = orig[key]
  _G[gname] = function()
    if forced[key] then return true end
    return fn and fn() or false
  end
end
wrap("shift", "IsShiftKeyDown")
wrap("ctrl", "IsControlKeyDown")
wrap("alt", "IsAltKeyDown")

local function modeOn()
  if DB.mmMode == "right" then return MM.forceRight end
  return forced[DB.mmMode] == true
end

local function setMode(key, turnOn)
  if key == "off" then
    forced.shift, forced.ctrl, forced.alt = false, false, false
    MM.forceRight = false
    return
  end
  forced.shift, forced.ctrl, forced.alt = false, false, false
  MM.forceRight = false
  DB.mmMode = key
  if turnOn ~= false then
    if key == "right" then
    MM.forceRight = true
    U.MMArmed(60)
    U.MMSweep()
  else
    forced[key] = true
  end
  end
end

local f, menu

-- 右键模式：60 秒后自动关，避免忘了关影响后续操作
function U.MMArmed(sec)
  MM.rightUntil = (GetTime and GetTime() or 0) + (sec or 60)
end

local wrappedSet = setmetatable({}, { __mode = "k" })
local function wrapClick(fn)
  if type(fn) ~= "function" then return fn end
  if wrappedSet[fn] then return fn end
  local w = function(self, button)
    local b = button
    if type(b) ~= "string" then b = arg1 end
    if MM.forceRight and (b == "LeftButton" or b == nil) then
      local keep = arg1
      arg1 = "RightButton"
      local a, c = pcall(fn, self or this, "RightButton")
      arg1 = keep
      if a then return c end
      return nil
    end
    return fn(self, button)
  end
  wrappedSet[w] = true
  wrappedSet[fn] = true
  return w
end

function U.MMWrapButton(btn)
  local ok0, res = pcall(function()
    local bt = type(btn)
    if not btn or (bt ~= "table" and bt ~= "userdata") then return false end
    if btn.__mmHooked then return true end
    -- 原生姿态/形态栏不接管：左键留给客户端，避免「右键模式」把变身点坏
    local nm = btn.GetName and btn:GetName()
    if type(nm) == "string" and string.find(nm, "ShapeshiftButton", 1, true) then
      btn.__mmHooked = true
      return false
    end
    local gs = btn.GetScript
    local ss = btn.SetScript
    if type(gs) ~= "function" or type(ss) ~= "function" then return false end
    local ok, cur = pcall(gs, btn, "OnClick")
    if not ok or type(cur) ~= "function" then return false end
    if wrappedSet[cur] then btn.__mmHooked = true return true end
    local ok2 = pcall(ss, btn, "OnClick", wrapClick(cur))
    if ok2 then pcall(function() btn.__mmHooked = true end) end
    return ok2
  end)
  return ok0 and res or false
end

local hookFrameSetScript

local function sweep(frame, depth)
  if not frame or (depth or 0) > 6 then return 0 end
  local n = 0
  pcall(hookFrameSetScript, frame)
  if U.MMWrapButton(frame) then n = n + 1 end
  local ok, kids = pcall(function() return { frame:GetChildren() } end)
  if ok and type(kids) == "table" then
    local i
    for i = 1, #kids do n = n + sweep(kids[i], (depth or 0) + 1) end
  end
  return n
end

function U.MMSweep()
  local total = 0
  pcall(function() total = total + sweep(UIParent, 0) end)
  for k, v in pairs(_G) do
    local t = type(v)
    if (t == "table" or t == "userdata") and v ~= _G then
      if U.MMWrapButton(v) then total = total + 1 end
    end
  end
  return total
end

hookFrameSetScript = function(fr)
  if not fr or type(fr) ~= "table" or fr.__mmScriptHooked then return end
  -- 原生姿态/形态栏同样不挂：改它的 SetScript 也算动了原生框体
  local nm0 = fr.GetName and fr:GetName()
  if type(nm0) == "string" and string.find(nm0, "ShapeshiftButton", 1, true) then return end
  -- 只处理按钮：普通 Frame 没有 OnClick，别给每个框都挂一层
  if type(fr.RegisterForClicks) ~= "function" then return end
  if type(fr.SetScript) ~= "function" then return end
  fr.__mmScriptHooked = true
  local origSet = fr.SetScript
  fr.SetScript = function(self, script, fn)
    if script == "OnClick" and type(fn) == "function" then
      fn = wrapClick(fn)
    end
    return origSet(self, script, fn)
  end
end

do
  local origCF = _G.CreateFrame
  if type(origCF) == "function" and not _G.__mmCreateHook then
    _G.__mmCreateHook = true
    _G.CreateFrame = function(...)
      local fr = origCF(...)
      pcall(hookFrameSetScript, fr)
      pcall(U.MMWrapButton, fr)
      return fr
    end
  end
end

local function savePos()
  if not f then return end
  local pt, relf, rp, x, y = f:GetPoint(1)
  if pt and rp then DB.mmPos = { pt, rp, x or 0, y or 0 } end
end

local function paint()
  if not f then return end
  local on = modeOn()
  f.label:SetText((MODES[DB.mmMode] or "Shift") .. (on and U.L(" 开") or U.L(" 关")))
  if on then
    f:SetBackdropColor(0.45, 0.36, 0.12, 0.95)
    f:SetBackdropBorderColor(1, 0.86, 0.35, 1)
    f.label:SetTextColor(1, 0.92, 0.6)
  else
    f:SetBackdropColor(0.14, 0.13, 0.12, 0.9)
    f:SetBackdropBorderColor(0.42, 0.39, 0.34, 1)
    f.label:SetTextColor(0.85, 0.82, 0.75)
  end
  if menu then
    local i
    for i = 1, #ITEMS do
      local e = menu.items[i]
      local cur = (DB.mmMode == ITEMS[i].key) or (ITEMS[i].key == "off" and not modeOn())
      if e then
        if cur then
          e:SetBackdropColor(0.42, 0.34, 0.12, 0.98)
          e:SetBackdropBorderColor(1, 0.86, 0.35, 1)
        else
          e:SetBackdropColor(0.14, 0.13, 0.12, 0.95)
          e:SetBackdropBorderColor(0.4, 0.37, 0.33, 1)
        end
      end
    end
  end
end

local function ensureMenu()
  if menu or not f then return menu end
  menu = CreateFrame("Frame", "AIbarHotkeyMenu", UIParent)
  U.hotkeyMenu = menu
  menu:SetWidth(84)
  menu:SetHeight(#ITEMS * 32 + 8)
  menu:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  menu:SetBackdropColor(0.05, 0.05, 0.04, 0.97)
  menu:SetBackdropBorderColor(0.5, 0.44, 0.3, 1)
  menu:SetFrameStrata("DIALOG")
  menu:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
  menu:EnableMouse(true)
  menu.items = {}
  local i
  for i = 1, #ITEMS do
    local e = CreateFrame("Button", nil, menu)
    e:SetWidth(76); e:SetHeight(28)
    e:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4 - (i - 1) * 32)
    e:SetBackdrop({
      bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
      edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
      tile = true, tileSize = 8, edgeSize = 6,
      insets = { left = 2, right = 2, top = 2, bottom = 2 } })
    local t = e:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    t:SetPoint("CENTER", e, "CENTER")
    t:SetText(ITEMS[i].label)
    e.label = t
    e.key = ITEMS[i].key
    e:SetScript("OnClick", function()
      setMode(e.key, true)
      paint()
      if menu then menu:Hide() end
      if U.SaveSoon then pcall(U.SaveSoon) end
    end)
    menu.items[i] = e
  end
  menu:Hide()
  return menu
end

local function ensure()
  if f then return f end
  f = CreateFrame("Button", "AIbarHotkeyBtn", UIParent)
  -- 压在配置面板(PAILOG/DIALOG)下面，避免按钮文字和面板按钮叠在一起
  if f.SetFrameStrata then pcall(f.SetFrameStrata, f, "MEDIUM") end
  if f.SetFrameLevel then pcall(f.SetFrameLevel, f, 60) end
  f:SetWidth(84); f:SetHeight(52)
  f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 200)
  f:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 8, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 } })
  f.label = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  f.label:SetPoint("CENTER", f, "CENTER")
  f:EnableMouse(true)
  f:SetMovable(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() pcall(f.StartMoving, f) end)
  f:SetScript("OnDragStop", function()
    pcall(f.StopMovingOrSizing, f)
    savePos()
  end)
  f:SetScript("OnClick", function()
    local m = ensureMenu()
    if m:IsShown() then m:Hide() return end
    paint()
    m:ClearAllPoints()
    m:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, 4)
    m:Show()
  end)
  f:SetScript("OnUpdate", function()
    if MM.forceRight and MM.rightUntil and GetTime() > MM.rightUntil then
      MM.forceRight = false
      MM.rightUntil = nil
      paint()
    end
  end)
  f:SetScript("OnEnter", function()
    GameTooltip:SetOwner(f, "ANCHOR_RIGHT")
    GameTooltip:SetText(L("快捷键"))
    GameTooltip:AddLine(L("左键：打开菜单选 Shift / Ctrl / Alt / 右键"), 1, 0.9, 0.6)
    GameTooltip:AddLine("拖动：移动按钮", 0.8, 0.8, 0.8)
    GameTooltip:Show()
  end)
  f:SetScript("OnLeave", function() GameTooltip:Hide() end)
  if DB.mmPos then
    local p = DB.mmPos
    f:ClearAllPoints()
    f:SetPoint(p[1], UIParent, p[2], p[3], p[4])
  end
  paint()
  return f
end

function U.MMFuncShow(on)
  ensure()
  if on == false then f:Hide() else f:Show() end
end

SLASH_MOBILEMOD1 = "/mm"
SlashCmdList["MOBILEMOD"] = function(msg)
  msg = string.lower(msg or "")
  if msg == "off" then DB.mmMode = "off" setMode("off")
  elseif msg == "on" then setMode(DB.mmMode, true)
  elseif MODES[msg] then setMode(msg, true)
  elseif msg == "show" then DB.funcBtn = true; U.MMFuncShow(true)
  elseif msg == "hide" then DB.funcBtn = false; U.MMFuncShow(false)
  else
    ensure()
    if DB.mmMode == "right" then
      MM.forceRight = not MM.forceRight
      if MM.forceRight then U.MMArmed(60) U.MMSweep() end
    elseif DB.mmMode ~= "off" then
      forced[DB.mmMode] = not forced[DB.mmMode]
    end
  end
  ensure()
  paint()
  local cf = DEFAULT_CHAT_FRAME
  if cf and cf.AddMessage then
    pcall(cf.AddMessage, cf, "|cff7CECFFAIbar|r 快捷键：" .. (MODES[DB.mmMode] or "关闭") ..
      (modeOn() and " 开" or " 关"))
  end
end

ensure()
ensureMenu()
pcall(U.MMSweep)
U.regI18n(function()
  if menu and menu.items then
    local i2
    for i2 = 1, #menu.items do
      local e = menu.items[i2]
      if e and e.labelKey and e.label then e.label:SetText(U.L(e.labelKey)) end
    end
  end
  paint()
end)
if DB.funcBtn == false then f:Hide() end

U_MobileModShow = U.MMFuncShow
