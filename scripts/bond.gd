# scripts/bond.gd —— 羁绊计算（纯逻辑，可独立测试）
# 数值来源：GDD_v3 第 6.1 节「基础三系」
# 输入：上阵猫 id 数组；输出：聚合加成 + 激活明细
class_name BondSystem

# 三系 × 四标签 × 档位(2/4) → 效果字典
# 效果键：atk_pct 攻击% / atk_spd_pct 攻速% / hp_pct 生命% / regen 每秒回血
#        cd_pct 冷却% (负数=缩短) / dmg_reduce_pct 减伤% / crit_pct 暴击%
#        boss_dmg_pct 对Boss伤害% / move_spd_pct 移速% / slow_on_hit 攻击附带减速
const BONDS := {
	"role": {
		"hunter": {
			2: {"atk_pct": 0.15},
			4: {"atk_pct": 0.15, "slow_on_hit": true},
		},
		"guardian": {
			2: {"hp_pct": 0.20},
		},
		"healer": {
			2: {"regen": 1},
		},
		"mystic": {
			2: {"cd_pct": -0.15},
		},
	},
	"coat": {
		"warm": {2: {"atk_spd_pct": 0.10}},
		"cool": {2: {"dmg_reduce_pct": 0.10}},
		"dark": {2: {"atk_pct": 0.10}},
		"multi": {2: {"crit_pct": 0.10}},
	},
	"size": {
		"big": {2: {"boss_dmg_pct": 0.20}},
		"small": {2: {"cd_pct": -0.10}},
		"normal": {2: {"move_spd_pct": 0.10}},
	},
}

# 中文描述模板：{系名}×{标签名} {档位}只
const BOND_DESCS := {
	"role.hunter.2": "猎手×2：攻击+15%",
	"role.hunter.4": "猎手×4：攻击+15%+攻击附带减速",
	"role.guardian.2": "守护×2：生命+20%",
	"role.healer.2": "治愈×2：全体每秒回 1 血",
	"role.mystic.2": "玄学×2：技能冷却-15%",
	"coat.warm.2": "暖色×2：攻速+10%",
	"coat.cool.2": "冷色×2：受击减伤 10%",
	"coat.dark.2": "深色×2：攻击+10%",
	"coat.multi.2": "花色×2：暴击率+10%",
	"size.big.2": "大个子×2：对 Boss 伤害+20%",
	"size.small.2": "小个子×2：技能冷却-10%",
	"size.normal.2": "匀称×2：移速+10%",
}

# roster: Array[String]（猫 id）；cats: CatData.CATS（默认直接引用）
static func compute(roster: Array, cats: Dictionary = {}) -> Dictionary:
	if cats.is_empty():
		cats = load("res://scripts/cat_data.gd").CATS
	var active: Array = []
	var effects := {}
	# 统计每个标签的上阵数量
	for system in ["role", "coat", "size"]:
		var counts := {}
		for cat_id in roster:
			if not cats.has(cat_id):
				continue
			var tag: String = cats[cat_id][system]
			counts[tag] = counts.get(tag, 0) + 1
		# 触发档位（2 档为基础，hunter 额外 4 档）
		for tag in counts:
			var n: int = counts[tag]
			var table: Dictionary = BONDS[system][tag]
			if n >= 4 and table.has(4):
				_apply(active, effects, "%s.%s.4" % [system, tag], table[4])
			elif n >= 2 and table.has(2):
				_apply(active, effects, "%s.%s.2" % [system, tag], table[2])
	return {"active": active, "effects": effects}

static func _apply(active: Array, effects: Dictionary, key: String, adds: Dictionary) -> void:
	active.append(key)
	for k in adds:
		if typeof(adds[k]) == TYPE_FLOAT or typeof(adds[k]) == TYPE_INT:
			effects[k] = effects.get(k, 0.0) + adds[k]
		else:
			effects[k] = adds[k]  # bool 等非数值直接覆盖
