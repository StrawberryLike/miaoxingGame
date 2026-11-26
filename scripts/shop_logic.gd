# scripts/shop_logic.gd —— 抽卡商店纯逻辑（v0.6，UI 分离可独立测试）
# 依据：GDD_v3 第 5 章 + Q4 定案（55/35/10、第 15 波前保底 1 SSR）
class_name ShopLogic

# 稀有度权重（Q4 定案）
const WEIGHTS := {"N": 55, "SR": 35, "SSR": 10}
# 猫价草稿（鱼干，待平衡）：N 30 / SR 60 / SSR 120
const COST := {"N": 30, "SR": 60, "SSR": 120}
# 刷新费随波次递增：1-5 波 10、6-10 波 15、11-15 波 20
const REFRESH_COST := [10, 15, 20]
# 咖位扩容费用：+1 位 40/80/160 递增
const SLOT_COST := [40, 80, 160]
# 升星：+全属性 20%/星，上限 3 星
const STAR_BONUS := 0.2
const STAR_MAX := 3

# 从已解锁池里 roll 一格（force_ssr=true 且池内有 SSR 时必出 SSR）
static func roll_one(pool: Array, cats: Dictionary, rng: RandomNumberGenerator, force_ssr := false) -> String:
	if pool.is_empty():
		return ""
	if force_ssr:
		var ssrs: Array = pool.filter(func(id): return cats[id]["rarity"] == "SSR")
		if not ssrs.is_empty():
			return ssrs[rng.randi_range(0, ssrs.size() - 1)]
	# 按稀有度权重加权（池内没有的稀有度权重记 0）
	var total := 0.0
	var w := {}
	for id in pool:
		var rar: String = cats[id]["rarity"]
		w[id] = float(WEIGHTS[rar])
		total += w[id]
	var roll := rng.randf() * total
	for id in pool:
		roll -= w[id]
		if roll <= 0.0:
			return id
	return pool[pool.size() - 1]

# 生成商店 3 格（ssr_seen 记录本局是否出过 SSR；wave 当前波；保底规则：第 10 波起若未见 SSR 强制一格）
static func roll_slots(pool: Array, cats: Dictionary, rng: RandomNumberGenerator, ssr_seen: bool, wave: int) -> Array:
	var slots: Array = []
	for i in 3:
		slots.append(roll_one(pool, cats, rng))
	if not ssr_seen and wave >= 10:
		slots[rng.randi_range(0, 2)] = roll_one(pool, cats, rng, true)
	return slots

static func refresh_cost(wave: int) -> int:
	var idx := clampi((wave - 1) / 5, 0, REFRESH_COST.size() - 1)
	return REFRESH_COST[idx]

static func cat_cost(rarity: String) -> int:
	return COST[rarity]

# 买猫判定：返回 {ok, reason, cost}
static func try_buy(fish: int, roster: Array, roster_cap: int, cat_id: String, cats: Dictionary) -> Dictionary:
	var cost: int = COST[cats[cat_id]["rarity"]]
	if roster.has(cat_id):
		return {"ok": true, "reason": "merge", "cost": cost}  # 同名=升星（升星也花鱼干）
	if fish < cost:
		return {"ok": false, "reason": "no_fish", "cost": cost}
	if roster.size() >= roster_cap:
		return {"ok": false, "reason": "no_slot", "cost": cost}
	return {"ok": true, "reason": "new", "cost": cost}

# 升星后的属性倍率（star 0-3）
static func star_mult(star: int) -> float:
	return 1.0 + STAR_BONUS * mini(star, STAR_MAX)
