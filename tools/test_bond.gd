# tools/test_bond.gd —— headless 测试羁绊计算（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_bond.gd
extends SceneTree

func _init() -> void:
	var BondSystem = load("res://scripts/bond.gd")
	var CatData = load("res://scripts/cat_data.gd")
	var fails := 0
	fails += _check(BondSystem, [], {}, "空阵容")
	fails += _check(BondSystem, ["daju", "yetong", "yunduo"], {"move_spd_pct": 0.10}, "首发三猫=匀称×3")
	fails += _check(BondSystem, ["daju", "zhima"], {"atk_pct": 0.15}, "大橘+芝麻=猎手×2")
	fails += _check(BondSystem, ["daju", "zhima", "huzi", "kafei"],
		{"atk_pct": 0.15, "atk_spd_pct": 0.10, "cd_pct": -0.10, "slow_on_hit": true, "move_spd_pct": 0.10},
		"四猎手=猎手4+暖色2+小个子2+匀称2")
	fails += _check(BondSystem, ["huihui", "xueqiu", "yuanyuan", "xueshi"],
		{"dmg_reduce_pct": 0.10, "hp_pct": 0.20, "regen": 1.0, "move_spd_pct": 0.10},
		"四冷色=冷色2+守护2+治愈2+匀称2")
	fails += _check(BondSystem, ["shiziwang", "xueshi"],
		{"boss_dmg_pct": 0.20, "hp_pct": 0.20}, "狮子王+雪狮=大个子2+守护2")
	var cats: Dictionary = CatData.CATS
	if cats.size() != 15:
		fails += 1
		print("[FAIL] cat_data 应有 15 只猫，实际 %d" % cats.size())
	else:
		print("[OK] cat_data 15 只猫配置完整")
	if fails == 0:
		print("[PASS] 全部羁绊测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)

func _check(BondSystem, roster: Array, expect: Dictionary, label: String) -> int:
	var r: Dictionary = BondSystem.compute(roster)
	var eff: Dictionary = r["effects"]
	var ok := true
	for k in expect:
		var got = eff.get(k, null)
		if got == null or abs(float(got) - float(expect[k])) > 0.0001:
			ok = false
	for k in eff:
		if not expect.has(k):
			ok = false
	if ok:
		print("[OK] %s → %s" % [label, eff])
	else:
		print("[FAIL] %s：期望 %s，实际 %s" % [label, expect, eff])
	return 0 if ok else 1
