# scripts/bond.gd —— 羁绊计算（纯逻辑，可独立测试）
# 数值来源：GDD_v3 第 6.1 基础三系 + 6.2 梗羁绊（13 个，用户全留）
# 输入：上阵猫 id 数组；输出：聚合加成 + 激活明细
# v0.7：新增 MEME_BONDS 梗羁绊（cats 组合 / rarity / coat 标签三种条件）
class_name BondSystem

# ── 基础三系 × 四标签 × 档位(2/4) → 效果字典 ──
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

# ── 13 个梗羁绊（v0.7 全量实现，Q3 定案全留）──
# 条件三种：cats=指定猫组合 / rarity=稀有度数量 / coat=毛色标签数量
# 效果键新增：heal_pct 治疗+% / fish_pct 鱼干+% / shop_refresh_pct 刷新费%（负数=减）
#          night_atk_pct 夜间攻击% / normal_dmg_pct 对普通鼠伤害% / enemy_slow_pct 老鼠移速-%
const MEME_BONDS := {
	"meme.feizhai": {"cats": ["daju", "huihui", "naigai"], "need": 3, "effects": {"hp_pct": 0.25}, "desc": "肥宅快乐组：大橘+灰灰+奶盖，全队生命+25%"},
	"meme.baimao": {"cats": ["yunduo", "xueqiu", "xueshi"], "need": 3, "effects": {"heal_pct": 0.5}, "desc": "白毛三剑客：云朵+雪球+雪狮，治疗+50%"},
	"meme.zhaocai": {"cats": ["huajuan", "daju"], "need": 2, "effects": {"fish_pct": 0.2}, "desc": "招财猫：花卷+大橘，鱼干+20%"},
	"meme.liulang": {"rarity": "N", "need": 4, "effects": {"atk_spd_pct": 0.2}, "desc": "流浪猫联盟：≥4 田园猫，攻速+20%"},
	"meme.mingmen": {"rarity": "SR", "need": 3, "effects": {"shop_refresh_pct": -0.5}, "desc": "名门猫舍：≥3 品种猫，刷新费-50%"},
	"meme.anye": {"cats": ["yetong", "huzi", "naigai"], "need": 3, "effects": {"night_atk_pct": 0.15}, "desc": "暗夜三杰：夜瞳+虎子+奶盖，夜间波次攻击+15%"},
	"meme.dakuaitou": {"cats": ["shiziwang", "xueshi"], "need": 2, "effects": {"boss_dmg_pct": 0.3}, "desc": "大块头联盟：狮子王+雪狮，对 Boss 伤害+30%"},
	"meme.duantui": {"cats": ["xiaoduantui", "yuanyuan", "zhima"], "need": 3, "effects": {"cd_pct": -0.2}, "desc": "短腿特攻：小短腿+圆圆+芝麻，技能冷却-20%"},
	"meme.shuishen": {"cats": ["yunduo", "huihui", "yuanyuan"], "need": 3, "effects": {"regen": 1}, "desc": "睡神三猫：云朵+灰灰+圆圆，全体每秒回 1 血"},
	"meme.bushu": {"cats": ["huzi", "zhima", "kafei"], "need": 3, "effects": {"normal_dmg_pct": 0.3}, "desc": "捕鼠世家：虎子+芝麻+咖啡，对普通鼠伤害+30%"},
	"meme.changmao": {"cats": ["yunduo", "xueqiu", "xueshi", "shiziwang"], "need": 3, "effects": {"enemy_slow_pct": 0.1}, "desc": "长毛拖把：≥3 长毛猫，老鼠移速-10%"},
	"meme.juse": {"coat": "warm", "need": 3, "effects": {"fish_pct": 0.15}, "desc": "橘色海洋：≥3 暖色猫，鱼干+15%"},
	"meme.gaoleng": {"cats": ["yetong", "shiziwang", "xueshi"], "need": 3, "effects": {"atk_pct": 0.15}, "desc": "高冷天团：夜瞳+狮子王+雪狮，攻击+15%"},
}

# 基础三系中文描述模板：{系名}×{标签名} {档位}只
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

# 梗羁绊描述（展示用，直接取 MEME_BONDS[key]["desc"]）
static func meme_desc(key: String) -> String:
	return MEME_BONDS.get(key, {}).get("desc", key)

# roster: Array[String]（猫 id）；cats: CatData.CATS（默认直接引用）
static func compute(roster: Array, cats: Dictionary = {}) -> Dictionary:
	if cats.is_empty():
		cats = load("res://scripts/cat_data.gd").CATS
	var active: Array = []
	var effects := {}
	# ── 基础三系 ──
	for system in ["role", "coat", "size"]:
		var counts := {}
		for cat_id in roster:
			if not cats.has(cat_id):
				continue
			var tag: String = cats[cat_id][system]
			counts[tag] = counts.get(tag, 0) + 1
		for tag in counts:
			var n: int = counts[tag]
			var table: Dictionary = BONDS[system][tag]
			if n >= 4 and table.has(4):
				_apply(active, effects, "%s.%s.4" % [system, tag], table[4])
			elif n >= 2 and table.has(2):
				_apply(active, effects, "%s.%s.2" % [system, tag], table[2])
	# ── 梗羁绊 ──
	var cats_owned := {}
	var rarity_counts := {}
	var coat_counts := {}
	for cat_id in roster:
		if not cats.has(cat_id):
			continue
		cats_owned[cat_id] = true
		var rar: String = cats[cat_id]["rarity"]
		rarity_counts[rar] = rarity_counts.get(rar, 0) + 1
		var ct: String = cats[cat_id]["coat"]
		coat_counts[ct] = coat_counts.get(ct, 0) + 1
	for key in MEME_BONDS:
		var m: Dictionary = MEME_BONDS[key]
		var hit := 0
		if m.has("cats"):
			for cid in m["cats"]:
				if cats_owned.has(cid):
					hit += 1
		elif m.has("rarity"):
			hit = rarity_counts.get(m["rarity"], 0)
		elif m.has("coat"):
			hit = coat_counts.get(m["coat"], 0)
		if hit >= m["need"]:
			_apply(active, effects, key, m["effects"])
	return {"active": active, "effects": effects}

static func _apply(active: Array, effects: Dictionary, key: String, adds: Dictionary) -> void:
	active.append(key)
	for k in adds:
		if typeof(adds[k]) == TYPE_FLOAT or typeof(adds[k]) == TYPE_INT:
			effects[k] = effects.get(k, 0.0) + adds[k]
		else:
			effects[k] = adds[k]  # bool 等非数值直接覆盖
