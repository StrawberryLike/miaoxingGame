# GDD v0.8 实施清单 —— 猫咖 meta + 领养解锁 + 图鉴页

> 状态：✅ 已完成交付（2026-11-26 晚） ｜ 依据：GDD v3 第 8/9 章 + 5.1 图鉴池 ｜ 日期：2026-11-26
> 工作流：文档拍板 → 动代码（拍板前不动 v0.8 代码）
> 定案：用户 19:12「可以，继续做吧」→ Q1/Q2/Q3/Q4 全部按推荐（Q1 结算÷10 / Q2 换猫下场 / Q3 客人 MVP / Q4 主菜单三入口）。
> 实现：31ab950 数据层（20 用例）→ 7d05067 接入（读档/设施 buff/图鉴池/结算入账+客人/图鉴页/猫咖页/换猫面板）→ 79e0df6 截图 QA。三档基线：full 满胜 15 波 / skills 第 10 波灭 / passive 第 5 波灭。新增设计：猫咖开业自带看板猫 huzi+huajuan（图鉴池=首发3+看板2+领养）。

## 1. 一句话目标

把「局内赢鱼干」接到「局外开猫咖」：结算入账 → 猫咖领养新猫（进图鉴池）→ 建设施 → 下一局更强。加上图鉴页，让「收集全品种」成为看得见的长线目标。

## 2. 范围

**v0.8 含**：
1. 主菜单三入口（开始游戏 / 猫咖 / 图鉴）
2. 局外存款：每局结算鱼干按比例存入（换算方式见待拍板 Q1）
3. 领养系统：12 只新猫按档位领养 → 进图鉴池（局内商店只从图鉴池抽）
4. 设施 5 个（猫爬架/鱼池/豪华猫窝/招牌/逗猫棒套餐），buff 接入局内
5. 图鉴页：15 猫展示（几何占位+名字+档案+已领养+星数）
6. 存档 JSON（user://save.json）：存款/已领养/设施等级/图鉴星数
7. 客人系统 MVP：每局结束 1 位随机客人 + 喜好条件 + 鱼干奖励（见待拍板 Q3）

**v0.8 不含**：换猫下场（待拍板 Q2）、真猫美术（v0.9）、背景音乐（v1.0 前）、新猫品种扩充（v1.0 后 DLC 池）。

## 3. 核心设计

### 3.1 局外经济

- 结算：局内结束（胜或负）时 `入账 = 鱼干 ÷ 10`（方案 A，见 Q1）。
- 领养费（局外存款）：N 田园猫 100（虎子/奶盖/花卷）、SR 品种猫 300（芝麻/灰灰/无毛/雪球/圆圆/咖啡/小短腿）、SSR 600（狮子王/雪狮）。
- 节奏估算：一局约 3000 鱼干 → 入账 300 ≈ 领 1 只 SR 或 3 只 N；SSR 攒 2 局。

### 3.2 设施（5 个，各 1-3 级，鱼干消耗递增）

| 设施 | 效果 | Lv1 / Lv2 / Lv3 花费 | 效果增幅 |
|---|---|---|---|
| 猫爬架 | 局内咖位上限 +1 | 150 / 400 / 900 | +1/+1/+1（初始 3 → 最高 6） |
| 鱼池 | 局内鱼干获取 +10% | 200 / 500 / 1000 | +10%/+10%/+10% |
| 豪华猫窝 | 开局随机带 1 件白装 | 250 / 600 / 1200 | 1/2/3 件（升品率 30%/30%） |
| 招牌 | 商店刷新费 -1 | 300 / 700 / 1400 | -1/-1/-1（下限 1） |
| 逗猫棒套餐 | 全队开局攻击 +5% | 350 / 800 / 1500 | +5%/+5%/+5% |

### 3.3 图鉴池与局内商店接入

- `图鉴池 = 首发三猫 + 已领养集合`（首发三猫默认已领养）。
- 局内商店 `roll_slots(pool = 图鉴池)`——**v0.6 起卡池已参数化**，只需 main_td 改为传入图鉴池（shop_logic 无需改）。

### 3.4 图鉴页

