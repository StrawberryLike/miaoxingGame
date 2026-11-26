# scripts/item_data.gd —— 玩具装备数据（v0.7）
# 6 件玩具 × 白/蓝/紫三品质；每猫 1 件（已拍板 Q3）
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
	return {
		"id": id,
		"name": conf["name"],
		"tier": tier,
		"stat": conf["stat"],
		"value": conf["vals"][tier],
		"side": conf.get("side", {}),
	}

static func label(item: Dictionary) -> String:
	var s: String = "%s·%s" % [TIER_NAMES[item["tier"]], item["name"]]
	return s
