# scripts/achieve_data.gd —— v1.4 成就系统数据层 + 章节剧情数据
# 40 成就（战斗 14 / 收集经营 16 / 彩蛋挑战 10）+ 4 章 × 3 格开场漫画。
# check_all 纯函数：传入存档 + 单局统计，返回新解锁 id 列表（不含已解锁）。
class_name AchieveData

const CATEGORY_NAMES := {"battle": "战斗", "collect": "收集经营", "easter": "彩蛋挑战"}
const CATEGORY_ORDER := ["battle", "collect", "easter"]
const CATEGORY_REWARD := {"battle": 50, "collect": 100, "easter": 150}
const ICON_LOCK := "🔒"
const ICON_DONE := "🏅"

# 全部科技满级总等级：discount3 + recruit2 + scratch3 + bell1 + night1 + mint1 = 11
const TECH_FULL_TOTAL := 11

const ACHIEVES := {
	# ── 战斗类（14，奖励 50）──
	"b_first_win":     {"name": "守夜初体验", "category": "battle", "desc": "第一次通关任意章节"},
	"b_wave10":        {"name": "渐入佳境",   "category": "battle", "desc": "单局撑过第 10 波"},
	"b_no_hit_wave":   {"name": "毫发无伤",   "category": "battle", "desc": "一整波没漏一只老鼠"},
	"b_full_hearts":   {"name": "完美守夜",   "category": "battle", "desc": "满 10 心通关任意章节"},
	"b_kill_100":      {"name": "捕鼠能手",   "category": "battle", "desc": "累计击杀 100 只老鼠", "total": 100},
	"b_kill_1000":     {"name": "捕鼠大师",   "category": "battle", "desc": "累计击杀 1000 只老鼠", "total": 1000},
	"b_combo10":       {"name": "连击高手",   "category": "battle", "desc": "单局触发 10 连杀飘字"},
	"b_fish_2000":     {"name": "鱼干自由",   "category": "battle", "desc": "单局结算鱼干 ≥ 2000"},
	"b_star3":         {"name": "三星好猫",   "category": "battle", "desc": "任意猫升到 3 星"},
	"b_skill_20":      {"name": "技能大师",   "category": "battle", "desc": "单局释放 20 次技能"},
	"b_tech_all":      {"name": "科技全开",   "category": "battle", "desc": "单局点满 20 铃铛科技"},
	"b_full_roster":   {"name": "猫咪满员",   "category": "battle", "desc": "单局 8 猫位全满"},
	"b_boss_slayer":   {"name": "灭鼠英雄",   "category": "battle", "desc": "累计击杀 10 个 Boss", "total": 10},
	"b_all_chapters":  {"name": "逐章征服",   "category": "battle", "desc": "通关全部 4 个章节"},
	# ── 收集/经营类（16，奖励 100）──
	"c_adopt_first":   {"name": "猫咖开张",   "category": "collect", "desc": "领养第一只新猫"},
	"c_cats_15":       {"name": "全家福",     "category": "collect", "desc": "图鉴集齐 15 只猫", "total": 15},
	"c_ssr_3":         {"name": "三大巨星",   "category": "collect", "desc": "集齐云朵/狮子王/雪狮"},
	"c_awaken_3":      {"name": "觉醒三杰",   "category": "collect", "desc": "首发三猫全部觉醒", "total": 3},
	"c_stars_15":      {"name": "星光璀璨",   "category": "collect", "desc": "累计 15 只猫升到 3 星", "total": 15},
	"c_facility_5":    {"name": "设施齐全",   "category": "collect", "desc": "5 个设施全部达到 1 级", "total": 5},
	"c_facility_15":   {"name": "顶级猫咖",   "category": "collect", "desc": "5 个设施全部升到 3 级", "total": 5},
	"c_save_5000":     {"name": "存款小富",   "category": "collect", "desc": "存款达到 5000", "total": 5000},
	"c_save_20000":    {"name": "存款大亨",   "category": "collect", "desc": "存款达到 20000", "total": 20000},
	"c_guests_5":      {"name": "宾至如归",   "category": "collect", "desc": "5 款客人全部见过", "total": 5},
	"c_guest_10":      {"name": "回头客",     "category": "collect", "desc": "累计接待 10 位客人", "total": 10},
	"c_reroll_10":     {"name": "洗练上瘾",   "category": "collect", "desc": "累计洗练装备 10 次", "total": 10},
	"c_bells_50":      {"name": "铃铛收藏家", "category": "collect", "desc": "单局收集 50 个铃铛"},
	"c_shield_save":   {"name": "护盾救场",   "category": "collect", "desc": "护盾挡下 Boss 一击"},
	"c_pool_heal":     {"name": "公园温泉",   "category": "collect", "desc": "公园章节单局回血 50+"},
	"c_snow_win":      {"name": "雪夜凯旋",   "category": "collect", "desc": "通关雪山章节"},
	# ── 彩蛋/挑战类（10，奖励 150）──
	"e_team_common":   {"name": "田园之光",   "category": "easter", "desc": "全田园猫（N 卡）阵容通关任意章节"},
	"e_team_rare":     {"name": "品种豪门",   "category": "easter", "desc": "全品种猫（SR）阵容通关"},
	"e_team_ssr":      {"name": "巨星阵容",   "category": "easter", "desc": "全 SSR 阵容通关"},
	"e_no_death":      {"name": "零阵亡",     "category": "easter", "desc": "一整局没有猫瘫倒过"},
	"e_refuse_5":      {"name": "傲娇店长",   "category": "easter", "desc": "拒绝换猫 5 次"},
	"e_same_team_3":   {"name": "老员工",     "category": "easter", "desc": "连续 3 局同一首发阵容", "total": 3},
	"e_fail_10":       {"name": "屡败屡战",   "category": "easter", "desc": "累计失败 10 局", "total": 10},
	"e_skill_perfect": {"name": "大招精准",   "category": "easter", "desc": "单局技能造成 500+ 伤害"},
	"e_star_money":    {"name": "完美主义",   "category": "easter", "desc": "存款正好是 666"},
	"e_afk_win":       {"name": "猫之信任",   "category": "easter", "desc": "只放技能不买猫通关第 1 章"},
}

