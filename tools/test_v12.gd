# tools/test_v12.gd —— v1.2 装备词条 + 觉醒系统 headless 测试
# 用法：godot --headless --path miaoxing --script res://tools/test_v12.gd
extends SceneTree

func _init() -> void:
	var ItemData = load("res://scripts/item_data.gd")
	var CatUnit = load("res://scripts/cat_unit.gd")
	var CatData = load("res://scripts/cat_data.gd")
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var fails := 0

	# 1. 词条条数：白 1 / 蓝 1 / 紫 2（Q1 定案）
	var ok_counts: bool = true
	for i in 20:
		for tier in 3:
			var it: Dictionary = ItemData.roll(rng, tier)
			var want: int = [1, 1, 2][tier]
			if it["suffixes"].size() != want:
				ok_counts = false
				print("[FAIL] tier%d 词条数 %d != %d" % [tier, it["suffixes"].size(), want])
	print("[OK] 词条条数白1/蓝1/紫2（20 次×3 品质）" if ok_counts else "[FAIL] 词条条数异常")

	# 2. 词条 stat/value 都在词条池内
	var ok_pool: bool = true
	for i in 50:
		var it2: Dictionary = ItemData.roll(rng)
		for suf in it2["suffixes"]:
			if not ItemData.SUFFIX_POOL.has(suf["id"]):
				ok_pool = false
			if suf["value"] != ItemData.SUFFIX_POOL[suf["id"]]["vals"][it2["tier"]]:
				ok_pool = false
	print("[OK] 词条均在池内且数值对品质" if ok_pool else "[FAIL] 词条池校验失败")

	# 3. reroll 保留：条数不变
	var it3: Dictionary = ItemData.roll(rng, 2)
	var new_suf: Array = ItemData.reroll_suffixes(rng, it3)
	if new_suf.size() == 2:
		print("[OK] 洗练后条数不变（紫 2 条）")
	else:
		fails += 1
		print("[FAIL] 洗练条数 %d" % new_suf.size())

	# 4. label 含词条
	var it4: Dictionary = ItemData.roll(rng, 2)
	var lbl: String = ItemData.label(it4)
	if lbl.contains("+"):
		print("[OK] label 带词条：%s" % lbl)
	else:
		fails += 1
		print("[FAIL] label 缺词条：%s" % lbl)

	# 5. 词条并入 _item_bonus：主属性+词条累加
	var cu = CatUnit.new()
	root.add_child(cu)
	cu.setup(null, "daju", Vector2.ZERO)
	var equip_it: Dictionary = {
		"id": "doumaobang", "name": "逗猫棒", "tier": 2,
		"stat": "atk_spd_pct", "value": 0.20, "side": {},
		"suffixes": [{"id": "xunjie", "name": "迅捷", "stat": "atk_spd_pct", "value": 0.15}],
	}
	cu.equip(equip_it)
	var bonus: float = cu._item_bonus("atk_spd_pct")
	if absf(bonus - 0.35) < 0.0001:
		print("[OK] 词条与主属性累加 0.20+0.15=0.35")
	else:
		fails += 1
		print("[FAIL] _item_bonus=%s" % bonus)

	# 6. 觉醒：0 星不可觉醒、3 星可；觉醒后分支生效
	cu.setup(null, "daju", Vector2.ZERO)
	if not cu.can_awaken():
		print("[OK] 0 星不可觉醒")
	else:
		fails += 1
		print("[FAIL] 0 星居然可觉醒")
	cu.star_up()
	cu.star_up()
	cu.star_up()
	if cu.can_awaken():
		print("[OK] 3 星可觉醒")
	else:
		fails += 1
		print("[FAIL] 3 星不可觉醒")
	cu.do_awaken("a")
	if cu.awaken == "a":
		print("[OK] 觉醒分支记录")
	else:
		fails += 1
		print("[FAIL] awaken=%s" % cu.awaken)

	# 7. 三猫觉醒描述齐全
	var desc: Dictionary = CatData.AWAKEN_DESC
	if desc.has("daju") and desc.has("yetong") and desc.has("yunduo"):
		print("[OK] 首发三猫觉醒分支表齐全")
	else:
		fails += 1
		print("[FAIL] AWAKEN_DESC 缺猫")

	if fails == 0:
		print("[PASS] 全部 v1.2 测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)
