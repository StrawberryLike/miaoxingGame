# scripts/cat_data.gd —— 15 只猫静态配置（v0.7 数据源）
# 数值来源：GDD_v3 第 4.2 表；标签来源：设计参考笔记「羁绊系统预研」标签表
# 稀有度：N 田园猫 / SR 品种猫 / SSR 稀有品种（预研「抽卡与人口」）
# v0.7：12 只新猫补 skill 与 skill_cd（GDD_v0.7_实施清单 3.1）
class_name CatData

const CATS := {
	# ── 首发三猫（图鉴池开局默认解锁）──
	"daju": {
		"name": "大橘", "rarity": "N",
		"role": "hunter", "coat": "warm", "size": "normal",
		"hp": 220, "atk": 30, "atk_spd": 0.75, "range": 180,
		"color": "#E8943D", "skill": "taishan", "skill_cd": 20.0, "desc": "均衡输出，新手友好",
	},
	"yetong": {
		"name": "夜瞳", "rarity": "N",
		"role": "mystic", "coat": "dark", "size": "normal",
		"hp": 180, "atk": 12, "atk_spd": 1.1, "range": 170,
		"color": "#333042", "skill": "yekong", "skill_cd": 24.0, "desc": "诅咒减速 35%",
	},
	"yunduo": {
		"name": "云朵", "rarity": "SSR",
		"role": "healer", "coat": "multi", "size": "normal",
		"hp": 160, "atk": 2, "atk_spd": 2.0, "range": 220,
		"color": "#EBE6DB", "skill": "wenrou", "skill_cd": 28.0, "desc": "安抚光环：减速+微量伤害",
	},
	# ── N 田园猫（商店常驻）──
	"huzi": {
		"name": "虎子", "rarity": "N",
		"role": "hunter", "coat": "dark", "size": "normal",
		"hp": 170, "atk": 16, "atk_spd": 0.6, "range": 160,
		"color": "#6B7A5C", "skill": "lianhuan", "skill_cd": 15.0, "desc": "连击输出",
	},
	"naigai": {
		"name": "奶盖", "rarity": "N",
		"role": "guardian", "coat": "dark", "size": "normal",
		"hp": 320, "atk": 10, "atk_spd": 0.9, "range": 140,
		"color": "#3A3A3A", "skill": "chongzhuang", "skill_cd": 24.0, "desc": "肉盾+击退",
	},
	"huajuan": {
		"name": "花卷", "rarity": "N",
		"role": "mystic", "coat": "multi", "size": "normal",
		"hp": 150, "atk": 12, "atk_spd": 0.7, "range": 170,
		"color": "#D98E4A", "skill": "xingyun", "skill_cd": 18.0, "desc": "攻击随机暴击",
	},
	# ── SR 品种猫（商店主力）──
	"zhima": {
		"name": "芝麻", "rarity": "SR",
		"role": "hunter", "coat": "multi", "size": "small",
		"hp": 120, "atk": 14, "atk_spd": 0.45, "range": 160,
		"color": "#8A6B4F", "skill": "jifeng", "skill_cd": 20.0, "desc": "高攻速脆皮",
	},
	"huihui": {
		"name": "灰灰", "rarity": "SR",
		"role": "guardian", "coat": "cool", "size": "normal",
		"hp": 380, "atk": 8, "atk_spd": 1.0, "range": 140,
		"color": "#9AA5B1", "skill": "tiebi", "skill_cd": 25.0, "desc": "最厚肉盾",
	},
	"wumao": {
		"name": "无毛", "rarity": "SR",
		"role": "mystic", "coat": "cool", "size": "normal",
		"hp": 130, "atk": 9, "atk_spd": 0.5, "range": 180,
		"color": "#D9BFA6", "skill": "luoben", "skill_cd": 22.0, "desc": "攻速光环",
	},
	"xueqiu": {
		"name": "雪球", "rarity": "SR",
		"role": "healer", "coat": "cool", "size": "normal",
		"hp": 200, "atk": 6, "atk_spd": 0.8, "range": 190,
		"color": "#F2EFE9", "skill": "xueqiugun", "skill_cd": 20.0, "desc": "治疗+击退",
	},
	"yuanyuan": {
		"name": "圆圆", "rarity": "SR",
		"role": "healer", "coat": "cool", "size": "small",
		"hp": 150, "atk": 5, "atk_spd": 0.7, "range": 170,
		"color": "#E8D9C4", "skill": "sajiao", "skill_cd": 22.0, "desc": "卖萌控场",
	},
	"kafei": {
		"name": "咖啡", "rarity": "SR",
		"role": "hunter", "coat": "warm", "size": "small",
		"hp": 140, "atk": 15, "atk_spd": 0.5, "range": 150,
		"color": "#A96B3F", "skill": "shanxian", "skill_cd": 18.0, "desc": "闪现突袭",
	},
	"xiaoduantui": {
		"name": "小短腿", "rarity": "SR",
		"role": "mystic", "coat": "warm", "size": "small",
		"hp": 140, "atk": 10, "atk_spd": 0.6, "range": 150,
		"color": "#D9A05B", "skill": "feipan", "skill_cd": 16.0, "desc": "贴地攻击",
	},
	# ── SSR 稀有品种（低概率刷新）──
	"shiziwang": {
		"name": "狮子王", "rarity": "SSR",
		"role": "guardian", "coat": "dark", "size": "big",
		"hp": 400, "atk": 18, "atk_spd": 1.1, "range": 150,
		"color": "#6B5B4A", "skill": "shihou", "skill_cd": 28.0, "desc": "大范围压制",
	},
	"xueshi": {
		"name": "雪狮", "rarity": "SSR",
		"role": "guardian", "coat": "cool", "size": "big",
		"hp": 360, "atk": 20, "atk_spd": 1.0, "range": 200,
		"color": "#F4F0E6", "skill": "xueshi_mane", "skill_cd": 30.0, "desc": "毕业级：护盾+群体",
	},
}

