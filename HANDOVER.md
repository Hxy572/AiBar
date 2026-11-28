# AiBar 交接文档

更新：2026-11-28 · 当前代码提交 `5e1d588`（1.0.6 已重发）

## 1. 项目是什么

WoW 1.12（Interface 11200）触屏动作条插件，给 Android 端 Emberveil 客户端用。
插件名 `AIbar`，文件夹必须叫 `AIbar`，命令 `/ab` 打开配置，`/abc` 看帮助。

## 2. 当前状态（重要）

- 版本：**1.0.6**（TOC 内写死，不要随手改）
- 面板：**4 标签页**（动作条/资源条/施法条/模块），语言键在底栏
- 宠物条：**原生宠物条**，自绘宠物条代码已全部删除
- 面板重做、微调模式、全英文、启动/贴图优化已合入 1.0.6

## 3. 文件结构

```
/root/workspace/
  AIbar.lua        主代码（约 5900 行，Lua 5.1）
  AIbar.toc        清单（Interface 11200 / Version 1.0.6 / SavedVariables AIbarDB, AIbarDBC）
  tex/*.tga        边框、职业图标、标记等贴图
  selftest.lua     自检（22 项）
  stub.lua         自检用 WoW API 桩
  test-layout.lua  布局模拟
  README.md        说明
  aibar/           历史测试副本（不用管）
```

## 4. 构建 / 验证

```bash
cd /root/workspace
luac5.1 -p AIbar.lua          # 语法
lua5.1 selftest.lua           # 应输出「通过 22 项，失败 0 项」
```

打包（打完必须检查包内文件权限，否则游戏读不到 TOC、插件列表不显示）：

```bash
chmod 644 AIbar.lua AIbar.toc
rm -rf /tmp/pack && mkdir -p /tmp/pack/AIbar/tex
cp AIbar.lua AIbar.toc /tmp/pack/AIbar/ && cp tex/*.tga /tmp/pack/AIbar/tex/
chmod -R a+rX /tmp/pack/AIbar
rm -f /sdcard/Download/DSH-Go/AiBar-1.0.6.zip
(cd /tmp/pack && zip -qrD /sdcard/Download/DSH-Go/AiBar-1.0.6.zip AIbar)
unzip -l /sdcard/Download/DSH-Go/AiBar-1.0.6.zip | head   # 确认结构 AIbar/AIbar.toc
```

游戏内安装路径：`Interface/AddOns/AIbar/AIbar.toc`（不要多套一层目录）。

## 5. GitHub

- 仓库：https://github.com/Hxy572/AiBar
- `main` 分支 = 本仓库 master 推送
- 发布：https://github.com/Hxy572/AiBar/releases/tag/1.0.6
  - 资产：`AiBar-1.0.6.zip`、`AiBar.zip`
  - 直链：https://github.com/Hxy572/AiBar/releases/download/1.0.6/AiBar-1.0.6.zip
- 令牌：`/root/.aibar-token`（40 位 PAT，**不要打印、不要提交**）
- 本地 `.git/config` 的 remote URL 里内嵌了令牌，交接或开源前务必去掉：

```bash
cd /root/workspace
git remote set-url origin https://github.com/Hxy572/AiBar.git
```

- 上传流程（令牌从文件读，别贴到终端历史里）：

```bash
TOKEN=$(cat /root/.aibar-token)
git push origin master:main
# 发布资产用 GitHub REST API：
#   1) POST /repos/Hxy572/AiBar/releases  (tag_name=版本号)
#   2) POST <upload_url>?name=AiBar-1.0.6.zip
#   3) 若标签指向旧提交，PATCH /repos/Hxy572/AiBar/git/refs/tags/<tag> force=true
```

- 注意：github.com:443 偶尔连不上（api.github.com 正常），push 失败重试即可。

## 6. 代码约定（踩过的坑）