- 15 猫九宫格（或 5×3）：每格=几何色块头像（沿用 cat_unit._draw 配色）+名字+稀有度框。
- 点击猫 → 档案卡：定位/毛色/体型/技能名/来源故事（cat_data desc 已有）。
- 状态三态：未领养（黑白剪影+名字「？？？」+领养费提示）/已领养（彩色+图鉴故事）/已抽过（+星数显示）。

### 3.5 客人系统 MVP

- 每局结束随机 1 位客人（文艺青年/程序员/老奶奶/小学生/健身教练 5 款，几何简笔画）。
- 喜好条件（拥有即触发）：文艺青年想看布偶（已领养云朵）→ +40 存款；程序员想摸黑猫（夜瞳）→ +30；老奶奶爱三花（花卷）→ +30；小学生想看无毛（无毛）→ +50；健身教练想看大猫（狮子王）→ +80。
- 未满足显示「下次再来」；满足后该客人冷却 5 局。

### 3.6 存档

- 文件 user://save.json，字段：`{money, adopted:[], facilities:{}, stars:{}, guest_cd:{}, games_played}`。
- 启动时加载；结算/领养/建设施/升星时保存。损坏/不存在 → 新档。

## 4. 文件改动清单

| 文件 | 动作 |
|---|---|
| scenes/main_menu.tscn + scripts/main_menu.gd | ✅ v0.9 已实现（main_td.gd 内建菜单层，含 Logo/开始/灰置图鉴/灰置猫咖）；v0.8 只需激活两按钮 |
| scenes/cat_cafe.tscn + scripts/cat_cafe.gd | 新建：猫咖界面（领养/设施/客人） |
| scenes/encyclopedia.tscn + scripts/encyclopedia.gd | 新建：图鉴页 |
| scripts/meta_data.gd（class_name MetaData） | 新建：存档读写/领养/设施/客人/结算换算（纯逻辑可单测） |
| scripts/main_td.gd | 接入：启动读存档（设施 buff/咖位/图鉴池）、_end_game 结算入账、开局玩具/攻击 buff |
| project.godot | 主场景改 main_menu.tscn（菜单「开始」切到 main_td.tscn） |
| tools/test_meta.gd | 新建：存档 round-trip/领养/设施/客人/换算单测 |

## 5. 数据结构（meta_data.gd 核心接口）

```gdscript
class_name MetaData
const SAVE_PATH := "user://save.json"
const ADOPT_COST := {"N": 100, "SR": 300, "SSR": 600}
const FACILITIES := {  # id: {name, cost:[l1,l2,l3], desc}
  "cat_tree": {...}, "fish_pond": {...}, "cozy_den": {...},
  "sign": {...}, "catnip_set": {...},
}
static func load_save() -> Dictionary
static func save_game(s: Dictionary) -> void
static func convert_fish(in_run_fish: int) -> int   # 结算换算（Q1 决定 ÷10 还是其他）
static func try_adopt(s: Dictionary, cat_id: String) -> Dictionary  # {ok, reason, cost}
static func try_upgrade(s: Dictionary, fac_id: String) -> Dictionary
static func pool(s: Dictionary) -> Array   # 图鉴池 = 首发三猫 + adopted
static func roll_guest(s: Dictionary) -> Dictionary  # 客人+条件判定
static func facility_buffs(s: Dictionary) -> Dictionary  # → 局内起始 buff
```

## 6. 验证计划

1. tools/test_meta.gd 单测：存档 round-trip / 领养扣款与入池 / 设施升级花费 / 换算 / 客人条件与冷却。
2. 局内接入验证：设施 buff 生效（咖位+1、鱼干+10%、开局玩具、刷新费-1、攻击+5%）；图鉴池=已领养集合（未领养猫不出现）。
3. headless 完整局回归（AUTO_MODE=full）+ 结算入账打印。
4. 两次启动验证存档持久化。

## 7. 待拍板 4 问

- **Q1 局外换算**：A. 结算 ÷10 入账（推荐，节奏 1-2 局领 1 只）还是 B. 鱼干全额通用但领养费 ×10？
- **Q2 换猫下场**：咖位满时商店抽到新猫的替换交互，v0.8 一起做（推荐，阵容管理闭环）还是 v0.8.1 补？
- **Q3 客人系统**：v0.8 就上 MVP（推荐，猫咖有「人味」）还是后延到 v0.8.1？
- **Q4 主菜单**：加主菜单三入口（推荐）还是保持「双击直接开局、结算后进猫咖」？