# 章节开场漫画：4 章 × 3 格 {img, text}（img 缺图时文字版回退）
const STORY := {
	1: [
		{"img": "ch1_1", "text": "深夜的猫咖，猫们蜷成一团打盹。"},
		{"img": "ch1_2", "text": "鼠王带着鼠群翻过围墙，目标是——小鱼干！"},
		{"img": "ch1_3", "text": "大橘系紧围裙站在门前：「今晚，轮到我守夜！」"},
	],
	2: [
		{"img": "ch2_1", "text": "小巷口的垃圾箱散落一地。"},
		{"img": "ch2_2", "text": "垃圾车鼠开着小车横冲直撞！"},
		{"img": "ch2_3", "text": "夜瞳紫眼发光：「敢撞我的猫咖？没门！」"},
	],
	3: [
		{"img": "ch3_1", "text": "公园湖边，野餐毯和野餐篮好不惬意。"},
		{"img": "ch3_2", "text": "乌鸦王俯冲而下，抓走了一只猫玩偶！"},
		{"img": "ch3_3", "text": "云朵跳上树：「把玩偶还回来！」"},
	],
	4: [
		{"img": "ch4_1", "text": "猫咖屋顶积雪，招牌结了一层冰。"},
		{"img": "ch4_2", "text": "雪崩兽滚着雪球逼近大门！"},
		{"img": "ch4_3", "text": "狮子王狮鬃立起：「吼——！」"},
	],
}


static func reward(id: String) -> int:
	var conf: Dictionary = ACHIEVES.get(id, {})
	if conf.is_empty():
		return 0
	return int(CATEGORY_REWARD.get(str(conf["category"]), 0))


