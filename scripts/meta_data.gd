# MetaData —— 局外猫咖 meta 纯逻辑层（v0.8）
# 存档读写 / 领养 / 设施 / 客人 / 结算换算。全部 static，可单测。
class_name MetaData

const SAVE_PATH := "user://save.json"
const ADOPT_COST := {"N": 100, "SR": 300, "SSR": 600}
const STARTING_CATS := ["daju", "yetong", "yunduo"]

const FACILITIES := {
	"cat_tree": {"name": "猫爬架", "desc": "局内咖位上限 +1", "cost": [150, 400, 900]},
	"fish_pond": {"name": "鱼池", "desc": "局内鱼干获取 +10%/级", "cost": [200, 500, 1000]},
	"cozy_den": {"name": "豪华猫窝", "desc": "开局随机带白装 +件数", "cost": [250, 600, 1200]},
	"sign": {"name": "招牌", "desc": "商店刷新费 -1/级", "cost": [300, 700, 1400]},
	"catnip_set": {"name": "逗猫棒套餐", "desc": "全队开局攻击 +5%/级", "cost": [350, 800, 1500]},
}
const FACILITY_MAX := 3

const GUESTS := {
	"artist": {"name": "文艺青年", "desc": "想看布偶猫", "want": "yunduo", "reward": 40},
	"coder": {"name": "程序员", "desc": "想摸黑猫", "want": "yetong", "reward": 30},
	"granny": {"name": "老奶奶", "desc": "最爱三花", "want": "huajuan", "reward": 30},
	"student": {"name": "小学生", "desc": "好奇无毛猫", "want": "wumao", "reward": 50},
	"coach": {"name": "健身教练", "desc": "想看大猫", "want": "shiziwang", "reward": 80},
}
const GUEST_CD := 5


static func default_save() -> Dictionary:
	return {
		"money": 0,
		# 猫咖开业自带的看板猫：图鉴池 = 首发三猫 + 这两只田园猫 + 后续领养
		"adopted": ["huzi", "huajuan"],
		"facilities": {},
		"stars": {},
		"guest_cd": {},
		"games_played": 0,
		"chapters_unlocked": [1],  # v1.3 已解锁章节（章 1 默认）
		"chapter": 1,             # v1.3 当前选中章节
		# v1.4 成就与剧情
		"achievements": {},       # 已解锁成就 id→true
		"claimed": {},            # 已领奖 id→true
		"story_seen": [],         # 已看过开场剧情的章节号
		"stats": {                # 跨局累计统计（成就进度）
			"kills": 0, "boss_kills": 0, "games": 0, "wins": 0,
			"guests": 0, "rerolls": 0, "failures": 0, "skills_used": 0,
			"adoptions": 0,
		},
		"guests_met": [],         # 见过（喜好满足）的客人 id
		"awakened": [],           # 觉醒过的猫 id
		"chapters_won": [],       # 通关过的章节号
		"team_streak": 0,         # 连续同阵容局数
		"last_roster": [],        # 上局首发阵容
		"formation": {},          # v1.5 布阵存档：猫 id → [x, y] 驻防坐标
	}


static func load_save() -> Dictionary:
	var s := default_save()
	if FileAccess.file_exists(SAVE_PATH):
		var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
		if f != null:
			var txt := f.get_as_text()
			var parsed: Variant = JSON.parse_string(txt)
			if parsed is Dictionary:
				for k in s.keys():
					if parsed.has(k):
						s[k] = parsed[k]
			f.close()
	return s


static func save_game(s: Dictionary) -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(s))
		f.close()


static func convert_fish(in_run_fish: int) -> int:
	# Q1 定案：结算 ÷10 入账
	return in_run_fish / 10


static func try_adopt(s: Dictionary, cat_id: String, cats: Dictionary) -> Dictionary:
	var conf: Variant = cats.get(cat_id, {})
	if conf.is_empty():
		return {"ok": false, "reason": "unknown"}
	if s["adopted"].has(cat_id) or STARTING_CATS.has(cat_id):
		return {"ok": false, "reason": "owned"}
	var cost: int = ADOPT_COST.get(str(conf.get("rarity", "N")), 100)
	if s["money"] < cost:
		return {"ok": false, "reason": "no_money", "cost": cost}
	s["money"] -= cost
	s["adopted"].append(cat_id)
	return {"ok": true, "cost": cost}


static func try_upgrade(s: Dictionary, fac_id: String) -> Dictionary:
	var conf: Dictionary = FACILITIES.get(fac_id, {})
	if conf.is_empty():
		return {"ok": false, "reason": "unknown"}
	var lv: int = s["facilities"].get(fac_id, 0)
	if lv >= FACILITY_MAX:
		return {"ok": false, "reason": "max"}
	var cost: int = conf["cost"][lv]
	if s["money"] < cost:
		return {"ok": false, "reason": "no_money", "cost": cost}
	s["money"] -= cost
	s["facilities"][fac_id] = lv + 1
	return {"ok": true, "cost": cost, "lv": lv + 1}


static func pool(s: Dictionary) -> Array:
	var p: Array = STARTING_CATS.duplicate()
	for c in s["adopted"]:
		if not p.has(c):
			p.append(c)
	return p


static func roll_guest(s: Dictionary) -> Dictionary:
	# 随机一位未冷却客人；返回 {id, ...} 或 {}（全部冷却中）
	var ids: Array = GUESTS.keys()
	ids.shuffle()
	for gid in ids:
		var cd: int = s["guest_cd"].get(gid, 0)
		if cd <= 0:
			return {"id": gid, "conf": GUESTS[gid]}
	return {}


static func check_guest(s: Dictionary, guest_id: String, adopted: Array) -> Dictionary:
	# 判定客人喜好；返回 {reward: int, met: bool}。调用方负责入账与冷却。
	var conf: Dictionary = GUESTS.get(guest_id, {})
	if conf.is_empty():
		return {"reward": 0, "met": false}
	var want: String = conf["want"]
	var met: bool = adopted.has(want) or STARTING_CATS.has(want)
	var reward: int = conf["reward"] if met else 0
	return {"reward": reward, "met": met, "name": conf["name"], "desc": conf["desc"]}


static func set_guest_cd(s: Dictionary, guest_id: String) -> void:
	s["guest_cd"][guest_id] = GUEST_CD


static func facility_buffs(s: Dictionary) -> Dictionary:
	# → 局内起始 buff（main_td 消费）
	var f: Dictionary = s["facilities"]
	return {
		"slots_bonus": int(f.get("cat_tree", 0)),          # 咖位上限 +N
		"fish_pct": 0.10 * int(f.get("fish_pond", 0)),    # 鱼干 +10%/级
		"start_items": int(f.get("cozy_den", 0)),         # 开局白装件数
		"refresh_discount": int(f.get("sign", 0)),        # 刷新费 -N
		"atk_pct": 0.05 * int(f.get("catnip_set", 0)),    # 全队攻击 +5%/级
	}