- Lua 5.1，**单个 chunk 最多 200 个 local**。已多次触顶，新增顶层表/函数一律挂到 `U.*`，不要加 local。
- 客户端 `GetTime()` 不可靠：节拍用 ticker 的 dt 累加到 `U.now`，别直接依赖 GetTime。
- `GetLeft/GetBottom` 在部分情况不可靠：避免用它们做位置判定，尽量按存档坐标计算。
- 贴图/字体串**没有 `SetScale`**：调用前判断 `obj.SetScale`，否则会弹红字。
- 框体类型可能是 `userdata`，遍历 `_G` 时必须 `type(v)=="table" or type(v)=="userdata"`，否则对数字全局取索引会崩。
- 存档白名单在 `KEYS`（约第 50 行）：**新增任何持久化字段必须加进 KEYS**，否则重登丢失（历史上多次因此出 bug）。
- 坐标锚点统一用 `BOTTOMLEFT` 存绝对坐标；`RIGHT/TOP` 锚点偏移是负数，别拿 `-100` 当越界阈值。
- 事件/动画：`MakeDraggable` 会覆盖 `OnMouseDown/OnMouseUp`，动画脚本要**在 MakeDraggable 之后**再挂。
- 原生宠物条：曾经自绘过，问题很多（点击、方框、层级），最终**删掉自绘、恢复原生**；要再动先想清楚。

## 7. 已完成功能（当前版本）

- 4 条动作条（bar1 跟随姿态页 1–12，其余固定 13–48）
- 资源条（能量/连击/自己/目标/宠物/碎片）、施法条、职业条、跳跃/目标快捷按钮（RL）
- 聊天快捷栏（说/喊/会/队/团/数字/骰/设），可隐藏
- 标记条、飘字、背包/邮件增强相关联动
- 配置面板：4 页（动作条/资源条/施法条/模块），全页统一 4 列网格（14/98/182/266，宽 80），参数数值右对齐贴 -/+；ZH/EN 语言键在底部（首次安装与关闭之间），「其他」页已删除
  - 「动作条」页 = 基本（背板/锁定技能/重置位置）+ 布局（选条 + 四项参数 + 显示第2/3/4条）
  - 「资源条」页 = 显示（背景/锁定/仅战斗）+ 模块（7 个模块键选一）+ 调节区四行（缩放 / 高度 / 宽度 / 透明度，各带 −+）+ 右列四键（启 / 文 / 上 / 下，逐行对齐）
  - 「施法条」页 = 上排（自己施法条 / 目标施法条 / 预览，预览两条一起）+ 宽高（跟随所选）+ 下排（重置位置 / 锁定 / 反转）
  - 「模块」页 = 模块开关（12 个，含 跳跃/目标）+ 微调：平时只有 解锁移动 / 微调模式；开模式后每个可点组件都浮名字牌（选中的更大更亮），选中项套加粗金边（TOOLTIP 层、向内覆盖），面板里展开 3×3 十字格（四角步进 5/10/20/40，四边方向键，中间当前对象），屏幕正中显示 40px 的「微调模式…」提示
- 窗口检测（打开背包/技能书等隐藏聊天栏）—— 名单式，不做泛化扫描
- 自检 22 项

## 8. 已知问题 / 待办

1. 面板按钮多、无分组（这次尝试优化但效果不好已全部回退，需求仍成立：常用/高级分组）
2. 跨姿态页的 bar1 与固定槽 2/3/4 表现不同，用户曾疑惑"不同步"
3. GitHub 源码与发布包一致，但历史提交较乱，勿逐条对照
4. 上传前记得检查包内权限 644
5. 微调模式只能点屏幕上看得见的组件：没启用的第2/3/4条、跳/目等要先在模块开关里打开；职业标要目标框在屏幕上（无徽标时退到目标框本体）

## 9. 交付物位置

- 线上包：https://github.com/Hxy572/AiBar/releases/tag/1.0.6
- 本地包：`/sdcard/Download/DSH-Go/AiBar-1.0.6.zip`（MD5 `20ad6db6849fa8de2f429786042d3484`）
- 旧包：`/sdcard/Download/DSH-Go/AiBar-1.0.0.zip`
- 备份标签：`aibar-1.0.6-petbar`（含自绘宠物条的最后一版，仅备查）