# 新解锁检测（纯函数，可单测）。
# save: 存档字典（含 achievements/claimed/stats/…）；run: 本局统计字典（见 main_td._collect_run_stats）
static func check_all(save: Dictionary, run: Dictionary) -> Array:
	var unlocked: Array = []
	var done: Dictionary = save.get("achievements", {})
	var stats: Dictionary = save.get("stats", {})
	# ── 战斗 ──
	if run.get("win", false) and int(stats.get("wins", 0)) == 1:
		unlocked.append("b_first_win")
	if int(run.get("wave", 0)) >= 10:
		unlocked.append("b_wave10")
	if int(run.get("no_hit_waves", 0)) >= 1:
		unlocked.append("b_no_hit_wave")
	if run.get("win", false) and int(run.get("hearts", 0)) >= 10:
		unlocked.append("b_full_hearts")
	if int(stats.get("kills", 0)) + int(run.get("kills", 0)) >= 100:
		unlocked.append("b_kill_100")
	if int(stats.get("kills", 0)) + int(run.get("kills", 0)) >= 1000:
		unlocked.append("b_kill_1000")
	if run.get("combo10", false):
		unlocked.append("b_combo10")
	if int(run.get("fish", 0)) >= 2000:
		unlocked.append("b_fish_2000")
	if run.get("star3_any", false):
		unlocked.append("b_star3")
	if int(run.get("skills_used", 0)) >= 20:
		unlocked.append("b_skill_20")
	if int(run.get("tech_total", 0)) >= TECH_FULL_TOTAL:
		unlocked.append("b_tech_all")
	if run.get("roster_full", false):
		unlocked.append("b_full_roster")
	if int(stats.get("boss_kills", 0)) + int(run.get("boss_kills", 0)) >= 10:
		unlocked.append("b_boss_slayer")
	# b_all_chapters：去重后计数（存档数字经 JSON 读回为 float，且可能含重复）
	var cw2: Array = save.get("chapters_won", [])
	var uniq_ch: Dictionary = {}
	for x in cw2:
		uniq_ch[int(x)] = true
	if uniq_ch.size() >= 4:
		unlocked.append("b_all_chapters")
	# ── 收集经营 ──
	if int(stats.get("adoptions", 0)) >= 1:
		unlocked.append("c_adopt_first")
	if int(run.get("pool_size", 0)) >= 15:
		unlocked.append("c_cats_15")
	if run.get("has_ssr3", false):
		unlocked.append("c_ssr_3")
	if save.get("awakened", []).size() >= 3:
		unlocked.append("c_awaken_3")
	if int(run.get("stars3_count", 0)) >= 15:
		unlocked.append("c_stars_15")
	var fac: Dictionary = save.get("facilities", {})
	var fac_min: int = 3
	for fid in ["cat_tree", "fish_pond", "cozy_den", "sign", "catnip_set"]:
		fac_min = mini(fac_min, int(fac.get(fid, 0)))
	if fac_min >= 1:
		unlocked.append("c_facility_5")
	if fac_min >= 3:
		unlocked.append("c_facility_15")
	if int(save.get("money", 0)) >= 5000:
		unlocked.append("c_save_5000")
	if int(save.get("money", 0)) >= 20000:
		unlocked.append("c_save_20000")
	if save.get("guests_met", []).size() >= 5:
		unlocked.append("c_guests_5")
	if int(stats.get("guests", 0)) >= 10:
		unlocked.append("c_guest_10")
	if int(stats.get("rerolls", 0)) >= 10:
		unlocked.append("c_reroll_10")
	if int(run.get("bells", 0)) >= 50:
		unlocked.append("c_bells_50")
	if run.get("shield_boss_blocked", false):
		unlocked.append("c_shield_save")
	if int(run.get("pool_heal", 0)) >= 50:
		unlocked.append("c_pool_heal")
	if run.get("win", false) and int(run.get("chapter", 0)) == 4:
		unlocked.append("c_snow_win")
	# ── 彩蛋挑战 ──
	if run.get("win", false) and run.get("roster_all_n", false):
		unlocked.append("e_team_common")
	if run.get("win", false) and run.get("roster_all_sr", false):
		unlocked.append("e_team_rare")
	if run.get("win", false) and run.get("roster_all_ssr", false):
		unlocked.append("e_team_ssr")
	if not run.get("any_down", false) and int(run.get("wave", 0)) >= 3:
		unlocked.append("e_no_death")
	if int(run.get("refuse_swaps", 0)) >= 5:
		unlocked.append("e_refuse_5")
	if int(save.get("team_streak", 0)) >= 3:
		unlocked.append("e_same_team_3")
	if int(stats.get("failures", 0)) >= 10:
		unlocked.append("e_fail_10")
	if int(run.get("skill_damage", 0)) >= 500:
		unlocked.append("e_skill_perfect")
	if int(save.get("money", 0)) == 666:
		unlocked.append("e_star_money")
	if run.get("win", false) and int(run.get("chapter", 0)) == 1 and not run.get("bought_any", true):
		unlocked.append("e_afk_win")
	# 过滤已解锁
	var fresh: Array = []
	for id in unlocked:
		if not done.has(id):
			fresh.append(id)
	return fresh


# 成就墙进度文本（累计类显示 x/y，其余显示条件描述）
static func progress_text(id: String, save: Dictionary, run: Dictionary) -> String:
	var conf: Dictionary = ACHIEVES.get(id, {})
	var total: int = int(conf.get("total", 0))
	var stats: Dictionary = save.get("stats", {})
	var cur: int = 0
	match id:
		"b_kill_100", "b_kill_1000":
			cur = int(stats.get("kills", 0)) + int(run.get("kills", 0))
		"b_boss_slayer":
			cur = int(stats.get("boss_kills", 0)) + int(run.get("boss_kills", 0))
		"c_adopt_first":
			cur = int(stats.get("adoptions", 0))
			total = 1
		"c_cats_15":
			cur = int(run.get("pool_size", 0))
		"c_awaken_3":
			cur = save.get("awakened", []).size()
		"c_stars_15":
			cur = int(run.get("stars3_count", 0))
		"c_facility_5", "c_facility_15":
			var fac2: Dictionary = save.get("facilities", {})
			var lv_min: int = 3
			for fid in fac2.keys():
				lv_min = mini(lv_min, int(fac2.get(fid, 0)))
			cur = lv_min
			total = 1 if id == "c_facility_5" else 3
		"c_save_5000", "c_save_20000":
			cur = int(save.get("money", 0))
		"c_guests_5":
			cur = save.get("guests_met", []).size()
		"c_guest_10":
			cur = int(stats.get("guests", 0))
		"c_reroll_10":
			cur = int(stats.get("rerolls", 0))
		"e_same_team_3":
			cur = int(save.get("team_streak", 0))
		"e_fail_10":
			cur = int(stats.get("failures", 0))
		"e_skill_perfect":
			cur = int(run.get("skill_damage", 0))
			total = 500
		"b_skill_20":
			cur = int(run.get("skills_used", 0))
			total = 20
		"b_fish_2000":
			cur = int(run.get("fish", 0))
			total = 2000
		"c_bells_50":
			cur = int(run.get("bells", 0))
			total = 50
		"c_pool_heal":
			cur = int(run.get("pool_heal", 0))
			total = 50
	if total > 0:
		return "%s（%d/%d）" % [str(conf.get("desc", "")), mini(cur, total), total]
	return str(conf.get("desc", ""))
