# scripts/cat_data.gd —— 15 只猫静态配置（v0.6 数据源）
# 数值来源：GDD_v3 第 4.2 表；标签来源：设计参考笔记「羁绊系统预研」标签表
# 稀有度：N 田园猫 / SR 品种猫 / SSR 稀有品种（预研「抽卡与人口」）
class_name CatData

const CATS := {
	# ── 首发三猫（图鉴池开局默认解锁）──
	"daju": {
		"name": "大橘", "rarity": "N",
		"role": "hunter", "coat": "warm", "size": "normal",
		"hp": 220, "atk": 22, "atk_spd": 0.75, "range": 180,
		"color": "#E8943D", "skill": "taishan", "desc": "均衡输出，新手友好",
	},
	"yetong": {
		"name": "夜瞳", "rarity": "N",
		"role": "mystic", "coat": "dark", "size": "normal",
		"hp": 180, "atk": 8, "atk_spd": 1.1, "range": 170,
		"color": "#333042", "skill": "yekong", "desc": "诅咒减速 35%",
	},
	"yunduo": {
		"name": "云朵", "rarity": "SSR",
		"role": "healer", "coat": "multi", "size": "normal",
		"hp": 160, "atk": 2, "atk_spd": 2.0, "range": 220,
		"color": "#EBE6DB", "skill": "wenrou", "desc": "安抚光环：减速+微量伤害",
	},
	# ── N 田园猫（商店常驻）──
	"huzi": {
		"name": "虎子", "rarity": "N",
		"role": "hunter", "coat": "dark", "size": "normal",
		"hp": 170, "atk": 16, "atk_spd": 0.6, "range": 160,
		"color": "#6B7A5C", "skill": "", "desc": "连击输出（v0.7 技能：连环爪）",
	},
	"naigai": {
		"name": "奶盖", "rarity": "N",
		"role": "guardian", "coat": "dark", "size": "normal",
		"hp": 320, "atk": 10, "atk_spd": 0.9, "range": 140,
		"color": "#3A3A3A", "skill": "", "desc": "肉盾+击退（v0.7 技能：奶牛冲撞）",
	},
	"huajuan": {
		"name": "花卷", "rarity": "N",
		"role": "mystic", "coat": "multi", "size": "normal",
		"hp": 150, "atk": 12, "atk_spd": 0.7, "range": 170,
		"color": "#D98E4A", "skill": "", "desc": "攻击随机暴击（v0.7 技能：幸运爪）",
	},
	# ── SR 品种猫（商店主力）──
	"zhima": {
		"name": "芝麻", "rarity": "SR",
		"role": "hunter", "coat": "multi", "size": "small",
		"hp": 120, "atk": 14, "atk_spd": 0.45, "range": 160,
		"color": "#8A6B4F", "skill": "", "desc": "高攻速脆皮（v0.7 技能：疾风扑击）",
	},
	"huihui": {
		"name": "灰灰", "rarity": "SR",
		"role": "guardian", "coat": "cool", "size": "normal",
		"hp": 380, "atk": 8, "atk_spd": 1.0, "range": 140,
		"color": "#9AA5B1", "skill": "", "desc": "最厚肉盾（v0.7 技能：铁壁肉垫）",
	},
	"wumao": {
		"name": "无毛", "rarity": "SR",
		"role": "mystic", "coat": "cool", "size": "normal",
		"hp": 130, "atk": 9, "atk_spd": 0.5, "range": 180,
		"color": "#D9BFA6", "skill": "", "desc": "攻速光环（v0.7 技能：裸奔加速）",
	},
	"xueqiu": {
		"name": "雪球", "rarity": "SR",
		"role": "healer", "coat": "cool", "size": "normal",
		"hp": 200, "atk": 6, "atk_spd": 0.8, "range": 190,
		"color": "#F2EFE9", "skill": "", "desc": "治疗+击退（v0.7 技能：雪球滚）",
	},
	"yuanyuan": {
		"name": "圆圆", "rarity": "SR",
		"role": "healer", "coat": "cool", "size": "small",
		"hp": 150, "atk": 5, "atk_spd": 0.7, "range": 170,
		"color": "#E8D9C4", "skill": "", "desc": "卖萌控场（v0.7 技能：撒娇打滚）",
	},
	"kafei": {
		"name": "咖啡", "rarity": "SR",
		"role": "hunter", "coat": "warm", "size": "small",
		"hp": 140, "atk": 15, "atk_spd": 0.5, "range": 150,
		"color": "#A96B3F", "skill": "", "desc": "闪现突袭（v0.7 技能：闪现突袭）",
	},
	"xiaoduantui": {
		"name": "小短腿", "rarity": "SR",
		"role": "mystic", "coat": "warm", "size": "small",
		"hp": 140, "atk": 10, "atk_spd": 0.6, "range": 150,
		"color": "#D9A05B", "skill": "", "desc": "贴地攻击（v0.7 技能：贴地飞盘）",
	},
	# ── SSR 稀有品种（低概率刷新）──
	"shiziwang": {
		"name": "狮子王", "rarity": "SSR",
		"role": "guardian", "coat": "dark", "size": "big",
		"hp": 400, "atk": 18, "atk_spd": 1.1, "range": 150,
		"color": "#6B5B4A", "skill": "", "desc": "大范围压制（v0.7 技能：狮吼）",
	},
	"xueshi": {
		"name": "雪狮", "rarity": "SSR",
		"role": "guardian", "coat": "cool", "size": "big",
		"hp": 360, "atk": 20, "atk_spd": 1.0, "range": 200,
		"color": "#F4F0E6", "skill": "", "desc": "毕业级：护盾+群体（v0.7 技能：雪狮之鬃）",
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
