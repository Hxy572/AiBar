-- AiBar 小地图（独立插件版）
-- 方形小地图 + 顶部区域名 + 外侧缩放 ± + 收起/展开 + 插件按钮收纳
-- 之后整合进主插件时，把 Init 挂到 U.MODDEF 即可，显隐仍走 U.ModOn/ModSet。

local ADDON = "AIbar"   -- 主插件目录名；比较时忽略大小写（历史包有 AiBar 的写法）
-- 本模块自己创建的框体前缀。ADDON 现在是主插件名，不能再拿来排除自身框体，
-- 否则会把主插件的配置/整理按钮也一起排除，收纳袋里就少了东西。
local OWN_PREFIX = "AiBarMinimap"
local MASK_SQUARE = "Interface\\Buttons\\WHITE8X8"
local MASK_ROUND = "Textures\\MinimapMask"
local FONT = "Fonts\\FRIZQT__.TTF"

-- 中文客户端要用本地化字体，直接用系统字体路径
local function uiFont()
  if GameFontNormal and GameFontNormal.GetFont then
    local ok, f = pcall(GameFontNormal.GetFont, GameFontNormal)
    if ok and type(f) == "string" and f ~= "" then return f end
  end
  return FONT
end
-- 小地图模块自己的中英文本：主插件 lang 为 en 或英文客户端时走英文
local EN = {
  ["收"] = "Hide", ["展"] = "Show", ["设"] = "Setup", ["图"] = "Icons",
  ["小地图设置"] = "Minimap Settings",
  ["大小"] = "Size", ["字号"] = "Font", ["时间"] = "Time", ["图标"] = "Icons",
  ["显示"] = "Show", ["隐藏"] = "Hide",
  ["管理"] = "Manage", ["重扫"] = "Rescan", ["关闭"] = "Close",
  ["放回的图标"] = "Restored Icons",
  ["点「放回」显示到小地图，点「收回」重新收纳"] = "Restore to the minimap, or collect it again",
  ["放回"] = "Restore", ["收回"] = "Collect", ["全部收回"] = "Collect All",
  ["上一页"] = "Prev", ["下一页"] = "Next",
  ["服务器时间"] = "Server Time",
  ["网络延迟"] = "Network Latency", ["延迟"] = "Latency", ["语音"] = "Voice", ["语"] = "Voice",
}
local function useEN()
  local lang = _G.AIbarDB and _G.AIbarDB.lang
  if lang == "en" then return true end
  if lang == "zh" then return false end
  local loc = ""
  if type(GetLocale) == "function" then
    local ok, v = pcall(GetLocale)
    if ok then loc = tostring(v) end
  end
  return string.lower(string.sub(loc, 1, 2)) == "en"
end
local function L(s)
  if useEN() then return EN[s] or s end
  return s
end

-- 与 AIbar 主插件一致的配色
local UI_BG = { 0.16, 0.15, 0.14, 0.9 }
local UI_BG_HOVER = { 0.26, 0.24, 0.2, 0.98 }
local UI_BORDER = { 0.42, 0.39, 0.34, 1 }
local UI_GOLD = { 0.847, 0.753, 0.506 }
local UI_PANEL_BG = { 0.05, 0.05, 0.06, 0.97 }
local UI_SPECIAL_BG = { 0.22, 0.19, 0.13, 0.95 }
local UI_SPECIAL_BORDER = { 0.55, 0.46, 0.3, 1 }

local DEF = { collapsed = false, bagOpen = false, alpha = 1, showTime = true, frameW = 160, mapScale = 1, fontSize = 12 }
local BTN = 38
local ICON, CELL, COLS = 30, 36, 4

local DB
local root, skin, zoneFrame, zoneText
local btnToggle, btnIn, btnOut, btnBag, btnCfg, bagPanel
local timeBtn, timeHeld, timeServer, holdTip
local cfgPanel, cfgZoomTxt, cfgAlphaTxt, cfgTimeBtn, cfgFrameTxt
local collected = {}        -- { btn, parent, points, shown }
local seen = {}
local keptRefs = {}
local hiddenNative = {}     -- [对象] = 原本是否显示
local initDone
local scanT, scanLeft = 0, 0
local lastScan = -999
local lastMapShown
local sizeFixT, sizeFixAcc = 0, 0
local nativePoints, nativeZoom, nativeW
local ApplyMapAnchor, AnchorMatches
local adoptedSide = {}
local AdoptSideFrames, LayoutSide, RestoreSide
local btnSignal, perfNative, btnVoice, voiceNative, voiceShown
local voiceMsg, voiceMsgT, voiceOn, HideSideNatives
local voicePopupAcc, voicePopupT, voicePopupKey, voicePopupObj
local sideKilled = {}

local function msg(s)
  if DEFAULT_CHAT_FRAME then
    DEFAULT_CHAT_FRAME:AddMessage("|cffd8b06aAiBar 小地图|r " .. s)
  end
end

-- 追踪菜单里的按钮（采药/采矿/钓鱼等）不收纳，避免重载后袋里多出一堆图标
local TRACK_WORDS = { "tracking", "findherb", "findminer", "findfish", "findtreasure",
                      "finddemon", "findundead", "findelemental", "findgiant" }
local function InTracking(f)
  local p, d = f, 0
  while p and d < 5 do
    local nm = p.GetName and p:GetName()
    if nm then
      local low = string.lower(nm)
      local i
      for i = 1, #TRACK_WORDS do
        if string.find(low, TRACK_WORDS[i], 1, true) then return true end
      end
    end
    p = p.GetParent and p:GetParent()
    d = d + 1
  end
  return false
end

-- 主插件配置面板里的按钮不能被收纳/隐藏，否则关小地图后模块页会缺按钮
local function InAIBarConfig(f)
  local p, d = f, 0
  while p and d < 6 do
    if p == _G.AIbarConfig then return true end
    local nm = p.GetName and p:GetName()
    if nm == "AIbarConfig" then return true end
    p = p.GetParent and p:GetParent()
    d = d + 1
  end
  return false
end

-- 原生框体/贴图统一隐藏，记录原状态，/amm reset 时还原
local function hideNative(obj)
  if not obj then return end
  if InAIBarConfig(obj) then return end
  if hiddenNative[obj] == nil then
    local shown = false
    if obj.IsShown then
      local ok, v = pcall(obj.IsShown, obj)
      shown = ok and v or false
    elseif obj.GetAlpha then
      shown = true
    end
    hiddenNative[obj] = shown
  end
  -- 客户端有时会把原生边框/按钮自己 Show 回来，这里每次都压住
  if obj.Hide then obj:Hide() elseif obj.SetAlpha then obj:SetAlpha(0) end
end

local function restoreNative()
  local obj
  for obj, shown in pairs(hiddenNative) do
    if shown then
      if obj.Show then pcall(obj.Show, obj) elseif obj.SetAlpha then obj:SetAlpha(1) end
    end
  end
  hiddenNative = {}
end

-- ---------- 建框体 ----------

local function mkButton(name, w, h, label, parent)
  local b = CreateFrame("Button", name, parent or root)
  b:SetWidth(w)
  b:SetHeight(h)
  b:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 8,
    insets = { left = 2, right = 2, top = 2, bottom = 2 },
  })
  b:SetBackdropColor(UI_BG[1], UI_BG[2], UI_BG[3], UI_BG[4])
  b:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
  local t = b:CreateFontString(nil, "OVERLAY")
  local fs = math.floor((h or 24) * 0.62)
  if fs < 12 then fs = 12 elseif fs > 24 then fs = 24 end
  local txt0 = L(label or "")
  local n0 = #txt0
  if n0 > 0 then
    local byW = math.floor((w or 40) / (n0 * 0.58))
    if byW < fs then fs = byW end
  end
  if fs < 10 then fs = 10 end
  t:SetFont(uiFont(), fs)
  t:SetJustifyH("CENTER")
  t:SetPoint("CENTER", b, "CENTER", 0, 0)
  t:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
  t:SetText(L(label or ""))
  b.lbl = t
  b:SetScript("OnEnter", function()
    b:SetBackdropColor(UI_BG_HOVER[1], UI_BG_HOVER[2], UI_BG_HOVER[3], UI_BG_HOVER[4])
  end)
  b:SetScript("OnLeave", function()
    b:SetBackdropColor(UI_BG[1], UI_BG[2], UI_BG[3], UI_BG[4])
  end)
  return b
end

local function ApplySize()
  if not Minimap then return end
  local base = tonumber(DB.frameW) or 160
  if base < 120 then base = 120 elseif base > 400 then base = 400 end
  DB.frameW = base
  -- 以地图实际宽度为准：客户端夹住宽度时外框也跟着走，避免地图露到框外
  local mw = tonumber(Minimap:GetWidth()) or base
  if mw < 40 then mw = base end
  base = mw
  local ms = Minimap.GetEffectiveScale and Minimap:GetEffectiveScale() or 1
  local us = UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
  local sc = 1
  if ms and us and us > 0 and ms > 0 then sc = ms / us end
  if root then
    root:SetWidth(base)
    root:SetHeight(base)
    root:SetScale(sc)
    if btnToggle then btnToggle:SetScale(sc) end
  end
  -- 底部 ± 随尺寸微调宽度：大尺寸更宽，小尺寸不挤住时间
  local bw = base >= 160 and 51 or 39
  if btnIn then pcall(btnIn.SetWidth, btnIn, bw) end
  if btnOut then pcall(btnOut.SetWidth, btnOut, bw) end
  if timeBtn then
    pcall(timeBtn.SetWidth, timeBtn, math.max(40, base - 2 * bw - 2))
  end
  local bfs = math.max(16, math.min(24, math.floor(bw * 0.44)))
  if btnIn and btnIn.lbl then pcall(btnIn.lbl.SetFont, btnIn.lbl, uiFont(), bfs, "OUTLINE") end
  if btnOut and btnOut.lbl then pcall(btnOut.lbl.SetFont, btnOut.lbl, uiFont(), bfs, "OUTLINE") end
  if zoneText then zoneText:SetWidth(math.max(base - 14, 60)) end
  if LayoutSide then LayoutSide() end
end

local function ApplyAlpha()
  if not Minimap then return end
  local a = tonumber(DB.alpha) or 1
  if a < 0.2 then a = 0.2 elseif a > 1 then a = 1 end
  DB.alpha = a
  pcall(Minimap.SetAlpha, Minimap, a)
  if MinimapCluster then pcall(MinimapCluster.SetAlpha, MinimapCluster, a) end
end

local function ApplyFont()
  local fs = tonumber(DB.fontSize) or 12
  if fs < 9 then fs = 9 elseif fs > 20 then fs = 20 end
  DB.fontSize = fs
  if zoneText then zoneText:SetFont(uiFont(), fs, "OUTLINE") end
  if timeBtn then
    local tw = tonumber(timeBtn:GetWidth()) or 90
    local tfs = math.max(14, math.min(22, math.floor(tw / 3)))
    timeBtn.txt:SetFont(uiFont(), tfs, "OUTLINE")
  end
  if holdTip and holdTip.txt then holdTip.txt:SetFont(uiFont(), fs + 8, "OUTLINE") end
end

local function ApplyMapSize()
  if not Minimap then return end
  if not DB.mapNativeW then
    DB.mapNativeW = tonumber(Minimap:GetWidth()) or 140
  end
  -- 地图直接锁成唯一尺寸；“缩放”和“外框”已合并
  local w = tonumber(DB.frameW) or 160
  if w < 120 then w = 120 elseif w > 400 then w = 400 end
  DB.frameW = w
  pcall(Minimap.SetWidth, Minimap, w)
  pcall(Minimap.SetHeight, Minimap, w)
  DB.mapW = w
  ApplySize()
end

-- 自动纠正尺寸时先藏再改再显示，避免玩家看到地图“跳一下”
local function ApplyMapSizeHidden()
  if not Minimap then return end
  local mshown = true
  if Minimap.IsShown then
    local ok, v = pcall(Minimap.IsShown, Minimap)
    mshown = ok and v
  end
  local rshown = false
  if root and root.IsShown then
    local ok, v = pcall(root.IsShown, root)
    rshown = ok and v
  end
  if mshown and Minimap.Hide then pcall(Minimap.Hide, Minimap) end
  if rshown and root and root.Hide then pcall(root.Hide, root) end
  ApplyMapSize()
  if rshown and root and root.Show then pcall(root.Show, root) end
  if mshown and Minimap.Show then pcall(Minimap.Show, Minimap) end
end

-- ---------- 时间 ----------

local function fmtServer()
  local h, m = 0, 0
  if type(GetGameTime) == "function" then
    local ok, a, b = pcall(GetGameTime)
    if ok then h, m = tonumber(a) or 0, tonumber(b) or 0 end
  end
  return string.format("%02d:%02d", h, m)
end