# 商店概率（Q4 定案）：按稀有度
const SHOP_WEIGHTS := {
	"N": 55, "SR": 35, "SSR": 10,
}

# 基础三系标签的中文名（图鉴/羁绊面板展示用）
const ROLE_NAMES := {"hunter": "猎手", "guardian": "守护", "healer": "治愈", "mystic": "玄学"}
const COAT_NAMES := {"warm": "暖色", "cool": "冷色", "dark": "深色", "multi": "花色"}
const SIZE_NAMES := {"big": "大个子", "small": "小个子", "normal": "匀称"}
const RARITY_NAMES := {"N": "田园猫", "SR": "品种猫", "SSR": "稀有品种"}

# v0.8 职业攻击距离（GDD v4 定案 Q3，已按三洞口实战校准放大近战档）：
# 猎手=近战挥爪 170 / 守护=近战拦截 150 / 治愈=治疗光环 220 / 玄学=远程施法 260
const ROLE_ATTACK_RANGE := {
	"hunter": 170.0, "guardian": 150.0, "healer": 220.0, "mystic": 260.0,
}


# 技能中文名（商店/图鉴展示）
const SKILL_NAMES := {
	"taishan": "泰山压顶", "yekong": "夜之恐惧", "wenrou": "温柔之光",
	"jifeng": "疾风扑击", "xingyun": "幸运爪", "chongzhuang": "奶牛冲撞",
	"feipan": "贴地飞盘", "tiebi": "铁壁肉垫", "lianhuan": "连环爪",
	"shihou": "狮吼", "luoben": "裸奔加速", "xueqiugun": "雪球滚",
	"sajiao": "撒娇打滚", "shanxian": "闪现突袭", "xueshi_mane": "雪狮之鬃",
}

# v1.2 觉醒分支（首发三猫；a=本命强化 / b=玩法变化）
const AWAKEN_DESC := {
	"daju": {
		"a": {"name": "狂战", "desc": "泰山压顶伤害 ×2 → ×3"},
		"b": {"name": "余威", "desc": "压顶后自身攻速 ×1.5 持续 5 秒"},
	},
	"yetong": {
		"a": {"name": "深惧", "desc": "夜之恐惧减速 60% → 80%"},
		"b": {"name": "领域", "desc": "恐惧圈内敌人每 0.5 秒受一次伤害，持续 3 秒"},
	},
	"yunduo": {
		"a": {"name": "双倍", "desc": "温柔之光回 1 心 → 回 2 心"},
		"b": {"name": "光环", "desc": "全队 10 秒回血光环（每秒 1 血）"},
	},
}
