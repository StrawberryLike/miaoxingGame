# tools/test_item.gd —— headless 测试装备数据与装配（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_item.gd
extends SceneTree

func _init() -> void:
	var ItemData = load("res://scripts/item_data.gd")
	var CatUnit = load("res://scripts/cat_unit.gd")
	var fails := 0

	# 1. 指定品质 roll：数值与表一致
	var rng := RandomNumberGenerator.new()
	rng.seed = 12345
	for tier in 3:
		var it: Dictionary = ItemData.roll(rng, tier)
		if it["tier"] != tier:
			fails += 1
			print("[FAIL] force_tier=%d 却得到 %d" % [tier, it["tier"]])
		var expect: float = ItemData.ITEMS[it["id"]]["vals"][tier]
		if abs(float(it["value"]) - expect) > 0.0001:
			fails += 1
			print("[FAIL] %s 数值 %s != 表 %s" % [it["id"], it["value"], expect])
	print("[OK] 三品质数值与表一致")

	# 2. 品质分布（10000 次）：白 60% / 蓝 30% / 紫 10%
	var counts := {0: 0, 1: 0, 2: 0}
	for i in 10000:
		var it2: Dictionary = ItemData.roll(rng)
		counts[it2["tier"]] += 1
	var w_ok: bool = counts[0] > 5500 and counts[0] < 6500 and counts[1] > 2500 and counts[1] < 3500 and counts[2] > 500 and counts[2] < 1500
	if w_ok:
		print("[OK] 品质分布 %s" % [counts])
	else:
		fails += 1
		print("[FAIL] 品质分布 %s" % [counts])

	# 3. label
	var it3: Dictionary = ItemData.roll(rng, 2)
	var lb: String = ItemData.label(it3)
	if lb.begins_with("紫·"):
		print("[OK] label %s" % lb)
	else:
		fails += 1
		print("[FAIL] label %s" % lb)

	# 4. 装配：逗猫棒（攻速）紫 → atk_interval 下降
	var cu: Variant = CatUnit.new()
	cu.setup(null, "daju", Vector2.ZERO)
	var base_interval: float = cu.atk_interval
	cu.equip({"id": "doumaobang", "name": "逗猫棒", "tier": 2, "stat": "atk_spd_pct", "value": 0.20, "side": {}})
	if abs(cu.atk_interval - base_interval / 1.20) < 0.001:
		print("[OK] 逗猫棒紫：攻速 0.75 → %.4f" % cu.atk_interval)
	else:
		fails += 1
		print("[FAIL] 逗猫棒紫 atk_interval=%s 期望 %s" % [cu.atk_interval, base_interval / 1.20])

	# 5. 猫薄荷紫：攻击 +35% 但攻速 -10%（side 不进 apply_bonds 的 interval 计算——side 走 buff 体系，仅影响技能期）
	var cu2: Variant = CatUnit.new()
	cu2.setup(null, "daju", Vector2.ZERO)
	var base_dmg: float = cu2.dmg
	cu2.equip({"id": "maobohe", "name": "猫薄荷", "tier": 2, "stat": "atk_pct", "value": 0.35, "side": {"atk_spd_pct": -0.10}})
	if abs(cu2.dmg - base_dmg * 1.35) < 0.01:
		print("[OK] 猫薄荷紫：伤害 %.1f → %.1f" % [base_dmg, cu2.dmg])
	else:
		fails += 1
		print("[FAIL] 猫薄荷紫 dmg=%s 期望 %s" % [cu2.dmg, base_dmg * 1.35])

	# 6. 毛线球：射程提升
	var cu3: Variant = CatUnit.new()
	cu3.setup(null, "yetong", Vector2.ZERO)
	var base_range: float = cu3.atk_range
	cu3.equip({"id": "maoxianqiu", "name": "毛线球", "tier": 0, "stat": "range_pct", "value": 0.15, "side": {}})
	if abs(cu3.atk_range - base_range * 1.15) < 0.01:
		print("[OK] 毛线球白：射程 %.0f → %.0f" % [base_range, cu3.atk_range])
	else:
		fails += 1
		print("[FAIL] 毛线球白 range=%s 期望 %s" % [cu3.atk_range, base_range * 1.15])

	if fails == 0:
		print("[PASS] 全部装备测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)