local function fmtLocal()
  if type(date) == "function" then
    local ok, t = pcall(date, "%H:%M")
    if ok and t then return t end
  end
  return "--:--"
end

local function UpdateTime()
  if not timeBtn then return end
  if DB and DB.showTime == false then
    timeBtn:Hide()
    if holdTip then holdTip:Hide() end
    return
  end
  timeBtn:Show()
  if timeServer then
    timeBtn.txt:SetText(fmtServer())
  else
    timeBtn.txt:SetText(fmtLocal())
  end
end

-- ---------- 区域名 ----------

local function UpdateZone()
  if not zoneText then return end
  local txt
  if GetMinimapZoneText then
    local ok, v = pcall(GetMinimapZoneText)
    if ok and v and v ~= "" then txt = v end
  end
  if (not txt or txt == "") and GetZoneText then
    local ok, v = pcall(GetZoneText)
    if ok then txt = v end
  end
  zoneText:SetText(txt or "")
end

-- ---------- 缩放 ----------

local function GetZoomLevel()
  if Minimap and Minimap.GetZoom then
    local ok, z = pcall(Minimap.GetZoom, Minimap)
    if ok and type(z) == "number" then return z end
  end
  return nil
end

local function ApplySavedZoom()
  if not Minimap or not Minimap.SetZoom then return end
  local z = tonumber(DB and DB.zoom)
  if z then pcall(Minimap.SetZoom, Minimap, z) end
end

local function ZoomOnce(dir)
  local before = GetZoomLevel()

  -- 先直接改 Minimap:SetZoom：有些客户端留了全局函数但没接上
  if before ~= nil and Minimap.SetZoom then
    local z = before + dir
    if z < 0 then z = 0 elseif z > 5 then z = 5 end
    if z ~= before then
      pcall(Minimap.SetZoom, Minimap, z)
      local now = GetZoomLevel()
      if now ~= nil and now ~= before then return end
    end
  end

  local fn = dir > 0 and _G.Minimap_ZoomIn or _G.Minimap_ZoomOut
  if type(fn) == "function" then
    pcall(fn)
    local now = GetZoomLevel()
    if before ~= nil and now ~= nil and now ~= before then return end
  end

  -- 最后试原生按钮自己的点击逻辑
  local native = dir > 0 and MinimapZoomIn or MinimapZoomOut
  if native and native.GetScript then
    local ok, script = pcall(native.GetScript, native, "OnClick")
    if ok and type(script) == "function" then pcall(script, native) end
  elseif native and native.Click then
    pcall(native.Click, native)
  end
end

-- 统一在这里记录，避免上面提前 return 时漏存
local function Zoom(dir)
  ZoomOnce(dir)
  local now = GetZoomLevel()
  if now then
    DB = DB or _G.AiBarMinimapDB or {}
    DB.zoom = now
  end
end

-- ---------- 插件按钮收纳 ----------

local NATIVE_SKIP = {
  ["MinimapBorder"] = true, ["MinimapBorderTop"] = true, ["MinimapBackdrop"] = true,
  ["MinimapZoneText"] = true, ["MinimapZoomIn"] = true, ["MinimapZoomOut"] = true,
  ["MinimapToggleButton"] = true,
  ["MinimapNorthTag"] = true, ["MinimapCompassTexture"] = true,
  ["AIbarMapDrag"] = true,
  ["AiBarMinimapToggle"] = true, ["AiBarMinimapZoomIn"] = true,
  ["AiBarMinimapZoomOut"] = true, ["AiBarMinimapBag"] = true,
  ["MainMenuBarPerformanceBarFrame"] = true, ["MainMenuBarPerformanceBarFrameButton"] = true,
}

-- 少数原生素材是 Frame 而不是 Button（例如追踪菜单），按名字放行
local EXTRA_FRAMES = {
  ["MiniMapTracking"] = true, ["MiniMapTrackingFrame"] = true,
}

local function hasClick(f)
  if not f or type(f.GetScript) ~= "function" then return false end
  local ok1, a = pcall(f.GetScript, f, "OnClick")
  if ok1 and type(a) == "function" then return true end
  local ok2, b = pcall(f.GetScript, f, "OnMouseDown")
  return ok2 and type(b) == "function"
end

local FRAME_SKIP = {
  ["Minimap"] = true, ["MinimapCluster"] = true, ["MinimapBackdrop"] = true,
  ["MinimapBorder"] = true, ["MinimapBorderTop"] = true,
  ["MinimapArrowFrame"] = true, ["MinimapCompassTexture"] = true,
  ["MinimapPing"] = true, ["MinimapNorthTag"] = true,
  ["MinimapZoneText"] = true, ["MinimapZoneTextButton"] = true,
  ["TimeManagerClockButton"] = true,
}

local function IsOwnFrame(nm)
  return nm and #nm >= #OWN_PREFIX and string.sub(nm, 1, #OWN_PREFIX) == OWN_PREFIX
end

local function isCollectable(b)
  if not b or type(b.GetObjectType) ~= "function" then return false end
  local ok, kind = pcall(b.GetObjectType, b)
  if not ok then return false end
  local name = b.GetName and b:GetName()
  if name and NATIVE_SKIP[name] then return false end
  if IsOwnFrame(name) then return false end
  if kind == "Button" then return true end
  if kind ~= "Frame" then return false end
  if name and EXTRA_FRAMES[name] then return true end
  if name and not FRAME_SKIP[name] then
    local low = string.lower(name)
    if string.find(low, "minimap", 1, true) or string.find(low, "tracking", 1, true)
      or string.find(low, "worldmap", 1, true) then
      return true
    end
    if hasClick(b) then return true end
  end
  return false
end

local function KeyOf(f)
  local name = f.GetName and f:GetName()
  if name and name ~= "" then return name end
  return "anon:" .. tostring(f)
end

local function IconOf(b)
  local best, bestScore = nil, -100
  local function path(tex)
    -- 第三方按钮常把 icon/texture 字段当编号、布尔或路径字符串用，
    -- 不能直接 tex.GetTexture，否则一个字段就能中断整轮扫描/重绘
    if type(tex) == "string" then
      if tex ~= "" and string.find(tex, "\\", 1, true) then return tex end
      return nil
    end
    if type(tex) ~= "table" and type(tex) ~= "userdata" then return nil end
    local get = tex.GetTexture
    if type(get) ~= "function" then return nil end
    local ok, v = pcall(get, tex)
    if ok and type(v) == "string" and v ~= "" then return v end
    return nil
  end
  local function score(v, bonus)
    if not v then return -100 end
    local low = string.lower(v)
    local sc = bonus or 0
    if string.find(low, "icons\\", 1, true) then sc = sc + 6 end
    if string.find(low, "inv_", 1, true) or string.find(low, "spell_", 1, true)
      or string.find(low, "ability_", 1, true) then sc = sc + 3 end
    if string.find(low, "tooltip", 1, true) or string.find(low, "buttons\\", 1, true)
      or string.find(low, "border", 1, true) or string.find(low, "white", 1, true)
      or string.find(low, "chatframe", 1, true) then sc = sc - 8 end
    return sc
  end
  local function consider(tex, bonus)
    local v = path(tex)
    if not v then return end
    local sc = score(v, bonus)
    if sc > bestScore then best, bestScore = v, sc end
  end
  local function scanFrame(fr, depth)
    if not fr then return end
    -- 常见自定义字段
    consider(fr.icon, 2)
    consider(fr.texture, 1)
    local getters = { "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture" }
    local i
    for i = 1, #getters do
      local g = fr[getters[i]]
      if g then
        local ok, tex = pcall(g, fr)
        if ok then consider(tex, getters[i] == "GetHighlightTexture" and -3 or 0) end
      end
    end
    if fr.GetRegions then
      local ok, list = pcall(function() return { fr:GetRegions() } end)
      if ok then
        local j
        for j = 1, #list do
          local r = list[j]
          if r.GetObjectType then
            local ok2, kind = pcall(r.GetObjectType, r)
            if ok2 and kind == "Texture" then consider(r, 0) end
          end
        end
      end
    end
    if depth > 0 and fr.GetChildren then
      local ok, list = pcall(function() return { fr:GetChildren() } end)
      if ok then
        local j
        for j = 1, #list do scanFrame(list[j], depth - 1) end
      end
    end
  end
  scanFrame(b, 3)
  -- 白底/边框类纹理分数会被扣成负数，直接放弃
  if best and bestScore >= 0 then return best end
  return nil
end

local addonPrefixes = {}
local function BuildAddonPrefixes()
  addonPrefixes = {}
  if type(GetNumAddOns) ~= "function" or type(GetAddOnInfo) ~= "function" then return end
  local n = 0
  local ok, v = pcall(GetNumAddOns)
  if ok then n = tonumber(v) or 0 end
  local i
  for i = 1, n do
    local ok2, name = pcall(GetAddOnInfo, i)
    if ok2 and type(name) == "string" then
      name = string.lower(name)
      if #name >= 2 then addonPrefixes[#addonPrefixes + 1] = name end
    end
  end
end

