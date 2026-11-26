# tools/test_bond.gd —— headless 测试羁绊计算（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_bond.gd
extends SceneTree

func _init() -> void:
	var BondSystem = load("res://scripts/bond.gd")
	var CatData = load("res://scripts/cat_data.gd")
	var fails := 0
	# ── 基础三系 ──
	fails += _check(BondSystem, [], {}, "空阵容")
	fails += _check(BondSystem, ["daju", "yetong", "yunduo"], {"move_spd_pct": 0.10}, "首发三猫=匀称×3")
	fails += _check(BondSystem, ["daju", "zhima"], {"atk_pct": 0.15}, "大橘+芝麻=猎手×2")
	fails += _check(BondSystem, ["daju", "zhima", "huzi", "kafei"],
		{"atk_pct": 0.15, "atk_spd_pct": 0.10, "cd_pct": -0.10, "slow_on_hit": true, "move_spd_pct": 0.10, "normal_dmg_pct": 0.3},
		"四猎手=猎手4+暖色2+小个子2+匀称2+捕鼠世家")
	fails += _check(BondSystem, ["huihui", "xueqiu", "yuanyuan", "xueshi"],
		{"dmg_reduce_pct": 0.10, "hp_pct": 0.20, "regen": 1.0, "move_spd_pct": 0.10, "shop_refresh_pct": -0.5},
		"四冷色=冷色2+守护2+治愈2+匀称2+名门猫舍")
	fails += _check(BondSystem, ["shiziwang", "xueshi"],
		{"boss_dmg_pct": 0.50, "hp_pct": 0.20}, "狮子王+雪狮=大个子2+守护2+大块头联盟")
	# ── v0.7 梗羁绊 ──
	fails += _check(BondSystem, ["daju", "huihui", "naigai"],
		{"hp_pct": 0.45, "move_spd_pct": 0.10},
		"肥宅快乐组(0.25)+守护2(0.20)+匀称2")
	fails += _check(BondSystem, ["yunduo", "xueqiu", "xueshi"],
		{"heal_pct": 0.5, "regen": 1.0, "dmg_reduce_pct": 0.10, "move_spd_pct": 0.10, "enemy_slow_pct": 0.1},
		"白毛三剑客+治愈2+冷色2+匀称2+长毛拖把")
	fails += _check(BondSystem, ["huajuan", "daju"],
		{"fish_pct": 0.2, "move_spd_pct": 0.10},
		"招财猫+匀称2")
	fails += _check(BondSystem, ["daju", "huzi", "naigai", "huajuan"],
		{"atk_spd_pct": 0.2, "atk_pct": 0.25, "move_spd_pct": 0.10, "fish_pct": 0.2},
		"流浪猫联盟4田园+猎手2+深色2+匀称2+招财猫")
	fails += _check(BondSystem, ["zhima", "huihui", "wumao"],
		{"shop_refresh_pct": -0.5, "dmg_reduce_pct": 0.10, "move_spd_pct": 0.10},
		"名门猫舍3品种+冷色2+匀称2")
	fails += _check(BondSystem, ["yetong", "huzi", "naigai"],
		{"night_atk_pct": 0.15, "atk_pct": 0.10, "move_spd_pct": 0.10},
		"暗夜三杰+深色2+匀称2")
	fails += _check(BondSystem, ["shiziwang", "xueshi"],
		{"boss_dmg_pct": 0.50, "hp_pct": 0.20},
		"大块头联盟0.30+大个子2 0.20+守护2")
	fails += _check(BondSystem, ["xiaoduantui", "yuanyuan", "zhima"],
		{"cd_pct": -0.30, "shop_refresh_pct": -0.5},
		"短腿特攻-0.20+小个子2 -0.10+名门猫舍")
	fails += _check(BondSystem, ["yunduo", "huihui", "yuanyuan"],
		{"regen": 2.0, "dmg_reduce_pct": 0.10, "move_spd_pct": 0.10},
		"睡神三猫+治愈2 各回1血 叠加+冷色2+匀称2")
	fails += _check(BondSystem, ["huzi", "zhima", "kafei"],
		{"normal_dmg_pct": 0.3, "atk_pct": 0.15, "cd_pct": -0.10},
		"捕鼠世家+猎手2+小个子2")
	fails += _check(BondSystem, ["yunduo", "xueqiu", "shiziwang"],
		{"enemy_slow_pct": 0.1, "regen": 1.0, "move_spd_pct": 0.10},
		"长毛拖把3长毛+治愈2+匀称2")
	fails += _check(BondSystem, ["yetong", "shiziwang", "xueshi"],
		{"atk_pct": 0.25, "hp_pct": 0.20, "boss_dmg_pct": 0.50},
		"高冷天团+深色2+守护2+大个子2+大块头联盟")
	fails += _check(BondSystem, ["daju", "kafei", "xiaoduantui"],
		{"fish_pct": 0.15, "atk_pct": 0.15, "atk_spd_pct": 0.10, "cd_pct": -0.10},
		"橘色海洋3暖色+猎手2+暖色2+小个子2")
	var cats: Dictionary = CatData.CATS
	if cats.size() != 15:
		fails += 1
		print("[FAIL] cat_data 应有 15 只猫，实际 %d" % cats.size())
	else:
		var no_skill := 0
		for id in cats:
			if cats[id]["skill"] == "":
				no_skill += 1
		if no_skill != 0:
			fails += 1
			print("[FAIL] 还有 %d 只猫未配技能（v0.7 应全部配齐）" % no_skill)
		else:
			print("[OK] cat_data 15 只猫配置完整且技能全部配齐")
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
