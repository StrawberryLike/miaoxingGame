class_name TechData
# v1.1 经济深化：猫铃铛科技树（每局重置的局内研究）

const TECHS := {
	"discount": {"name": "鱼干打折研究", "desc": "商店费用 -10%/级", "max_level": 3, "cost": [1, 2, 3]},
	"recruit": {"name": "招募达人", "desc": "刷新费 -1/级", "max_level": 2, "cost": [1, 2]},
	"scratch": {"name": "猫抓板", "desc": "全队攻速 +5%/级", "max_level": 3, "cost": [1, 2, 3]},
	"bell": {"name": "招财铃", "desc": "利息 ×1.5", "max_level": 1, "cost": [2]},
	"night": {"name": "夜视", "desc": "第 1-5 波全队攻击 +10%", "max_level": 1, "cost": [1]},
	"mint": {"name": "猫薄荷狂热", "desc": "技能伤害 +15%", "max_level": 1, "cost": [2]},
}

const TECH_ORDER := ["discount", "recruit", "scratch", "bell", "night", "mint"]


static func cost(id: String, next_level: int) -> int:
	var costs: Array = TECHS[id]["cost"]
	return int(costs[next_level - 1])


static func effects(id: String, level: int) -> Dictionary:
	var fx: Dictionary = {}
	match id:
		"discount":
			fx["shop_discount_pct"] = 0.10 * level
		"recruit":
			fx["refresh_discount"] = level
		"scratch":
			fx["atk_spd_pct"] = 0.05 * level
		"bell":
			fx["interest_mult"] = 1.5
		"night":
			fx["night_atk_pct"] = 0.10
		"mint":
			fx["skill_dmg_pct"] = 0.15
	return fx


static func display_name(id: String) -> String:
	return TECHS[id]["name"]