-- 只认“插件创建”的框体：名字以某个已加载插件名开头
local function IsAddonFrame(f)
  if #addonPrefixes == 0 then return true end
  local name = f.GetName and f:GetName()
  if not name or name == "" then return false end
  local low = string.lower(name)
  local i
  for i = 1, #addonPrefixes do
    if string.sub(low, 1, #addonPrefixes[i]) == addonPrefixes[i] then return true end
  end
  return false
end

local function FirstChar(name)
  local n = tostring(name or "?")
  local b = string.byte(n, 1)
  if not b then return "?" end
  local step = 1
  if b >= 240 then step = 4 elseif b >= 224 then step = 3 elseif b >= 192 then step = 2 end
  return string.sub(n, 1, step)
end

local function KeywordIcon(key)
  local low = string.lower(key or "")
  if low == "gametimeframe" then
    return "Interface\\Icons\\INV_Misc_PocketWatch_01"
  elseif low == "minimapworldmapbutton" then
    return "Interface\\Icons\\INV_Scroll_03"
  elseif string.find(low, "lfd", 1, true) or string.find(low, "lfg", 1, true)
    or string.find(low, "lft", 1, true) or string.find(low, "group", 1, true)
    or string.find(low, "party", 1, true) or string.find(low, "dungeon", 1, true) then
    return "Interface\\Icons\\INV_Misc_GroupNeedMore"
  elseif string.find(low, "mail", 1, true) then
    return "Interface\\Icons\\INV_Letter_01"
  elseif string.find(low, "quest", 1, true) then
    return "Interface\\Icons\\INV_Misc_Note_01"
  elseif string.find(low, "shop", 1, true) or string.find(low, "store", 1, true) then
    return "Interface\\Icons\\INV_Misc_Bag_10"
  elseif string.find(low, "loot", 1, true) or string.find(low, "bag", 1, true) then
    return "Interface\\Icons\\INV_Misc_Bag_08"
  elseif string.find(low, "eval", 1, true) or string.find(low, "help", 1, true) then
    return "Interface\\Icons\\INV_Misc_Book_09"
  end
  return nil
end

local function ApplyProxyIcon(e, refresh)
  local p = e.proxy
  if not p then return end
  if refresh then e.icon = nil end
  local icon = e.icon
  if type(icon) ~= "string" or #icon < 8 or not string.find(icon, "\\", 1, true) then
    icon = nil
    e.icon = nil
  end
  if not icon then
    local got = IconOf(e.btn)
    if got then e.icon = got; icon = got end
  end
  -- 关键字图标只是兜底，不写进 e.icon：第三方插件经常会晚一步才设置真图标，
  -- 缓存兜底会导致真图标永远不出现
  if not icon then icon = KeywordIcon(e.key) end
  if type(icon) == "string" and icon ~= "" then
    p.icon:SetTexture(icon)
    p.icon:Show()
    p.lbl:SetText("")
  else
    -- 找不到原图标就显示首字，别再留黑框
    p.icon:Hide()
    p.lbl:SetText(FirstChar(e.key))
  end
end

local PROXY = 0
local function MakeProxy(e)
  PROXY = PROXY + 1
  local p = mkButton(nil, ICON, ICON, "", bagPanel)
  p.__aibarProxy = true
  p.__owner = e.btn
  local ic = p:CreateTexture(nil, "ARTWORK")
  ic:SetAllPoints(p)
  ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  p.icon = ic
  local name = e.btn.GetName and e.btn:GetName()
  -- e.icon 只存真正提取到的纹理；关键字兜底由 ApplyProxyIcon 临时画，不缓存
  if e.icon then
    ic:SetTexture(e.icon)
  else
    p.lbl:SetText(name and string.sub(name, 1, 1) or "?")
  end
  if p.RegisterForClicks then pcall(p.RegisterForClicks, p, "LeftButtonUp", "RightButtonUp") end
  p:SetScript("OnClick", function(self, button)
    local b = e.btn
    button = button or "LeftButton"
    if b.GetScript then
      local ok, fn = pcall(b.GetScript, b, "OnClick")
      if ok and type(fn) == "function" then pcall(fn, b, button, false); return end
      -- 追踪菜单这类按钮只写了 OnMouseDown
      local ok2, dn = pcall(b.GetScript, b, "OnMouseDown")
      if ok2 and type(dn) == "function" then pcall(dn, b, button); return end
    end
    if b.Click then pcall(b.Click, b, button) end
  end)
  e.proxy = p
  return p
end

local function remember(b, forceShown)
  local e = { btn = b, parent = b:GetParent(), points = {}, shown = true }
  if b.IsShown then
    local ok, v = pcall(b.IsShown, b)
    e.shown = ok and v or true
  end
  if b.GetFrameStrata then
    local ok, v = pcall(b.GetFrameStrata, b)
    if ok then e.strata = v end
  end
  if b.GetFrameLevel then
    local ok, v = pcall(b.GetFrameLevel, b)
    if ok then e.level = v end
  end
  if b.GetWidth then
    local ok, v = pcall(b.GetWidth, b)
    if ok then e.w = v end
  end
  if b.GetHeight then
    local ok, v = pcall(b.GetHeight, b)
    if ok then e.h = v end
  end
  if b.GetScale then
    local ok, v = pcall(b.GetScale, b)
    if ok then e.scale = v end
  end
  if b.GetNumPoints then
    local n = b:GetNumPoints() or 0
    local i
    for i = 1, n do
      local pt, rel, rp, x, y = b:GetPoint(i)
      if pt then e.points[#e.points + 1] = { pt, rel, rp, x or 0, y or 0 } end
    end
  end
  e.key = KeyOf(b)
  e.icon = IconOf(b)
  if b.GetAlpha then
    local ok, a = pcall(b.GetAlpha, b)
    if ok then e.alpha = a end
  end
  if forceShown then e.shown = true end
  e.btn = b
  MakeProxy(e)
  if b.Hide then b:Hide() end
  collected[#collected + 1] = e
  seen[b] = true
end

local function LayoutBag()
  local n = #collected
  local i
  for i = 1, n do
    local e = collected[i]
    local p = e.proxy
    if p then
      local col = (i - 1) % COLS
      local row = math.floor((i - 1) / COLS)
      p:ClearAllPoints()
      p:SetPoint("CENTER", bagPanel, "TOPLEFT", 6 + (col + 0.5) * CELL, -(6 + (row + 0.5) * CELL))
      ApplyProxyIcon(e)
      if e.shown then p:Show() else p:Hide() end
    end
  end
  local rows = math.ceil(n / COLS)
  bagPanel:SetWidth(12 + COLS * CELL)
  bagPanel:SetHeight(math.max(12 + rows * CELL, 48))
  if n == 0 then
    bagPanel:Hide()
    DB.bagOpen = false
  end
end

local function MiniRefs()
  return { Minimap, MinimapCluster, MinimapBorder, MinimapBackdrop,
           MinimapBorderTop, MinimapZoneText, root }
end

-- 判断一个框体是否挂在小地图上：父级链或锚点指向小地图相关框体
local function nearMinimap(f)
  if not f then return false end
  local refs = MiniRefs()
  local function isRef(x)
    if not x then return false end
    local i
    for i = 1, #refs do
      if refs[i] == x then return true end
    end
    return false
  end
  local p = f
  local depth = 0
  while p and depth < 4 do
    local ok, parent = pcall(p.GetParent, p)
    p = ok and parent or nil
    if isRef(p) then return true end
    depth = depth + 1
  end
  if f.GetNumPoints then
    local okN, n = pcall(f.GetNumPoints, f)
    local i
    if okN and n then
      for i = 1, n do
        local ok, _, rel = pcall(f.GetPoint, f, i)
        if ok and isRef(rel) then return true end
      end
    end
  end
  return false
end

local function isVisible(f)
  local p = f
  local depth = 0
  while p and depth < 5 do
    if p.IsShown then
      local ok, v = pcall(p.IsShown, p)
      if ok and not v then return false end
    end
    local ok, parent = pcall(p.GetParent, p)
    p = ok and parent or nil
    depth = depth + 1
  end
  return true
end

local function smallEnough(f)
  local ok, w = pcall(f.GetWidth, f)
  local ok2, h = pcall(f.GetHeight, f)
  w, h = tonumber(w) or 0, tonumber(h) or 0
  if w == 0 or h == 0 then return false end
  return w <= 80 and h <= 80
end

local function frameScale(f)
  if f.GetEffectiveScale then
    local ok, v = pcall(f.GetEffectiveScale, f)
    if ok and type(v) == "number" and v > 0 then return v end
  end
  return 1
end

local function MiniScreenRect()
  if not Minimap then return nil end
  local l = Minimap.GetLeft and Minimap:GetLeft()
  local t = Minimap.GetTop and Minimap:GetTop()
  local w = tonumber(Minimap:GetWidth()) or 0
  local h = tonumber(Minimap:GetHeight()) or 0
  if not l or not t or w <= 0 or h <= 0 then return nil end
  local s = frameScale(Minimap)
  return l, t, l + w * s, t - h * s
end

-- 有些客户端把按钮锚到 UIParent 的绝对坐标，只能按屏幕位置判断
local function insideMini(f, margin)
  local l, t, r, b = MiniScreenRect()
  if not l then return false end
  local okL, fl = pcall(f.GetLeft, f)
  local okT, ft = pcall(f.GetTop, f)
  if not (okL and okT and fl and ft) then return false end
  local s = frameScale(f)
  local fw = (tonumber(f:GetWidth()) or 0) * s
  local fh = (tonumber(f:GetHeight()) or 0) * s
  local cx, cy = fl + fw / 2, ft - fh / 2
  return cx > l - margin and cx < r + margin and cy < t + margin and cy > b - margin
end

local FORCE_NAMES = { ["AiBarCfgBtn"] = true, ["AIbarCfgBtn"] = true,
  ["VoiceTransmitButton"] = true }
local FORCE_PREFIX = { "lfd", "lfg", "lft", "dungeonfinder", "groupfinder", "lookingfor", "unreal" }
local function IsForcePrefix(name)
  if not name then return false end
  local low = string.lower(name)
  local i
  for i = 1, #FORCE_PREFIX do
    if string.sub(low, 1, #FORCE_PREFIX[i]) == FORCE_PREFIX[i] then return true end
  end
  return false
end

-- 这些是小地图内容/客户端功能，不是插件按钮，不能收
local BLOCK_WORDS = {
  -- 只挡内容类图标；商店/世界地图等客户端按钮优先收进袋
  "pingiver", "minimappin", "questpin", "poi", "mail", "emberveil",
}
local function BlockedName(name)
  if not name then return false end
  local low = string.lower(name)
  local i
  for i = 1, #BLOCK_WORDS do
    if string.find(low, BLOCK_WORDS[i], 1, true) then return true end
  end
  return false
end

-- 客户端小地图上的装饰按钮（商店/世界地图/时钟），可以隐藏
local CHROME_WORDS = { "shop", "store", "worldmap", "clock", "box", "crate", "emberveil",
  "chest", "treasure", "baoxiang", "lootbox", "gift" }
local CONTENT_WORDS = { "pin", "poi", "quest", "mail", "tracking" }
local function ContentIcon(name)
  if not name then return false end
  local low = string.lower(name)
  local i
  for i = 1, #CONTENT_WORDS do
    if string.find(low, CONTENT_WORDS[i], 1, true) then return true end
  end
  return false
end

local function ClientChrome(name)
  if not name then return false end
  local low = string.lower(name)
  local i
  for i = 1, #CHROME_WORDS do
    if string.find(low, CHROME_WORDS[i], 1, true) then return true end
  end
  return false
end

-- buff/debuff/施法条等界面按钮不收，哪怕刚好压在或贴着小地图
local UI_SKIP_WORDS = { "buff", "debuff", "tempenchant", "castingbar", "castbar",
                        "combattext", "nameplate" }
local function InBuffUI(f)
  local p, d = f, 0
  while p and d < 5 do
    local nm = p.GetName and p:GetName()
    if nm then
      local low = string.lower(nm)
      local i
      for i = 1, #UI_SKIP_WORDS do
        if string.find(low, UI_SKIP_WORDS[i], 1, true) then return true end
      end
    end
    p = p.GetParent and p:GetParent()
    d = d + 1
  end
  return false
end

local function AtMinimapLevel(f)
  if not f or not f.GetParent then return false end
  local ok, p = pcall(f.GetParent, f)
  if not ok then return false end
  if p == UIParent or p == Minimap or p == MinimapCluster or p == MinimapBorder
    or p == MinimapBackdrop or p == MinimapBorderTop then
    return true
  end
  return false
end

local function OverlapsMini(f, margin)
  local l, t, r, b = MiniScreenRect()
  if not l then return false end
  local okL, fl = pcall(f.GetLeft, f)
  local okT, ft = pcall(f.GetTop, f)
  if not (okL and okT and fl and ft) then return false end
  local s = frameScale(f)
  local fw = (tonumber(f:GetWidth()) or 0) * s
  local fh = (tonumber(f:GetHeight()) or 0) * s
  if fw <= 0 or fh <= 0 then return false end
  local fr, fb = fl + fw, ft - fh
  local m = margin or 8
  return not (fr < l - m or fl > r + m or ft < b - m or fb > t + m)
end

local function AtRightEdge(f)
  local l, t, r, b = MiniScreenRect()
  if not r then return false end
  local okL, fl = pcall(f.GetLeft, f)
  local okT, ft = pcall(f.GetTop, f)
  if not (okL and okT and fl and ft) then return false end
  local s = frameScale(f)
  local fw = (tonumber(f:GetWidth()) or 0) * s
  local fh = (tonumber(f:GetHeight()) or 0) * s
  local cx, cy = fl + fw / 2, ft - fh / 2
  return cx > r - 18 and cx < r + 40 and cy < t + 6 and cy > b - 6
end

local function tryCollect(f, allowInside)
  if not f or seen[f] or f.__aibarProxy then return false end
  if DB and DB.keep and DB.keep[KeyOf(f)] then return false end
  if InAIBarConfig(f) then return false end
  if InTracking(f) then return false end
  if InBuffUI(f) then return false end
  local nm = f.GetName and f:GetName()
  if IsOwnFrame(nm) then return false end
  if nm and FRAME_SKIP[nm] then return false end
  if nm and string.find(string.lower(nm), "close", 1, true) then return false end
  if BlockedName(nm) then
    -- 任务钉/邮件这种内容类保持不动；商店/世界地图/时钟这类装饰才隐藏
    if not ContentIcon(nm) and smallEnough(f)
      and (nearMinimap(f) or (AtMinimapLevel(f) and ClientChrome(nm))) then
      hideNative(f)
    end
    return false
  end
  local namedMini = nm and string.find(string.lower(nm), "minimap", 1, true) ~= nil
  local near = nearMinimap(f)
  local okKind, myKind = pcall(f.GetObjectType, f)
  -- 只有挂/锚在小地图上的按钮才按位置收；buff 图标、技能条之类不再靠“离得近”收进来
  if okKind and myKind == "Button" and allowInside and smallEnough(f)
    and not (nm and NATIVE_SKIP[nm]) and not ContentIcon(nm)
    and (near or namedMini or IsForcePrefix(nm) or FORCE_NAMES[nm or ""])
    and insideMini(f, 25) and isVisible(f) then
    remember(f)
    return true
  end
  if not FORCE_NAMES[nm or ""] and not IsForcePrefix(nm) and not IsAddonFrame(f) and not namedMini then
    -- 客户端小地图按钮（商店箱子、世界地图等）优先收进收纳袋；收不了才隐藏
    if smallEnough(f) and not ContentIcon(nm) then
      local inRange = nearMinimap(f)
        or (AtMinimapLevel(f) and ClientChrome(nm))
      if inRange and ClientChrome(nm) and isCollectable(f) then
        remember(f)
        return true
      end
      if inRange then hideNative(f) end
    end
    return false
  end
  local name = f.GetName and f:GetName()
  if name and FORCE_NAMES[name] then
    -- 强制收纳的原生按钮可能已经被压成隐藏，仍要进袋
    remember(f, true)
    return true
  end
  if not isVisible(f) then return false end
  if not smallEnough(f) then return false end
  -- 只对直接挂 UIParent 的按钮做位置兜底；别的窗口（商店/角色面板等）里的
  -- 关闭按钮也在右上角，会误被收走。
  local directTop = false
  if f.GetParent then
    local okp, par = pcall(f.GetParent, f)
    directTop = okp and par == UIParent
  end
  local inRange = nearMinimap(f)
    or (allowInside and (directTop or namedMini or IsForcePrefix(nm)) and insideMini(f, 20))
  if not inRange then return false end
  if isCollectable(f) then
    remember(f)
    return true
  end
  -- 客户端的追踪/世界地图图标常是没有点击脚本的 Frame，压在地图上就直接收
  local ok, kind = pcall(f.GetObjectType, f)
  if ok and kind == "Frame" and not (name and FRAME_SKIP[name]) then
    remember(f)
    return true
  end
  return false
end

-- 递归扫子树：只扫小地图和 UIParent 两层，避免每次开袋遍历整个 UI 卡顿
local function scanTree(parent, depth, allowInside)
  if not parent or not parent.GetChildren or depth < 0 then return end
  local ok, list = pcall(function() return { parent:GetChildren() } end)
  if not ok then return end
  local i
  for i = 1, #list do
    local f = list[i]
    tryCollect(f, allowInside)
    if depth > 0 then scanTree(f, depth - 1, allowInside) end
  end
end

-- 0.3 用 EnumerateFrames 全量扫，能找到挂在深层父级上的小地图按钮（商店箱子等）
local function ScanAllFrames()
  if type(EnumerateFrames) ~= "function" then return end
  local ok, f = pcall(EnumerateFrames)
  local guard = 0
  while ok and f and guard < 6000 do
    guard = guard + 1
    if not seen[f] and not f.__aibarProxy and f.GetWidth and f.GetHeight then
      local w, h = f:GetWidth(), f:GetHeight()
      if w and h and w > 0 and h > 0 and w <= 80 and h <= 80 then
        tryCollect(f, false)
      end
    end
    local ok2, nxt = pcall(EnumerateFrames, f)
    if not ok2 then break end
    f = nxt
  end
end

local function ScanButtons(deep)
  if not Minimap then return end
  BuildAddonPrefixes()
  local md = deep and 3 or 2
  scanTree(Minimap, md, true)
  if MinimapCluster then scanTree(MinimapCluster, md, true) end
  scanTree(MinimapBackdrop, 1, true)
  scanTree(UIParent, deep and 3 or 1, true)
  lastScan = GetTime and GetTime() or 0
  if #collected > 0 then LayoutBag() end
end

local function SetBag(open)
  if open then
    -- 开袋不能做全量扫描（EnumerateFrames / 深层树遍历会卡几秒）。
    -- 只做一次轻量补扫，3 秒内重复开袋不重复扫；完整扫描交给登录/进世界/插件加载/重扫按钮。
    local now = GetTime and GetTime() or 0
    if now - lastScan > 3 then
      ScanButtons(false)
    end
    if #collected == 0 then
      msg("没有找到可收纳的插件按钮")
      return
    end
    DB.bagOpen = true
    bagPanel:Show()
    bagPanel.__shownAt = (GetTime and GetTime() or 0)
    local i
    for i = 1, #collected do
      local e = collected[i]
      if e.proxy then
        -- 只给还没取到真图标的条目补一次；不要每次都重扫所有纹理
        if not e.icon then ApplyProxyIcon(e) end
        if e.shown then e.proxy:Show() else e.proxy:Hide() end
      end
    end
  else
    DB.bagOpen = false
    bagPanel:Hide()
  end
end

local lastKeep = -999
local function KeepSaved()
  if not Minimap then return end
  local nowT = GetTime and GetTime() or 0
  local want = tonumber(DB.frameW) or 160
  local w = tonumber(Minimap:GetWidth())
  if want > 0 and w and math.abs(w - want) > 2 and nowT - lastKeep > 1 then
    lastKeep = nowT
    ApplyMapSizeHidden()
  end
  local z = tonumber(DB.zoom)
  local now = GetZoomLevel()
  if z and now and now ~= z then
    ApplySavedZoom()
  end
  -- 客户端读条后偶尔会把小地图摆回默认；位置按存档纠回来
  if AnchorMatches and not AnchorMatches()
    and not (U and U.IsDragging and U.IsDragging(Minimap)) then
    ApplyMapAnchor()
  end
end

-- 有些客户端会重新 Show/重挂小地图图标，定期压回去
local function Reassert()
  local i
  for i = 1, #collected do
    local e = collected[i]
    local b = e.btn
    if b and b.IsShown then
      local ok, shown = pcall(b.IsShown, b)
      if ok and shown and b.Hide then pcall(b.Hide, b) end
    end
  end
end

local function RestoreButtons()
  local i
  for i = 1, #collected do
    local e = collected[i]
    local b = e.btn
    if b then
      b:ClearAllPoints()
      if e.parent then b:SetParent(e.parent) end
      local j
      for j = 1, #e.points do
        local p = e.points[j]
        b:SetPoint(p[1], p[2], p[3], p[4], p[5])
      end
      if e.strata and b.SetFrameStrata then pcall(b.SetFrameStrata, b, e.strata) end
      if e.level and b.SetFrameLevel then pcall(b.SetFrameLevel, b, e.level) end
      if e.w and b.SetWidth then pcall(b.SetWidth, b, e.w) end
      if e.h and b.SetHeight then pcall(b.SetHeight, b, e.h) end
      if e.scale and b.SetScale then pcall(b.SetScale, b, e.scale) end
      if e.alpha and b.SetAlpha then pcall(b.SetAlpha, b, e.alpha) end
      if e.shown then b:Show() end
      if e.proxy then e.proxy:Hide() end
    end
  end
  collected = {}
  seen = {}
end

-- ---------- 收起 / 展开 ----------

local function ApplyCollapsed()
  if not root then return end
  if DB.collapsed then
    root:Hide()
    bagPanel:Hide()
    if cfgPanel then cfgPanel:Hide() end
    if holdTip then holdTip:Hide() end
    if Minimap and Minimap.Hide then Minimap:Hide() end
    btnToggle.lbl:SetText(L("展"))
  else
    root:Show()
    if Minimap and Minimap.Show then Minimap:Show() end
    if DB.bagOpen and #collected > 0 then
      bagPanel.__shownAt = (GetTime and GetTime() or 0)
      bagPanel:Show()
    else
      bagPanel:Hide()
    end
    btnToggle.lbl:SetText(L("收"))
  end
end

local function SetCollapsed(c)
  DB.collapsed = c and true or false
  ApplyCollapsed()
end

-- 小地图被客户端（或收起）隐藏时，边框/按钮/袋子一起藏，避免悬空
local function SyncMapVisibility()
  if not initDone or not Minimap then return end
  local shown = true
  if Minimap.IsShown then
    local ok, v = pcall(Minimap.IsShown, Minimap)
    shown = ok and v
  end
  if shown then
    if not DB.collapsed then
      if root then root:Show() end
      if btnToggle then btnToggle:Show() end
    end
  else
    if root then root:Hide() end
    if bagPanel then bagPanel:Hide() end
    if cfgPanel then cfgPanel:Hide() end
    if holdTip then holdTip:Hide() end
    if mapDrag then mapDrag:Hide() end
    -- 收起状态保留「展」按钮；客户端自己隐藏地图时连按钮一起藏
    if btnToggle and not DB.collapsed then btnToggle:Hide() end
  end
end

-- 大窗口（宏/角色/法术书等）打开时，侧边的 收/设/语/图 让开，别浮在窗口上面
local SIDE_WIN = { "MacroFrame", "CharacterFrame", "SpellBookFrame", "QuestLogFrame",
  "MerchantFrame", "BankFrame", "MailFrame", "TradeFrame", "GossipFrame",
  "TaxiFrame", "ItemTextFrame", "FriendsFrame", "TalentFrame", "PVPFrame",
  "PetStableFrame", "WorldMapFrame", "GuildFrame" }
local function RectOf(f)
  if not f or not f.GetLeft then return nil end
  local ok, l, r, t, b = pcall(function()
    return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom()
  end)
  if not ok or type(l) ~= "number" or type(r) ~= "number"
    or type(t) ~= "number" or type(b) ~= "number" then
    return nil
  end
  return l, r, t, b
end
-- 只有真正盖住小地图的窗口才让小地图让位（商人/银行这种不挡地图就别乱藏）
local function SysWinOpen()
  local base = root or Minimap
  local bl, br, bt, bb = RectOf(base)
  local i
  for i = 1, #SIDE_WIN do
    local f = _G[SIDE_WIN[i]]
    if f and f.IsShown then
      local ok, v = pcall(f.IsShown, f)
      if ok and v then
        local l, r, t, b = RectOf(f)
        if not l or not bl then return true end
        if not (r < bl or l > br or b > bt or t < bb) then return true end
      end
    end
  end
  return false
end
local sideBlocked
local function ApplySideBlocked()
  local list = { btnToggle, btnCfg, btnBag, btnVoice, btnSignal }
  local i
  if sideBlocked then
    for i = 1, #list do if list[i] then list[i]:Hide() end end
    if bagPanel then
      DB.bagOpen = false
      bagPanel:Hide()
    end
    -- 小地图本体和方形边框也一起让位，否则边框/时间会浮在窗口上
    if root then root:Hide() end
    if Minimap and Minimap.Hide then pcall(Minimap.Hide, Minimap) end
  else
    if Minimap and Minimap.Show then pcall(Minimap.Show, Minimap) end
    for i = 1, #list do if list[i] then list[i]:Show() end end
    SyncMapVisibility()
  end
end

-- ---------- 图标放回 ----------

local keepPanel, keepRows = nil, {}
local keepPage, keepPageTxt, keepPrev, keepNext = 1
local KEEP_PER = 8
local RefreshKeep

local function RestoreEntry(idx)
  local e = collected[idx]
  if not e then return end
  DB.keep = DB.keep or {}
  DB.keep[e.key] = true
  keptRefs[e.key] = e.btn
  seen[e.btn] = nil
  local b = e.btn
  if b then
    if b.Show then b:Show() end
    if e.alpha and b.SetAlpha then pcall(b.SetAlpha, b, e.alpha) end
  end
  if e.proxy then e.proxy:Hide() end
  table.remove(collected, idx)
  LayoutBag()
end

local function ToggleKeep(key)
  if DB.keep and DB.keep[key] then
    DB.keep[key] = nil
    local b = keptRefs[key] or _G[key]
    if b then
      seen[b] = nil
      if b.Show then b:Show() end
      remember(b)
    end
    LayoutBag()
  else
    local i
    for i = #collected, 1, -1 do
      if collected[i].key == key then
        RestoreEntry(i)
        break
      end
    end
  end
  if RefreshKeep then RefreshKeep() end
end
_G.AiBarMinimapToggleKeep = ToggleKeep

local function ShortName(n)
  n = tostring(n or "?")
  n = string.gsub(n, "Button$", "")
  n = string.gsub(n, "Frame$", "")
  if #n > 16 then n = string.sub(n, 1, 14) .. ".." end
  return n
end

-- 行按需创建：有多少图标就出多少行，最多每页 KEEP_PER 行
local function EnsureKeepRow(i)
  local row = keepRows[i]
  if row then return row end
  row = CreateFrame("Frame", nil, keepPanel)
  row:SetWidth(300)
  row:SetHeight(26)
  row:SetPoint("TOPLEFT", keepPanel, "TOPLEFT", 14, -52 - (i - 1) * 29)
  local ic = row:CreateTexture(nil, "ARTWORK")
  ic:SetWidth(18)
  ic:SetHeight(18)
  ic:SetPoint("LEFT", row, "LEFT", 0, 0)
  ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  row.icon = ic
  local t = row:CreateFontString(nil, "OVERLAY")
  t:SetFont(uiFont(), 11)
  t:SetPoint("LEFT", row, "LEFT", 26, 0)
  t:SetWidth(180)
  t:SetJustifyH("LEFT")
  t:SetTextColor(0.9, 0.87, 0.78)
  row.txt = t
  local b = mkButton("AiBarMinimapKeep" .. i, 62, 22, "放回", keepPanel)
  b:SetPoint("RIGHT", row, "RIGHT", 0, 0)
  b:SetScript("OnClick", function()
    if row.__key then ToggleKeep(row.__key) end
  end)
  row.btn = b
  keepRows[i] = row
  return row
end

-- 前置声明：BuildKeep 里的按钮回调会用到，声明晚了会变成 nil 全局（报错 attempt to call global）
local RefreshKeepRows
local function BuildKeep()
  if keepPanel then return end
  keepPanel = CreateFrame("Frame", "AiBarMinimapKeep", UIParent)
  keepPanel:SetWidth(330)
  keepPanel:SetHeight(300)
  keepPanel:SetFrameStrata("DIALOG")
  keepPanel:SetFrameLevel(20)
  keepPanel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  keepPanel:SetBackdrop({
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  keepPanel:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
  local bg = keepPanel:CreateTexture(nil, "BACKGROUND")
  bg:SetAllPoints(keepPanel)
  bg:SetTexture(UI_PANEL_BG[1], UI_PANEL_BG[2], UI_PANEL_BG[3], 0.98)

  local title = keepPanel:CreateFontString(nil, "OVERLAY")
  title:SetFont(uiFont(), 14)
  title:SetPoint("TOP", keepPanel, "TOP", 0, -12)
  title:SetText(L("放回的图标"))
  title:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
  local hint = keepPanel:CreateFontString(nil, "OVERLAY")
  hint:SetFont(uiFont(), 10)
  hint:SetPoint("TOP", title, "BOTTOM", 0, -2)
  hint:SetText(L("点「放回」显示到小地图，点「收回」重新收纳"))
  hint:SetTextColor(0.7, 0.65, 0.55)

  local all = mkButton(nil, 90, 26, "全部收回", keepPanel)
  all:SetPoint("BOTTOMLEFT", keepPanel, "BOTTOMLEFT", 14, 10)
  all:SetScript("OnClick", function()
    local keys, k = {}, nil
    for k in pairs(DB.keep or {}) do keys[#keys + 1] = k end
    local j
    for j = 1, #keys do ToggleKeep(keys[j]) end
    RefreshKeepRows()
  end)

  local close = mkButton(nil, 90, 26, "关闭", keepPanel)
  close:SetPoint("BOTTOMRIGHT", keepPanel, "BOTTOMRIGHT", -14, 10)
  close:SetScript("OnClick", function() keepPanel:Hide() end)

  keepPrev = mkButton(nil, 60, 22, "上一页", keepPanel)
  keepPrev:SetPoint("BOTTOMLEFT", keepPanel, "BOTTOMLEFT", 58, 44)
  keepPrev:SetScript("OnClick", function()
    keepPage = (keepPage or 1) - 1
    RefreshKeepRows()
  end)
  keepNext = mkButton(nil, 60, 22, "下一页", keepPanel)
  keepNext:SetPoint("BOTTOMRIGHT", keepPanel, "BOTTOMRIGHT", -58, 44)
  keepNext:SetScript("OnClick", function()
    keepPage = (keepPage or 1) + 1
    RefreshKeepRows()
  end)
  keepPageTxt = keepPanel:CreateFontString(nil, "OVERLAY")
  keepPageTxt:SetFont(uiFont(), 11)
  keepPageTxt:SetPoint("BOTTOM", keepPanel, "BOTTOM", 0, 49)
  keepPageTxt:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
  keepPrev:Hide()
  keepNext:Hide()
  keepPageTxt:Hide()

  keepPanel:Hide()
end

function RefreshKeepRows()
  if not keepPanel then return end
  local list = {}
  local i, e
  for i = 1, #collected do
    e = collected[i]
    list[#list + 1] = { key = e.key, restored = false, icon = e.icon }
  end
  for key in pairs(DB.keep or {}) do
    local found = false
    local j
    for j = 1, #list do
      if list[j].key == key then found = true; break end
    end
    if not found then
      local b = keptRefs[key]
      list[#list + 1] = { key = key, restored = true, icon = b and IconOf(b) or nil }
    end
  end
  local total = #list
  local pages = math.max(1, math.ceil(total / KEEP_PER))
  if keepPage > pages then keepPage = pages end
  if keepPage < 1 then keepPage = 1 end
  local first = (keepPage - 1) * KEEP_PER
  local shown = math.min(KEEP_PER, total - first)
  if shown < 0 then shown = 0 end
  local i
  for i = 1, shown do
    local d = list[first + i]
    local row = EnsureKeepRow(i)
    if d then
      row.__key = d.key
      row.txt:SetText(ShortName(d.key))
      if d.icon then
        row.icon:SetTexture(d.icon)
        row.icon:Show()
      else
        row.icon:Hide()
      end
      row.btn.lbl:SetText(L(d.restored and "收回" or "放回"))
      row:Show()
    end
  end
  for i = shown + 1, #keepRows do
    local row = keepRows[i]
    row.__key = nil
    row:Hide()
  end
  -- 面板高度跟着实际行数走，不再固定留 13 行空位
  keepPanel:SetHeight(128 + math.max(shown, 1) * 29)
  if keepPageTxt then
    if pages > 1 then
      keepPageTxt:SetText(keepPage .. "/" .. pages)
      keepPageTxt:Show()
      keepPrev:Show()
      keepNext:Show()
      if keepPage <= 1 then keepPrev:Hide() end
      if keepPage >= pages then keepNext:Hide() end
    else
      keepPageTxt:Hide()
      keepPrev:Hide()
      keepNext:Hide()
    end
  end
end
RefreshKeep = RefreshKeepRows

local function OpenKeep()
  BuildKeep()
  if cfgPanel then cfgPanel:Hide() end
  RefreshKeepRows()
  keepPanel:Show()
end

-- ---------- 配置面板 ----------

local function RefreshCfg()
  if not cfgPanel then return end
  if cfgAlphaTxt then cfgAlphaTxt:SetText(math.floor((DB.alpha or 1) * 100 + 0.5) .. "%") end
  if cfgTimeBtn then cfgTimeBtn.lbl:SetText(L(DB.showTime ~= false and "显示" or "隐藏")) end
  if cfgFontTxt then cfgFontTxt:SetText(tostring(math.floor((DB.fontSize or 12) + 0.5))) end
  if cfgFrameTxt then cfgFrameTxt:SetText(tostring(math.floor((DB.frameW or 160) + 0.5))) end
end

local function BuildCfg()
  if cfgPanel then return end
  cfgPanel = CreateFrame("Frame", "AiBarMinimapCfg", UIParent)
  cfgPanel:SetWidth(400)
  cfgPanel:SetHeight(340)
  cfgPanel:SetFrameStrata("DIALOG")
  cfgPanel:SetFrameLevel(50)
  cfgPanel:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  cfgPanel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  cfgPanel:SetBackdropColor(UI_PANEL_BG[1], UI_PANEL_BG[2], UI_PANEL_BG[3], UI_PANEL_BG[4])
  cfgPanel:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
  cfgPanel:Hide()

  local title = cfgPanel:CreateFontString(nil, "OVERLAY")
  title:SetFont(uiFont(), 20)
  title:SetPoint("TOP", cfgPanel, "TOP", 0, -14)
  title:SetText(L("小地图设置"))
  title:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])

  local function rowLabel(y, txt)
    local t = cfgPanel:CreateFontString(nil, "OVERLAY")
    t:SetFont(uiFont(), 16)
    t:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", 22, y)
    t:SetText(L(txt))
    t:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
    return t
  end

  local function rowValue(x, y)
    local t = cfgPanel:CreateFontString(nil, "OVERLAY")
    t:SetFont(uiFont(), 16)
    t:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", x, y)
    t:SetWidth(68)
    t:SetJustifyH("CENTER")
    t:SetTextColor(0.9, 0.87, 0.78)
    return t
  end

  local function small(x, y, text, fn)
    local b = mkButton(nil, 78, 34, text, cfgPanel)
    if b.lbl then b.lbl:SetFont(uiFont(), 24, "OUTLINE") end
    b:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", x, y)
    b:SetScript("OnClick", fn)
    return b
  end

  -- 大小 = 原「缩放 × 外框」合并，地图和外框共用这一个值
  rowLabel(-60, "大小")
  small(140, -55, "-", function()
    DB.frameW = math.floor((DB.frameW or 160) - 10 + 0.5)
    if DB.frameW < 120 then DB.frameW = 120 end
    ApplyMapSize()
    RefreshCfg()
  end)
  cfgFrameTxt = rowValue(226, -49)
  small(294, -55, "+", function()
    DB.frameW = math.floor((DB.frameW or 160) + 10 + 0.5)
    if DB.frameW > 400 then DB.frameW = 400 end
    ApplyMapSize()
    RefreshCfg()
  end)

  rowLabel(-114, "字号")
  small(140, -109, "-", function()
    DB.fontSize = math.floor((tonumber(DB.fontSize) or 12) - 1 + 0.5)
    if DB.fontSize < 9 then DB.fontSize = 9 end
    ApplyFont()
    RefreshCfg()
  end)
  cfgFontTxt = rowValue(226, -103)
  small(294, -109, "+", function()
    DB.fontSize = math.floor((tonumber(DB.fontSize) or 12) + 1 + 0.5)
    if DB.fontSize > 20 then DB.fontSize = 20 end
    ApplyFont()
    RefreshCfg()
  end)

  rowLabel(-168, "时间")
  cfgTimeBtn = mkButton(nil, 150, 34, "显示", cfgPanel)
  cfgTimeBtn:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", 140, -163)
  cfgTimeBtn:SetScript("OnClick", function()
    DB.showTime = not (DB.showTime ~= false)
    UpdateTime()
    RefreshCfg()
  end)

  rowLabel(-222, "图标")
  local keepBtn = mkButton(nil, 105, 34, "管理", cfgPanel)
  keepBtn:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", 140, -217)
  keepBtn:SetScript("OnClick", function() OpenKeep() end)
  local rescanBtn = mkButton(nil, 105, 34, "重扫", cfgPanel)
  rescanBtn:SetPoint("TOPLEFT", cfgPanel, "TOPLEFT", 250, -217)
  rescanBtn:SetScript("OnClick", function()
    local ok, err = pcall(function()
      ScanButtons(true)
      ScanAllFrames()
      LayoutBag()
    end)
    msg(ok and ("已重新扫描，当前收纳 " .. tostring(#collected) .. " 个") or ("扫描失败：" .. tostring(err)))
  end)

  local close = mkButton(nil, 110, 36, "关闭", cfgPanel)
  close:SetPoint("BOTTOM", cfgPanel, "BOTTOM", 0, 14)
  close:SetScript("OnClick", function() cfgPanel:Hide() end)
end
-- ---------- 主插件集成 ----------

ApplyMapAnchor = function()
  if not Minimap then return end
  local a = _G.AIbarDB and _G.AIbarDB.mapAnchor
  if type(a) == "table" and type(a[3]) == "number" and type(a[4]) == "number" then
    Minimap:ClearAllPoints()
    Minimap:SetPoint(a[1] or "BOTTOMLEFT", UIParent, a[2] or "BOTTOMLEFT", a[3], a[4])
    if a.v == nil then a.v = 2 end   -- 旧存档套用一次后也纳入位置纠正
  end
end

AnchorMatches = function()
  local a = _G.AIbarDB and _G.AIbarDB.mapAnchor
  if type(a) ~= "table" or a.v ~= 2 then return true end  -- 旧格式不强行纠正
  local pt, relf, rp, x, y = Minimap:GetPoint(1)
  if not pt then return false end
  return relf == UIParent and pt == a[1]
    and math.abs((x or 0) - a[3]) < 1 and math.abs((y or 0) - a[4]) < 1
end

-- 模块接口要用到后面才定义的函数，先声明
local Init, HideNatives, ResetAll

-- 移动模式：不要把手，直接在地图区域拖动；编辑模式交给主插件的金框抓取
local mapDrag
local function BuildMapHandle()
  if mapDrag or not root then return end
  mapDrag = CreateFrame("Button", "AIbarMapDrag", UIParent)
  mapDrag:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
  mapDrag:SetPoint("BOTTOMRIGHT", root, "BOTTOMRIGHT", 0, 0)
  mapDrag:SetFrameStrata("HIGH")
  mapDrag:SetFrameLevel(450)
  mapDrag:EnableMouse(true)
  mapDrag:Hide()
  if _G.AIbar and type(_G.AIbar.MakeDraggable) == "function" then
    _G.AIbar.MakeDraggable(Minimap, mapDrag, {
      canDrag = function()
        return _G.AIbarDB and _G.AIbarDB.move and not (_G.AIbar and _G.AIbar.tuneMode)
      end,
      drop = function(pt, relf, rp, x, y)
        if not _G.AIbarDB then return end
        local a = _G.AIbar and _G.AIbar.BakeAnchor and _G.AIbar.BakeAnchor(Minimap)
        if a then
          a.v = 2
          _G.AIbarDB.mapAnchor = a
        else
          _G.AIbarDB.mapAnchor = { pt, rp, x, y }
        end
        if _G.AIbar and _G.AIbar.Save then pcall(_G.AIbar.Save, true) end
      end,
    })
  end
end

local moduleOn = false

-- 模块开关的真实状态：主插件没加载时（独立版）按开启处理
local function WantModule()
  local d = _G.AIbarDB
  return not d or d.modMap ~= false
end

function _G.AIbarMinimapModule(on)
  on = on and true or false
  if on then
    if initDone and moduleOn then
      -- 已开启时只同步锚点和把手，不重复 Hide 原生框体（会触发客户端重排）
      if mapDrag and _G.AIbarDB and _G.AIbarDB.move and not (_G.AIbar and _G.AIbar.tuneMode) then
        mapDrag:Show()
      end
      return
    end
  elseif not initDone and not moduleOn then
    -- 本来就没接管过，不用还原
    return
  end
  moduleOn = on
  if on then
    if not initDone then
      if not DB then DB = _G.AiBarMinimapDB or {} end
      Init()
    else
      if root then root:Show() end
      if btnToggle then btnToggle:Show() end
      if AdoptSideFrames then AdoptSideFrames(); LayoutSide() end
      if ScanButtons then pcall(ScanButtons, true) end
      ApplyMapAnchor()
      ApplyMapSizeHidden()
      ApplySavedZoom()
      HideNatives()
      ApplyCollapsed()
    end
    if root and not mapDrag then BuildMapHandle() end
    if mapDrag then mapDrag:Hide() end
  else
    if mapDrag then mapDrag:Hide() end
    -- 必须看 initDone：初始化可能不是走本函数（登录事件），不能因为 moduleOn 还是 false 就跳过还原
    if initDone then ResetAll() end
  end
  if _G.AIbar and _G.AIbar.SaveSoon then pcall(_G.AIbar.SaveSoon) end
end

-- 把客户端底部的语音/信号按钮挂到左侧 收/设 下方
local function AdoptOne(f, idx)
  if not f or f.__aibarSideAdopted then return end
  local parent = UIParent
  if f.GetParent then
    local okp, p = pcall(f.GetParent, f)
    if okp and p then parent = p end
  end
  local e = { f = f, parent = parent, points = {}, scale = 1, w = 32, h = 32,
              strata = "MEDIUM", level = 1, shown = false }
  if f.GetScale then
    local ok, v = pcall(f.GetScale, f)
    if ok and v then e.scale = v end
  end
  if f.GetWidth then
    local ok, v = pcall(f.GetWidth, f)
    if ok and v then e.w = v end
  end
  if f.GetHeight then
    local ok, v = pcall(f.GetHeight, f)
    if ok and v then e.h = v end
  end
  if f.GetFrameStrata then
    local ok, v = pcall(f.GetFrameStrata, f)
    if ok and v then e.strata = v end
  end
  if f.GetFrameLevel then
    local ok, v = pcall(f.GetFrameLevel, f)
    if ok and v then e.level = v end
  end
  if f.IsShown then
    local ok, v = pcall(f.IsShown, f)
    if ok then e.shown = v and true or false end
  end
  if f.GetNumPoints then
    local n = 0
    pcall(function() n = f:GetNumPoints() or 0 end)
    local i
    for i = 1, n do
      local a1, a2, a3, a4, a5
      pcall(function() a1, a2, a3, a4, a5 = f:GetPoint(i) end)
      if a1 then e.points[#e.points + 1] = { a1, a2, a3, a4 or 0, a5 or 0 } end
    end
  end
  f.__aibarSideAdopted = true
  pcall(f.SetParent, f, root)
  if f.SetFrameStrata then pcall(f.SetFrameStrata, f, "MEDIUM") end
  if f.SetFrameLevel then pcall(f.SetFrameLevel, f, root:GetFrameLevel() + 3) end
  if f.SetScale then pcall(f.SetScale, f, 1) end
  adoptedSide[idx] = e
end

local function clickNative(b)
  if not b then return end
  -- 不要调原生 Click()：部分客户端的 Click 会走受保护/C++ 路径，代理点一下会闪退。
  -- 只转发它注册的 OnClick 脚本，并临时把 this 指回原生按钮。
  local fn
  if b.GetScript then
    local ok, v = pcall(b.GetScript, b, "OnClick")
    if ok and type(v) == "function" then fn = v end
  end
  if not fn then return end
  local oldThis = _G.this
  _G.this = b
  pcall(fn, b, "LeftButton")
  _G.this = oldThis
end

local function KillSide(f)
  if not f or sideKilled[f] then return end
  sideKilled[f] = true
  local A = _G.AIbar
  if A and type(A.Kill) == "function" then
    pcall(A.Kill, f)
    return
  end
  if f.Show and not f.__aibarOrigShow then f.__aibarOrigShow = f.Show end
  f.Show = function() end
  if f.Hide then pcall(f.Hide, f) end
end

local function ReviveSide()
  local A = _G.AIbar
  local f
  for f in pairs(sideKilled) do
    if A and type(A.Revive) == "function" then
      pcall(A.Revive, f)
    elseif f.__aibarOrigShow then
      f.Show = f.__aibarOrigShow
      f.__aibarOrigShow = nil
      pcall(f.Show, f)
    end
  end
  sideKilled = {}
end

HideSideNatives = function()
  local words = { "voice", "signal", "latency", "performance", "network" }
  local function own(f)
    if not f then return true end
    if root and (f == root or (f.GetParent and f:GetParent() == root)) then return true end
    return false
  end
  local function hideTexts(f)
    if not f.GetRegions then return end
    local fnm = f.GetName and f:GetName()
    if not fnm then return end
    local flow = string.lower(fnm)
    if not (string.find(flow, "voice", 1, true)
      or string.find(flow, "status", 1, true)
      or string.find(flow, "transmit", 1, true)) then return end
    local ok, regs = pcall(function() return { f:GetRegions() } end)
    if not ok then return end
    local i
    for i = 1, #regs do
      local r = regs[i]
      if r.GetObjectType then
        local ok2, kind = pcall(r.GetObjectType, r)
        if ok2 and kind == "FontString" and r.GetText then
          local ok3, t = pcall(r.GetText, r)
          if ok3 and type(t) == "string"
            and (string.find(t, "语音", 1, true) or string.find(string.lower(t), "voice", 1, true)) then
            pcall(r.Hide, r)
          end
        end
      end
    end
  end
  local function chk(f)
    if not f or own(f) then return end
    local nm = f.GetName and f:GetName()
    if nm then
      local low = string.lower(nm)
      if string.find(low, "aibar", 1, true) then return end
      -- 语音状态文字/提示框保持原样，不跟着图标一起藏
      if string.find(low, "status", 1, true) or string.find(low, "text", 1, true)
        or string.find(low, "prompt", 1, true) or string.find(low, "message", 1, true) then
        return
      end
      local i
      for i = 1, #words do
        if string.find(low, words[i], 1, true) then KillSide(f); return end
      end
    end
  end
  if not UIParent or not UIParent.GetChildren then return end
  hideTexts(UIParent)
  local ok, list = pcall(function() return { UIParent:GetChildren() } end)
  if not ok then return end
  local i
  for i = 1, #list do
    if not own(list[i]) then
      chk(list[i])
      if list[i].GetChildren then
        local ok2, kids = pcall(function() return { list[i]:GetChildren() } end)
        if ok2 then
          local j
          for j = 1, #kids do chk(kids[j]) end
        end
      end
    end
  end
end

AdoptSideFrames = function()
  if not root then return end
  voiceNative = _G.VoiceTransmitButton
  perfNative = _G.MainMenuBarPerformanceBarFrame or _G.MainMenuBarPerformanceBarFrameButton
  -- 永久压掉原生 Show，避免打开系统窗口时闪一秒
  if voiceNative then KillSide(voiceNative) end
  if perfNative then KillSide(perfNative) end
  if HideSideNatives then HideSideNatives() end
  -- 左侧保留自绘「语」和信号
  if btnVoice then btnVoice:Show() end
  if btnSignal then btnSignal:Show() end
end

LayoutSide = function()
  if not root then return end
  local base = tonumber(root:GetWidth()) or 160
  local sz = math.floor((base - 126) / 2)
  if sz > 38 then sz = 38 elseif sz < 16 then sz = 16 end
  if btnVoice then
    btnVoice:ClearAllPoints()
    btnVoice:SetPoint("TOPRIGHT", root, "TOPLEFT", -4, -84)
    btnVoice:SetWidth(sz)
    btnVoice:SetHeight(sz)
    btnVoice:Show()
  end
  if btnSignal then
    btnSignal:ClearAllPoints()
    btnSignal:SetPoint("TOPRIGHT", root, "TOPLEFT", -4, -84 - (sz + 4))
    btnSignal:SetWidth(sz)
    btnSignal:SetHeight(sz)
    btnSignal:Show()
  end
end

RestoreSide = function()
  if btnVoice then btnVoice:Hide() end
  if btnSignal then btnSignal:Hide() end
  ReviveSide()
  adoptedSide = {}
end

local function GetLatency()
  if type(GetNetStats) ~= "function" then return 0 end
  local ok, a, b, c, d = pcall(GetNetStats)
  if not ok then return 0 end
  local l1, l2 = tonumber(c) or 0, tonumber(d) or 0
  local lag = math.max(l1, l2)
  if lag <= 0 then lag = tonumber(b) or 0 end
  return lag
end

local function UpdateSignalColor()
  if not btnSignal then return end
  local lag = GetLatency()
  local col
  if lag <= 0 then
    col = { 0.55, 0.55, 0.55 }        -- 无数据：灰
  elseif lag < 150 then
    col = { 0.35, 0.9, 0.4 }          -- 绿
  elseif lag < 300 then
    col = { 1.0, 0.82, 0.25 }         -- 黄
  else
    col = { 1.0, 0.25, 0.25 }         -- 红
  end
  local i
  for i = 1, 3 do
    local t = btnSignal["bar" .. i]
    if t then t:SetTexture(col[1], col[2], col[3], 1) end
  end
end

local function TickVoicePopup(dt)
  voicePopupAcc = (voicePopupAcc or 0) + dt
  if voicePopupAcc < 0.5 then return end
  voicePopupAcc = 0
  local foundR, foundTxt
  local function scan(f)
    if not f or not f.GetRegions then return end
    if root and (f == root or (f.GetParent and f:GetParent() == root)) then return end
    local ok, regs = pcall(function() return { f:GetRegions() } end)
    if not ok then return end
    local i
    for i = 1, #regs do
      local r = regs[i]
      if r.GetObjectType and r.GetText then
        local ok2, kind = pcall(r.GetObjectType, r)
        local ok3, shown = pcall(r.IsShown, r)
        if ok2 and kind == "FontString" and ok3 and shown then
          local ok4, t = pcall(r.GetText, r)
          if ok4 and type(t) == "string" and #t > 0 and #t <= 40
            and (string.find(t, "语音", 1, true) == 1
              or string.find(string.lower(t), "voice", 1, true) == 1) then
            foundR, foundTxt = r, t
          end
        end
      end
    end
  end
  scan(UIParent)
  if UIParent and UIParent.GetChildren then
    local ok, list = pcall(function() return { UIParent:GetChildren() } end)
    if ok then
      local i
      for i = 1, #list do if not (root and list[i] == root) then scan(list[i]) end end
    end
  end
  if not foundR then
    voicePopupKey, voicePopupObj, voicePopupT = nil, nil, 0
    return
  end
  if foundTxt ~= voicePopupKey then
    voicePopupKey = foundTxt
    voicePopupT = 0
    local p = foundR.GetParent and foundR:GetParent()
    local hideObj = foundR
    if p and p ~= UIParent then
      local nm = p.GetName and p:GetName() or ""
      local okW, w = pcall(p.GetWidth, p)
      local okH, h = pcall(p.GetHeight, p)
      if not string.find(string.lower(nm), "chat", 1, true)
        and okW and okH and w and h and w <= 700 and h <= 140 then
        hideObj = p
      end
    end
    voicePopupObj = hideObj
  end
  voicePopupT = voicePopupT + 0.5
  -- 原生这条状态原本是短暂提示；我们只让它在屏幕上停 2 秒
  if voicePopupT >= 2.0 and voicePopupObj then
    pcall(voicePopupObj.Hide, voicePopupObj)
    voicePopupKey, voicePopupObj, voicePopupT = nil, nil, 0
  end
end

-- ---------- 初始化 ----------

local function Build()
  root = CreateFrame("Frame", "AiBarMinimapRoot", UIParent)
  root:SetFrameStrata("MEDIUM")
  root:SetFrameLevel(80)
  root:SetPoint("CENTER", Minimap, "CENTER", 0, 0)

  -- 只画边框，不挡地图
  skin = CreateFrame("Frame", "AiBarMinimapSkin", root)
  skin:SetAllPoints(root)
  skin:SetFrameLevel(root:GetFrameLevel() + 1)
  skin:SetBackdrop({
    bgFile = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = false, edgeSize = 12,
    insets = { left = 4, right = 4, top = 4, bottom = 4 },
  })
  skin:SetBackdropColor(0, 0, 0, 0)
  skin:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])

  -- 顶部区域名（压在方形地图上沿，不占额外屏幕空间）
  zoneFrame = CreateFrame("Frame", "AiBarMinimapZone", root)
  zoneFrame:SetPoint("TOPLEFT", root, "TOPLEFT", 0, 0)
  zoneFrame:SetPoint("TOPRIGHT", root, "TOPRIGHT", 0, 0)
  zoneFrame:SetHeight(20)
  zoneFrame:SetFrameLevel(root:GetFrameLevel() + 2)
  zoneText = zoneFrame:CreateFontString("AiBarMinimapZoneText", "OVERLAY")
  zoneText:SetFont(uiFont(), 12, "OUTLINE")
  zoneText:SetJustifyH("CENTER")
  zoneText:SetHeight(16)
  zoneText:SetPoint("CENTER", zoneFrame, "CENTER", 0, 0)
  zoneText:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])

  -- 收起/展开：放在外边左上，收起后仍留在原位
  btnToggle = mkButton("AiBarMinimapToggle", BTN, BTN, "收", UIParent)
  btnToggle:SetFrameStrata("MEDIUM")
  btnToggle:SetFrameLevel(root:GetFrameLevel() + 3)
  btnToggle:SetPoint("TOPRIGHT", root, "TOPLEFT", -4, 0)
  btnToggle:SetScript("OnClick", function() SetCollapsed(not DB.collapsed) end)

  -- 缩放 ±：放在时间两侧，外沿和地图边框对齐
  btnIn = mkButton("AiBarMinimapZoomIn", 34, 26, "+")
  btnIn:SetPoint("TOPRIGHT", root, "BOTTOMRIGHT", 0, -2)
  btnIn:SetScript("OnClick", function() Zoom(1) end)

  btnOut = mkButton("AiBarMinimapZoomOut", 34, 26, "-")
  btnOut:SetPoint("TOPLEFT", root, "BOTTOMLEFT", 0, -2)
  btnOut:SetScript("OnClick", function() Zoom(-1) end)

  -- 收容袋：外边左下
  -- 设置按钮：左侧一列
  btnCfg = mkButton("AiBarMinimapCfg", BTN, BTN, "设")
  btnCfg:SetBackdropColor(UI_SPECIAL_BG[1], UI_SPECIAL_BG[2], UI_SPECIAL_BG[3], UI_SPECIAL_BG[4])
  btnCfg:SetBackdropBorderColor(UI_SPECIAL_BORDER[1], UI_SPECIAL_BORDER[2], UI_SPECIAL_BORDER[3], UI_SPECIAL_BORDER[4])
  btnCfg:SetScript("OnEnter", function()
    btnCfg:SetBackdropColor(0.3, 0.26, 0.18, 1)
  end)
  btnCfg:SetScript("OnLeave", function()
    btnCfg:SetBackdropColor(UI_SPECIAL_BG[1], UI_SPECIAL_BG[2], UI_SPECIAL_BG[3], UI_SPECIAL_BG[4])
  end)
  btnCfg:SetPoint("TOP", btnToggle, "BOTTOM", 0, -4)

  btnBag = mkButton("AiBarMinimapBag", BTN, BTN, "图")
  btnBag:SetPoint("BOTTOMRIGHT", root, "BOTTOMLEFT", -4, 0)
  btnBag:SetScript("OnClick", function() SetBag(not DB.bagOpen) end)

  -- 语音按钮：隐藏原生，用可点击代理，避免重挂原生后点不动
  btnVoice = mkButton("AiBarMinimapVoice", 38, 38, "", root)
  btnVoice:SetFrameLevel(root:GetFrameLevel() + 3)
  btnVoice.lbl:SetText("")
  btnVoice.icon = btnVoice:CreateTexture(nil, "ARTWORK")
  btnVoice.icon:SetAllPoints(btnVoice)
  btnVoice.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  if _G.VoiceTransmitButton then
    local vi = IconOf(_G.VoiceTransmitButton)
    if vi then btnVoice.icon:SetTexture(vi); btnVoice.lbl:SetText("") end
  end
  if not btnVoice.icon:GetTexture() then btnVoice.lbl:SetText(L("语")) end
  local function PaintVoice(hover)
    if voiceOn then
      btnVoice:SetBackdropColor(0.14, 0.3, 0.14, 0.95)
      btnVoice:SetBackdropBorderColor(0.3, 0.95, 0.4, 1)
    elseif hover then
      btnVoice:SetBackdropColor(UI_BG_HOVER[1], UI_BG_HOVER[2], UI_BG_HOVER[3], UI_BG_HOVER[4])
      btnVoice:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
    else
      btnVoice:SetBackdropColor(UI_BG[1], UI_BG[2], UI_BG[3], UI_BG[4])
      btnVoice:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
    end
  end
  btnVoice:SetScript("OnClick", function()
    clickNative(voiceNative or _G.VoiceTransmitButton)
    voiceOn = not voiceOn
    PaintVoice(false)
  end)
  btnVoice:SetScript("OnEnter", function()
    PaintVoice(true)
    if not GameTooltip then return end
    GameTooltip:SetOwner(btnVoice, "ANCHOR_LEFT")
    GameTooltip:AddLine(L("语音"))
    GameTooltip:Show()
  end)
  btnVoice:SetScript("OnLeave", function()
    PaintVoice(false)
    if GameTooltip then GameTooltip:Hide() end
  end)

  voiceMsg = root:CreateFontString("AiBarMinimapVoiceMsg", "OVERLAY")
  voiceMsg:SetFont(uiFont(), 20, "OUTLINE")
  voiceMsg:SetPoint("RIGHT", btnVoice, "LEFT", -10, 0)
  voiceMsg:SetWidth(390)
  voiceMsg:SetJustifyH("RIGHT")
  voiceMsg:SetTextColor(1, 1, 1)
  voiceMsg:Hide()

  -- 静态信号按钮：保留原生按钮的点击/提示，但不跟延迟变色
  btnSignal = mkButton("AiBarMinimapSignal", 38, 38, "", root)
  btnSignal:SetFrameLevel(root:GetFrameLevel() + 3)
  btnSignal.lbl:SetText("")
  local bars = { 7, 11, 15 }
  local bi
  for bi = 1, 3 do
    local t = btnSignal:CreateTexture(nil, "ARTWORK")
    t:SetWidth(4)
    t:SetHeight(bars[bi])
    t:SetPoint("BOTTOM", btnSignal, "BOTTOM", (bi - 2) * 7, 6)
    t:SetTexture(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3], 1)
    btnSignal["bar" .. bi] = t
  end
  btnSignal:SetScript("OnClick", function() clickNative(perfNative) end)
  btnSignal:SetScript("OnEnter", function()
    if not GameTooltip then return end
    GameTooltip:SetOwner(btnSignal, "ANCHOR_LEFT")
    GameTooltip:AddLine(L("网络延迟"))
    local lag = GetLatency()
    GameTooltip:AddLine(string.format("%s: %s ms", L("延迟"), tostring(lag)))
    GameTooltip:Show()
  end)
  btnSignal:SetScript("OnLeave", function()
    if GameTooltip then GameTooltip:Hide() end
  end)

  timeBtn = CreateFrame("Button", "AiBarMinimapTime", root)
  timeBtn:SetWidth(90)
  timeBtn:SetHeight(22)
  timeBtn:SetFrameLevel(root:GetFrameLevel() + 4)
  timeBtn:SetPoint("TOP", root, "BOTTOM", 0, -2)
  local tt = timeBtn:CreateFontString(nil, "OVERLAY")
  tt:SetFont(uiFont(), 18, "OUTLINE")
  tt:SetJustifyH("CENTER")
  tt:SetPoint("CENTER", timeBtn, "CENTER", 0, 0)
  tt:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
  timeBtn.txt = tt
  holdTip = CreateFrame("Frame", "AiBarMinimapHoldTip", UIParent)
  holdTip:SetFrameStrata("DIALOG")
  holdTip:SetFrameLevel(20)
  holdTip:SetPoint("CENTER", root, "CENTER", 0, 0)
  holdTip:SetWidth(300)
  holdTip:SetHeight(40)
  local ht = holdTip:CreateFontString(nil, "OVERLAY")
  ht:SetFont(uiFont(), 22, "OUTLINE")
  ht:SetPoint("CENTER", holdTip, "CENTER", 0, 0)
  ht:SetTextColor(UI_GOLD[1], UI_GOLD[2], UI_GOLD[3])
  holdTip.txt = ht
  holdTip:Hide()
  timeHeld = nil
  timeBtn:SetScript("OnMouseDown", function() timeHeld = GetTime() end)
  timeBtn:SetScript("OnMouseUp", function()
    timeHeld = nil
    timeServer = false
    if holdTip then holdTip:Hide() end
    UpdateTime()
  end)

  -- 设置按钮回调
  btnCfg:SetScript("OnClick", function()
    local ok, err = pcall(function()
      if cfgPanel and cfgPanel:IsShown() then
        cfgPanel:Hide()
      else
        BuildCfg()
        cfgPanel:Show()
        RefreshCfg()
      end
    end)
    if not ok then msg("设置面板打开失败：" .. tostring(err)) end
  end)

  bagPanel = CreateFrame("Frame", "AiBarMinimapBagPanel", root)
  bagPanel:SetWidth(12 + 4 * 36)
  bagPanel:SetHeight(48)
  bagPanel:SetFrameLevel(root:GetFrameLevel() + 2)
  bagPanel:SetBackdrop({
    bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
    tile = true, tileSize = 16, edgeSize = 10,
    insets = { left = 3, right = 3, top = 3, bottom = 3 },
  })
  bagPanel:SetBackdropColor(UI_PANEL_BG[1], UI_PANEL_BG[2], UI_PANEL_BG[3], UI_PANEL_BG[4])
  bagPanel:SetBackdropBorderColor(UI_BORDER[1], UI_BORDER[2], UI_BORDER[3], UI_BORDER[4])
  -- 左移让开左侧「收/设/语」竖排按钮（按钮宽 38，右缘在 -4，原来 -34 会压住 8px）
  bagPanel:SetPoint("BOTTOMRIGHT", root, "BOTTOMLEFT", -52, 0)
  -- 展开 5 秒后自动收起，避免一直占着屏幕；每次重新打开重新计时
  bagPanel:SetScript("OnShow", function()
    bagPanel.__shownAt = (GetTime and GetTime() or 0)
  end)
  bagPanel:SetScript("OnUpdate", function()
    if not bagPanel:IsShown() then bagPanel.__shownAt = nil return end
    local t0 = bagPanel.__shownAt
    if not t0 then bagPanel.__shownAt = (GetTime and GetTime() or 0) return end
    if ((GetTime and GetTime() or 0) - t0) >= 5 then
      bagPanel.__shownAt = nil
      DB.bagOpen = false
      bagPanel:Hide()
    end
  end)
  bagPanel:Hide()

  ApplySize()
  BuildMapHandle()
  AdoptSideFrames()
  LayoutSide()
  if UpdateSignalColor then UpdateSignalColor() end
end

local function ApplySquare()
  if not Minimap then return end
  local ok = pcall(function() Minimap:SetMaskTexture(MASK_SQUARE) end)
  if not ok then
    msg("这个客户端不支持方形遮罩，小地图仍为圆形")
  end
end

HideNatives = function()
  hideNative(MinimapBorder)
  hideNative(MinimapBorderTop)
  hideNative(MinimapBackdrop)
  hideNative(MinimapZoneText)
  hideNative(MinimapZoomIn)
  hideNative(MinimapZoomOut)
  hideNative(MinimapToggleButton)
  hideNative(GameTimeFrame)
  if HideSideNatives then HideSideNatives() end
end

Init = function()
  if initDone then return end
  if not Minimap then return end
  initDone = true
  DB = DB or _G.AiBarMinimapDB or {}
  DB.collapsed = DB.collapsed and true or false
  DB.bagOpen = false   -- 每次重载/登录都从收起状态开始
  DB.alpha = tonumber(DB.alpha) or 1
  DB.showTime = DB.showTime ~= false
  DB.frameW = tonumber(DB.frameW) or 160
  if not DB.v2 then
    -- 老版本默认 210，这里一次性迁到新默认 160
    if DB.frameW == 210 then DB.frameW = 160 end
    DB.bagOpen = false
    DB.v2 = true
  end
  -- 合并旧“缩放”到尺寸：只迁一次，之后 mapScale 恒为 1
  local msOld = tonumber(DB.mapScale) or 1
  if msOld ~= 1 then
    DB.frameW = math.floor(DB.frameW * msOld + 0.5)
    DB.mapScale = 1
  end
  if DB.frameW < 120 then DB.frameW = 120 elseif DB.frameW > 400 then DB.frameW = 400 end
  DB.fontSize = tonumber(DB.fontSize) or 12
  if type(DB.keep) ~= "table" then DB.keep = {} end
  DB.mapW = tonumber(Minimap:GetWidth()) or 140
  _G.AiBarMinimapDB = DB

  BuildAddonPrefixes()
  ApplySquare()
  if not nativePoints and Minimap.GetNumPoints then
    nativePoints = {}
    local np = Minimap:GetNumPoints() or 0
    local ni
    for ni = 1, np do
      local a1, a2, a3, a4, a5 = Minimap:GetPoint(ni)
      if a1 then nativePoints[#nativePoints + 1] = { a1, a2, a3, a4 or 0, a5 or 0 } end
    end
  end
  if nativeZoom == nil then nativeZoom = GetZoomLevel() end
  if not nativeW then nativeW = tonumber(Minimap:GetWidth()) end
  if not root then Build() end
  ApplyMapAnchor()
  ApplyMapSizeHidden()
  ApplySavedZoom()
  ApplyFont()
  ApplyAlpha()
  UpdateTime()
  ScanButtons(true)
  HideNatives()
  sizeFixT = 6
  UpdateZone()
  ApplyCollapsed()

  -- 第三方插件常在登录后 1~2 秒才把按钮挂上小地图：补扫两次，之后不再轮询
  scanT, scanLeft = 0, 2
end

local function RefreshSettings()
  if not DB then return end
  DB.frameW = tonumber(DB.frameW) or 160
  if not DB.v2 then
    -- 老版本默认 210，这里一次性迁到新默认 160
    if DB.frameW == 210 then DB.frameW = 160 end
    DB.bagOpen = false
    DB.v2 = true
  end
  -- 合并旧“缩放”到尺寸：只迁一次，之后 mapScale 恒为 1
  local msOld = tonumber(DB.mapScale) or 1
  if msOld ~= 1 then
    DB.frameW = math.floor(DB.frameW * msOld + 0.5)
    DB.mapScale = 1
  end
  if DB.frameW < 120 then DB.frameW = 120 elseif DB.frameW > 400 then DB.frameW = 400 end
  DB.fontSize = tonumber(DB.fontSize) or 12
  DB.alpha = tonumber(DB.alpha) or 1
  DB.showTime = DB.showTime ~= false
  if type(DB.keep) ~= "table" then DB.keep = {} end
  if initDone then
    if type(DB.mapW) ~= "number" then
      DB.mapW = tonumber(Minimap and Minimap:GetWidth()) or 140
    end
    ApplyMapSize()
    ApplySavedZoom()
    ApplyAlpha()
    ApplyFont()
    UpdateTime()
  end
end

-- ---------- 事件 ----------

local ev = CreateFrame("Frame", "AiBarMinimapEvents", UIParent)
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
ev:SetScript("OnEvent", function(self, event, arg1)
  event = event or _G.event
  arg1 = arg1 or _G.arg1
  if event == "ADDON_LOADED" then
    if arg1 and string.lower(arg1) == string.lower(ADDON) then
      DB = _G.AiBarMinimapDB or {}
      _G.AiBarMinimapDB = DB
      RefreshSettings()
    elseif initDone then
      BuildAddonPrefixes()
      warm = 0.5
    end
  elseif event == "PLAYER_LOGIN" then
    if not DB then DB = _G.AiBarMinimapDB or {} end
    -- 走模块入口，让 moduleOn 与实际显示保持一致（否则模块页第一次关不掉）
    AIbarMinimapModule(WantModule())
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- 模块关着时绝不能在这里偷偷 Init：登录/读条后小地图会自己冒出来
    AIbarMinimapModule(WantModule())
    if initDone then
      HideNatives()
      ApplyMapAnchor()
      ApplyMapSize()
      ApplySavedZoom()
      ApplyCollapsed()
      UpdateZone()
      Reassert()
      -- 进世界只扫小地图/UIParent 树；全量 EnumerateFrames 留给登录和显式重扫，避免切图卡顿
      ScanButtons(true)
      sizeFixT = 6
      scanT, scanLeft = 0, 2
    end
  elseif event == "UI_SCALE_CHANGED" or event == "DISPLAY_SIZE_CHANGED" then
    if initDone then ApplyMapSizeHidden(); ApplySavedZoom() end
  else
    if initDone then
      UpdateZone()
      ApplyMapSizeHidden()
      ApplySavedZoom()
    end
  end
end)

local reT, clockT, warm = 0, 0, 0
local sigT = 0
local sideT = 0
ev:SetScript("OnUpdate", function(self, dt)
  if not initDone then return end
  -- 这个客户端的测试桩/部分环境不给 dt，用 arg1 兜底
  dt = dt or _G.arg1 or 0
  TickVoicePopup(dt)
  -- 跟随小地图自身显隐：地图被客户端藏掉时，边框和按钮不能留在屏幕上
  if Minimap then
    local ms = true
    if Minimap.IsShown then
      local ok, v = pcall(Minimap.IsShown, Minimap)
      ms = ok and v
    end
    if ms ~= lastMapShown then
      lastMapShown = ms
      SyncMapVisibility()
    end
  end
  sigT = sigT + dt
  if sigT >= 1 then
    sigT = 0
    if UpdateSignalColor then UpdateSignalColor() end
  end
  -- 每 0.25 秒看一次大窗口：打开就藏侧边按钮，关了就恢复
  sideT = sideT + dt
  if sideT >= 0.25 then
    sideT = 0
    local blocked = SysWinOpen()
    if blocked ~= sideBlocked then
      sideBlocked = blocked
      ApplySideBlocked()
    end
  end
  -- 加载后 6 秒内快速盯住尺寸：客户端一改回原生大小就立刻拉回来
  if sizeFixT > 0 then
    sizeFixT = sizeFixT - dt
    sizeFixAcc = sizeFixAcc + dt
    if sizeFixAcc >= 0.2 then
      sizeFixAcc = 0
      local w = Minimap and tonumber(Minimap:GetWidth()) or 0
      if w and w > 0 and math.abs(w - (tonumber(DB.frameW) or 160)) > 0.5 then
        ApplyMapSizeHidden()
      end
      if HideSideNatives then HideSideNatives() end
      if AnchorMatches and not AnchorMatches()
        and not (U and U.IsDragging and U.IsDragging(Minimap)) then
        ApplyMapAnchor()
      end
    end
  end
  if scanLeft > 0 then
    scanT = scanT + dt
    if scanT >= 1 then
      scanT = 0
      scanLeft = scanLeft - 1
      ScanButtons()
    end
    return
  end
  if warm > 0 then
    warm = warm - dt
    if warm <= 0 then
      ScanButtons(true)
      ApplySavedZoom()
      HideNatives()
    end
  end
  if timeHeld and not timeServer and GetTime() - timeHeld >= 0.5 then
    timeServer = true
    UpdateTime()
    if holdTip then
      holdTip.txt:SetText(L("服务器时间") .. "  " .. fmtServer())
      holdTip:Show()
    end
  end
  clockT = clockT + dt
  if clockT >= 2 then
    clockT = 0
    UpdateTime()
  end
  reT = reT + dt
  if mapDrag then
    if _G.AIbarDB and _G.AIbarDB.move and not (_G.AIbar and _G.AIbar.tuneMode) then
      mapDrag:Show()
    else
      mapDrag:Hide()
    end
  end
  if reT >= 2 then
    reT = 0
    Reassert()
    HideNatives()
    KeepSaved()
  end
end)

-- ---------- 命令 ----------

ResetAll = function()
  RestoreButtons()
  restoreNative()
  if RestoreSide then RestoreSide() end
  if Minimap then
    if Minimap.SetMaskTexture then pcall(Minimap.SetMaskTexture, Minimap, MASK_ROUND) end
    if Minimap.SetAlpha then pcall(Minimap.SetAlpha, Minimap, 1) end
    local nw2 = tonumber(nativeW) or tonumber(DB and DB.mapNativeW) or 140
    if Minimap.SetWidth then pcall(Minimap.SetWidth, Minimap, nw2) end
    if Minimap.SetHeight then pcall(Minimap.SetHeight, Minimap, nw2) end
    -- 回到接管前的位置和视野
    if nativePoints and #nativePoints > 0 and Minimap.SetPoint then
      Minimap:ClearAllPoints()
      local pi
      for pi = 1, #nativePoints do
        local a = nativePoints[pi]
        pcall(Minimap.SetPoint, Minimap, a[1], a[2], a[3], a[4], a[5])
      end
    end
    if nativeZoom and Minimap.SetZoom then pcall(Minimap.SetZoom, Minimap, nativeZoom) end
    if Minimap.Show then Minimap:Show() end
  end
  for _, b in pairs(keptRefs) do
    if b and b.Show then pcall(b.Show, b) end
  end
  keptRefs = {}
  if DB then
    DB.keep = nil
    DB.bagOpen = false
  end
  if bagPanel then bagPanel:Hide() end
  if keepPanel then keepPanel:Hide() end
  if root then root:Hide() end
  if btnToggle then btnToggle:Hide() end
  if cfgPanel then cfgPanel:Hide() end
  if holdTip then holdTip:Hide() end
  if mapDrag then mapDrag:Hide() end
  initDone = false
  msg("已恢复原生小地图，/reload 可重新接管")
end

local function OnSlash(msgIn)
  msgIn = string.lower(msgIn or "")
  local cmd, arg = string.match(msgIn, "^(%S*)%s*(.*)$")
  if cmd == "" then
    msg("/amm bag 收纳袋｜/amm cfg 设置｜/amm zip 收起｜/amm scale 180 大小｜/amm alpha 80 透明度｜/amm keep 放回图标｜/amm rescan 重扫图标｜/amm font 14 字号｜/amm reset 恢复原生；长按时间看服务器")
  elseif cmd == "bag" then
    if not initDone then msg("插件还没完成初始化") return end
    SetBag(not DB.bagOpen)
  elseif cmd == "zip" or cmd == "hide" then
    if not initDone then msg("插件还没完成初始化") return end
    SetCollapsed(true)
  elseif cmd == "show" or cmd == "open" then
    if not initDone then msg("插件还没完成初始化") return end
    SetCollapsed(false)
  elseif cmd == "cfg" then
    if not cfgPanel then BuildCfg() end
    cfgPanel:Show()
    RefreshCfg()
  elseif cmd == "time" then
    DB = DB or _G.AiBarMinimapDB or {}
    DB.showTime = not (DB.showTime ~= false)
    UpdateTime()
    msg(DB.showTime and "已显示时间" or "已隐藏时间")
  elseif cmd == "scale" then
    local n = tonumber(arg)
    if n and n >= 120 and n <= 400 then
      DB = DB or _G.AiBarMinimapDB or {}
      DB.frameW = n
      if initDone then ApplyMapSize() end
      msg("尺寸 " .. n)
    else
      msg("用法：/amm scale 180（120-400）")
    end
  elseif cmd == "rescan" then
    ScanButtons(true)
    ScanAllFrames()
    LayoutBag()
    msg("已重新扫描，当前收纳 " .. tostring(#collected) .. " 个")
  elseif cmd == "keep" then
    OpenKeep()
  elseif cmd == "alpha" then
    local n = tonumber(arg)
    if n and n >= 20 and n <= 100 then
      DB = DB or _G.AiBarMinimapDB or {}
      DB.alpha = math.floor(n + 0.5) / 100
      if initDone then ApplyAlpha() end
      msg("透明度 " .. n .. "%")
    else
      msg("用法：/amm alpha 80（20-100）")
    end
  elseif cmd == "font" then
    local n = tonumber(arg)
    if n and n >= 9 and n <= 20 then
      DB = DB or _G.AiBarMinimapDB or {}
      DB.fontSize = math.floor(n + 0.5)
      if initDone then ApplyFont() end
      msg("字号 " .. DB.fontSize)
    else
      msg("用法：/amm font 14（9-20）")
    end
  elseif cmd == "frame" then
    local n = tonumber(arg)
    if n and n >= 120 and n <= 400 then
      DB = DB or _G.AiBarMinimapDB or {}
      DB.frameW = n
      if initDone then ApplySize() end
      msg("外框边长 " .. n)
    else
      msg("用法：/amm frame 240（120-400）")
    end
  elseif cmd == "fit" then
    if DB then DB.frameW = nil end
    if initDone then ApplySize() end
    msg("已按当前地图重算外框")
  elseif cmd == "diag" then
    local z = GetZoomLevel()
    local ms = Minimap and Minimap.GetEffectiveScale and Minimap:GetEffectiveScale()
    msg(string.format("zoom=%s setZoom=%s 全局=%s 地图=%sx%s 缩放=%s 外框=%s 已收=%d",
      tostring(z), tostring(Minimap and Minimap.SetZoom ~= nil),
      type(_G.Minimap_ZoomIn), tostring(Minimap and Minimap:GetWidth()),
      tostring(Minimap and Minimap:GetHeight()), tostring(ms),
      tostring(DB and DB.frameW), #collected))
    local i, names = 1, {}
    while i <= #collected and i <= 8 do
      local nm = collected[i].btn.GetName and collected[i].btn:GetName()
      names[#names + 1] = nm or "?"
      i = i + 1
    end
    if #names > 0 then msg("收纳：" .. table.concat(names, ", ")) end
  elseif cmd == "reset" then
    ResetAll()
  else
    msg("不认识的命令：" .. cmd)
  end
end

SLASH_AIBARMINIMAP1 = "/amm"
SlashCmdList["AIBARMINIMAP"] = OnSlash
