# AiBar 交接文档

更新：2026-11-29 · 版本 **1.0.7** · 代码提交 `cd8b0b4`（本地领先已发布版本若干修复）

## 1. 项目

WoW 1.12（Interface 11200）触屏动作条插件，给 Android 端 Azeroth/Emberveil 类客户端用。
插件名 `AIbar`，文件夹必须叫 `AIbar`；`/ab` 打开配置面板，`/abc` 查看命令帮助。

## 2. 当前状态

- 版本号：**1.0.7**（`AIbar.toc` 与面板标题一致）
- 面板：4 标签页（动作条 / 资源条 / 施法条 / 模块），底栏 首次安装 / ZH / EN / 关闭
- 「微调模式」已改名「**编辑模式**」，分组标题「编辑」
- 编辑模式布局：米字型，5/10/20/40 围在方向键四角，行距 30
- 背包整理：整理按钮（跟随背包/可拖动/双击确认）、整理设置面板、`/abc sort*` 命令
- 独立检测插件 `AIbarProbe`（`/aip ...`），与主插件分开打包

## 3. 文件

```
/root/workspace/
  AIbar.lua          主插件（~6800 行 Lua 5.1）
  AIbar.toc          清单：Interface 11200 / Version 1.0.7 / SavedVariables AIbarDB, AIbarDBC
  tex/*.tga          边框、职业图标、标记、读条等
  AIbarProbe/        检测插件（AIbarProbe.lua/.toc）
  stub.lua           自检桩
  selftest.lua       自检（22 项）
  test-layout.lua    布局模拟
  README.md          对外说明
```

## 4. 构建 / 验证

```bash
cd /root/workspace
luac5.1 -p AIbar.lua        # 语法
lua5.1 selftest.lua         # 必须「通过 22 项，失败 0 项」
lua5.1 /tmp/fuzz.lua        # 400 次随机点击（脚本在 /tmp，重装系统会丢）
```

打包（**只有用户说“打包/发包”才执行**）：

```bash
rm -rf /tmp/pack && mkdir -p /tmp/pack/AIbar/tex
cp AIbar.lua AIbar.toc /tmp/pack/AIbar/ && cp tex/*.tga /tmp/pack/AIbar/tex/
chmod -R a+rX /tmp/pack
rm -f /sdcard/Download/DSH-Go/AiBar-1.0.7.zip
(cd /tmp/pack && zip -qrD /sdcard/Download/DSH-Go/AiBar-1.0.7.zip AIbar)
cp /sdcard/Download/DSH-Go/AiBar-1.0.7.zip /sdcard/Download/DSH-Go/1.0.7/
md5sum /sdcard/Download/DSH-Go/AiBar-1.0.7.zip
```

检测插件单独打包：

```bash
mkdir -p /tmp/probe/AIbarProbe && cp AIbarProbe/* /tmp/probe/AIbarProbe/
(cd /tmp/probe && zip -qrD /sdcard/Download/DSH-Go/AIbarProbe.zip AIbarProbe)
```

## 5. 命令

主插件 `/abc`：
- `skin` 背景开关 / `move` 移动模式 / `pc` 平台模式 / `chatbar` 聊天快捷栏 / `lock` 技能锁定
- `lang zh|en|auto`
- `sort` 整理背包 / `bag N` 背包筛选 / `keep N` 保留格 / `bags` 查看设置 / `sortdbg` 整理统计
- `rt` 恢复默认（清空 AIbarDB/DBC 后按首装重建）
- `np` 姓名版 CVar 值 / `np on` 强制打开
- `light all|on|<模块>` 分项开关（`core` 可停主循环，二分排查用）
- `help`

检测插件 `/aip`：`arrow`（找小地图/世界地图箭头对象）、`np`、`frame 名字`、`sortdbg`、`bags`、`help`

## 6. 关键实现点

- `U.NUDGE`：16 个可调对象；整理 = 13，职业标/聊天/标记 = 14/15/16
- 编辑模式：`U.tuneMode`、`U.tuneSelect`、catch 框、名称标签（层级与各自框体一致）
- 面板 `OnHide` 会退出编辑模式并 `U.Save(true)`；`U.SyncPanel` 刷新按钮态
- 存档：账号级 `AIbarDB` + 角色级 `AIbarDBC` + 镜像表，`U.Restore` 取 seq 最大者；`KEYS` 白名单
- 首装分支：先写 `DB.bars`/`DB.icon=72` 再 `ApplyDefaultLayout`，1.5 秒后 `layoutRefresh` 再排一次
- 整理：`U.BagSortBags` 按已装备背包（不看 IsShown）+ `sortSkipBags` 过滤；`plan` 从背包1依次填充；保留格冻结；炉石固定第1格；每次点按内部最多 8 轮收敛
- 职业栏：仅 WARRIOR/ROGUE/DRUID 显示；其它职业连原生 `ShapeshiftBarFrame` 一起隐藏
- 施法条模块关：`U.Unkill` 原生条（不主动 Show）+ 隐藏自己两条 + 主循环兜底
- 动作条模块关：`U.Unkill` ActionButton/Extra/MainMenuBar，并显示 MainMenuBar（工具栏在其中）
- 模块重开：`U.lastSig = nil` 强制 `layout()`，否则格子全叠在屏幕底部中间
- 轮盘：覆盖 `LeftThumbstick.Hide` 时**必须兼容点调用**（`self` 可能为 nil），否则会打断聊天输入框初始化

## 7. 已知问题 / 待验证

1. **背包打开时保留轮盘 + 聊天输入框可用**：最新做法是拦截 `Hide`（兼容点调用、输入框显示时放行）。用户正在测试，是否两个需求同时成立未确认。
2. 首次进潜行卡顿：已做登录后预加载第 7 页图标、补刷 6→2、模块关闭时跳过潜行刷新；`MainMenuBar` 不再整体隐藏（会带走客户端工具栏），是否仍卡未确认。
3. 小地图/世界地图箭头放大：检测到 `MinimapArrowFrame` 只是外壳，引擎绘制，插件缩放无效；方案已暂停。
4. 聊天/表情宏冷却：做过又按要求撤回，未保留。
5. 1.0.7 已发布，但本地代码比发布资产新（若再次发布需同步 tag 与资产）。

## 8. 发布 / 上传

- 仓库：`Hxy572/AiBar`，token 在 `/root/.aibar-token`
- **只有用户明确说“上传”才推**
- `git push` 走 github.com:443 经常网络失败，可重试；`api.github.com` / `uploads.github.com` 通常可达
- 替换发布资产：先 `DELETE /repos/.../releases/assets/{id}`（返回 204 无 body），再 `POST https://uploads.github.com/repos/Hxy572/AiBar/releases/{id}/assets?name=...`
- 发布 1.0.7：release id `461837118`

## 9. 用户偏好（务必遵守）

- 中文、简短；先给结论
- **不要自动打包**，不要自动上传
- 大改动先讲方案 / 先给示意图，确认后再写
- 覆盖/退回前先备份旧包（用户要求过）
- 改功能前先讲清逻辑，避免“试一版看一版”
- 不喜欢插件干扰客户端原生行为（关模块要彻底还原原生）

## 10. 环境

- proot Ubuntu，无可用沙箱后端：bash 一律用 `danger-full-access` 并写一句理由
- 手机存储 `/sdcard`；产出放 `/sdcard/Download/DSH-Go/`
- 没有 curl，网络请求用 python3 urllib
