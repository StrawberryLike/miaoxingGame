# tools/test_shop.gd —— headless 测试商店逻辑（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_shop.gd
extends SceneTree

func _init() -> void:
	var ShopLogic = load("res://scripts/shop_logic.gd")
	var cats: Dictionary = load("res://scripts/cat_data.gd").CATS
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261126
	var fails := 0

	# 1. 空池
	if ShopLogic.roll_one([], cats, rng) != "":
		fails += 1
		print("[FAIL] 空池应返回空串")
	else:
		print("[OK] 空池返回空串")

	# 2. 首发池 roll 1000 次：N 占比应显著高于 SSR
	var pool: Array = ["daju", "yetong", "yunduo"]
	var count := {"N": 0, "SR": 0, "SSR": 0}
	for i in 1000:
		var id: String = ShopLogic.roll_one(pool, cats, rng)
		count[cats[id]["rarity"]] += 1
	if count["N"] > 400 and count["SSR"] < 250:
		print("[OK] 1000 roll 分布：%s" % count)
	else:
		fails += 1
		print("[FAIL] roll 分布异常：%s" % count)

	# 3. 强制 SSR
	var got_ssr := true
	for i in 20:
		var id: String = ShopLogic.roll_one(pool, cats, rng, true)
		if cats[id]["rarity"] != "SSR":
			got_ssr = false
	if got_ssr:
		print("[OK] 强制 SSR 20 次全部命中")
	else:
		fails += 1
		print("[FAIL] 强制 SSR 未命中")

	# 4. 保底：第 10 波未见 SSR 时三格里必有 SSR
	var slots: Array = ShopLogic.roll_slots(pool, cats, rng, false, 10)
	var has_ssr := false
	for id: String in slots:
		if cats[id]["rarity"] == "SSR":
			has_ssr = true
	if has_ssr:
		print("[OK] 第 10 波保底触发：" + str(slots))
	else:
		fails += 1
		print("[FAIL] 保底未触发：" + str(slots))

	# 5. 刷新费
	var costs := [ShopLogic.refresh_cost(1), ShopLogic.refresh_cost(6), ShopLogic.refresh_cost(11), ShopLogic.refresh_cost(15)]
	if costs == [10, 15, 20, 20]:
		print("[OK] 刷新费递增 " + str(costs))
	else:
		fails += 1
		print("[FAIL] 刷新费 " + str(costs))

	# 6. 买猫判定
	var r1: Dictionary = ShopLogic.try_buy(10, [], 3, "daju", cats)   # 鱼干不够
	var r2: Dictionary = ShopLogic.try_buy(50, ["daju"], 3, "daju", cats)  # 同名升星
	var r3: Dictionary = ShopLogic.try_buy(50, [], 3, "daju", cats)   # 正常买入
	var r4: Dictionary = ShopLogic.try_buy(999, ["daju", "yetong", "yunduo"], 3, "huzi", cats)  # 咖位满
	if r1["reason"] == "no_fish" and r2["reason"] == "merge" and r3["reason"] == "new" and r4["reason"] == "no_slot":
		print("[OK] 买猫四种判定正确")
	else:
		fails += 1
		print("[FAIL] 买猫判定：%s" % [r1, r2, r3, r4])

	# 7. 升星倍率
	if abs(ShopLogic.star_mult(0) - 1.0) < 0.0001 and abs(ShopLogic.star_mult(3) - 1.6) < 0.0001 and abs(ShopLogic.star_mult(9) - 1.6) < 0.0001:
		print("[OK] 升星倍率 0星=1.0 / 3星=1.6 / 上限3星")
	else:
		fails += 1
		print("[FAIL] 升星倍率错误")

	if fails == 0:
		print("[PASS] 全部商店逻辑测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)
