# tools/test_enemy_td.gd —— headless 测试精英鼠与 Boss 机制（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_enemy_td.gd
extends SceneTree

func _init() -> void:
	var Enemy = load("res://scripts/enemy_td.gd")
	var MainScript = load("res://scripts/main_td.gd")
	var fails := 0
	# mock main（只取常量，不跑 _ready）
	var main: Variant = Node2D.new()
	main.set_script(MainScript)

	# 1. 钻地鼠：减速免疫
	var e1: Variant = Enemy.new()
	e1.setup(main, 4, 5)  # Kind.BURROW
	e1.apply_slow(0.5, 3.0)
	if e1.slow_power == 0.0:
		print("[OK] 钻地鼠免疫减速")
	else:
		fails += 1
		print("[FAIL] 钻地鼠被减速了 slow_power=%s" % e1.slow_power)

	# 2. 钻地鼠：潜地无敌
	var hp_before: float = e1.hp
	e1._burrow_until = float(Time.get_ticks_msec()) + 600.0
	e1.take_hit(999.0)
	if e1.hp == hp_before:
		print("[OK] 潜地期间无敌（999 伤害无效）")
	else:
		fails += 1
		print("[FAIL] 潜地中掉血 %s → %s" % [hp_before, e1.hp])

	# 3. 举盾鼠：硬壳减伤 90%
	var e2: Variant = Enemy.new()
	e2.setup(main, 5, 7)  # Kind.SHIELD
	var hp0: float = e2.hp
	e2.take_hit(10.0)
	if abs((hp0 - e2.hp) - 1.0) < 0.001:
		print("[OK] 硬壳减伤 90%（10 伤只掉 1 血）")
	else:
		fails += 1
		print("[FAIL] 硬壳减伤异常：%s → %s" % [hp0, e2.hp])

	# 4. 举盾鼠：8 次破壳
	for i in 8:
		e2.take_hit(10.0)
	if not e2._shell:
		print("[OK] 受击 8 次破壳")
	else:
		fails += 1
		print("[FAIL] 8 次后壳还在 _shell_hits=%d" % e2._shell_hits)

	# 5. 举盾鼠：破壳后 3s 易伤 ×2
	var hp1: float = e2.hp
	e2.take_hit(10.0)
	if abs((hp1 - e2.hp) - 20.0) < 0.001:
		print("[OK] 破壳易伤：10 伤掉 20 血")
	else:
		fails += 1
		print("[FAIL] 破壳易伤异常：%s → %s" % [hp1, e2.hp])

	# 6. Boss：扣 3 心 + 1200 血
	var e3: Variant = Enemy.new()
	e3.setup(main, 6, 10)  # Kind.BOSS
	if e3.heart_cost() == 3 and e3.hp >= 1000.0:
		print("[OK] Boss 扣 3 心、血量 %.0f" % e3.hp)
	else:
		fails += 1
		print("[FAIL] Boss 属性异常 heart_cost=%d hp=%s" % [e3.heart_cost(), e3.hp])

	if fails == 0:
		print("[PASS] 全部精英/Boss 测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)
