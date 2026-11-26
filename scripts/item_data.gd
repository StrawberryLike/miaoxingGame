# scripts/item_data.gd —— 玩具装备数据（v1.2 词条版）
# 6 件玩具 × 白/蓝/紫三品质；每猫 1 件（已拍板 Q3）；掉落随机附词条（Q1：白1/蓝1/紫2）
class_name ItemData
extends RefCounted

# stat 键与 cat_unit 的 buff/属性键对齐：atk_spd_pct / cd_pct / regen / range_pct / dmg_reduce_pct / atk_pct
const ITEMS := {
	"doumaobang": {"name": "逗猫棒", "stat": "atk_spd_pct", "vals": [0.10, 0.15, 0.20]},
	"lingdang": {"name": "铃铛", "stat": "cd_pct", "vals": [-0.08, -0.12, -0.16]},
	"xiaoyugan": {"name": "小鱼干罐头", "stat": "regen", "vals": [1, 2, 3]},
	"maoxianqiu": {"name": "毛线球", "stat": "range_pct", "vals": [0.15, 0.25, 0.35]},
	"zhixiang": {"name": "纸箱", "stat": "dmg_reduce_pct", "vals": [0.08, 0.12, 0.16]},
	"maobohe": {"name": "猫薄荷", "stat": "atk_pct", "vals": [0.15, 0.25, 0.35], "side": {"atk_spd_pct": -0.10}},
}
const TIER_NAMES := {0: "白", 1: "蓝", 2: "紫"}
const TIER_WEIGHTS := [0.60, 0.30, 0.10]

# v1.2 词条池（stat 键 + 三品质数值）
const SUFFIX_POOL := {
	"baoji": {"name": "暴击利爪", "stat": "crit_pct", "vals": [0.05, 0.10, 0.15]},
	"xunjie": {"name": "迅捷", "stat": "atk_spd_pct", "vals": [0.06, 0.10, 0.15]},
	"yuanshi": {"name": "远视", "stat": "range_pct", "vals": [0.10, 0.15, 0.20]},
	"lengque": {"name": "冷却缩减", "stat": "cd_pct", "vals": [-0.08, -0.12, -0.16]},
	"zhaocai": {"name": "招财", "stat": "fish_pct", "vals": [0.10, 0.15, 0.20]},
	"shixue": {"name": "嗜血", "stat": "lifesteal", "vals": [1, 2, 3]},
	"xingyun": {"name": "幸运", "stat": "bell_pct", "vals": [2.0, 3.0, 4.0]},
	"jianren": {"name": "坚韧", "stat": "hp_pct", "vals": [0.10, 0.15, 0.20]},
	"pojia": {"name": "破甲", "stat": "pierce_pct", "vals": [0.10, 0.20, 0.30]},
	"lingqiao": {"name": "灵巧", "stat": "move_spd_pct", "vals": [0.10, 0.15, 0.20]},
}
# 每品质词条条数（Q1 定案：白1/蓝1/紫2）
const SUFFIX_COUNT := [1, 1, 2]
# 洗练费（Q2 定案）
const REROLL_COST := 20

static func roll(rng: RandomNumberGenerator, force_tier := -1) -> Dictionary:
	var tier := force_tier
	if tier < 0:
		var roll_v: float = rng.randf()
		if roll_v < TIER_WEIGHTS[0]:
			tier = 0
		elif roll_v < TIER_WEIGHTS[0] + TIER_WEIGHTS[1]:
			tier = 1
		else:
			tier = 2
	var id: String = ITEMS.keys()[rng.randi_range(0, ITEMS.size() - 1)]
	var conf: Dictionary = ITEMS[id]
	var suffixes: Array = _roll_suffixes(rng, tier, [])
	return {
		"id": id,
		"name": conf["name"],
		"tier": tier,
		"stat": conf["stat"],
		"value": conf["vals"][tier],
		"side": conf.get("side", {}),
		"suffixes": suffixes,
	}

# 洗练：保留原词条二选一（Q5）——roll 新词条后，每条旧词条 vs 新词条按品质留一个
static func reroll_suffixes(rng: RandomNumberGenerator, item: Dictionary) -> Array:
	var old: Array = item.get("suffixes", [])
	var fresh: Array = _roll_suffixes(rng, item["tier"], old)
	var kept: Array = []
	for i in range(fresh.size()):
		if rng.randf() < 0.5 and i < old.size():
			kept.append(old[i])
		else:
			kept.append(fresh[i])
	return kept

static func _roll_suffixes(rng: RandomNumberGenerator, tier: int, exclude: Array) -> Array:
	var keys: Array = SUFFIX_POOL.keys()
	var out: Array = []
	var n: int = SUFFIX_COUNT[tier]
	for i in range(n):
		var k: String = keys[rng.randi_range(0, keys.size() - 1)]
		out.append({"id": k, "name": SUFFIX_POOL[k]["name"], "stat": SUFFIX_POOL[k]["stat"], "value": SUFFIX_POOL[k]["vals"][tier]})
	return out

# 洗练后：n 条新词条里每格 50% 留旧（old[i]），否则用新（fresh[i]）
static func label(item: Dictionary) -> String:
	var s: String = "%s·%s" % [TIER_NAMES[item["tier"]], item["name"]]
	for suf in item.get("suffixes", []):
		var v: float = suf["value"]
		var vs: String = ("%+d%%" % int(v * 100)) if absf(v) < 1.0 else ("%+d" % int(v))
		s += " +%s%s" % [suf["name"], vs]
	return s
