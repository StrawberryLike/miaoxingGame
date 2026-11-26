# tools/test_cat_unit.gd —— headless 测试猫单位配置加载（独立运行）
# 用法：godot --headless --path miaoxing --script res://tools/test_cat_unit.gd
extends SceneTree

func _init() -> void:
	var CatUnit = load("res://scripts/cat_unit.gd")
	var cats: Dictionary = load("res://scripts/cat_data.gd").CATS
	var cu = CatUnit.new()
	root.add_child(cu)
	var fails := 0

	# 1. 15 只猫全部 setup 成功且数值与配置一致
	for id: String in cats:
		cu.setup(null, id, Vector2.ZERO)
		if cu.cat_id != id or cu.dmg != cats[id]["atk"] or cu.max_hp != cats[id]["hp"]:
			fails += 1
			print("[FAIL] %s 配置异常 dmg=%s hp=%s" % [id, cu.dmg, cu.max_hp])
	print("[OK] 15 只猫 setup 数值全对" if fails == 0 else "[FAIL] setup 数值有误")

	# 2. 攻击模式
	cu.setup(null, "daju", Vector2.ZERO)
	var m1: String = cu.attack_mode()
	cu.setup(null, "yetong", Vector2.ZERO)
	var m2: String = cu.attack_mode()
	cu.setup(null, "yunduo", Vector2.ZERO)
	var m3: String = cu.attack_mode()
	cu.setup(null, "huzi", Vector2.ZERO)
	var m4: String = cu.attack_mode()
	if [m1, m2, m3, m4] == ["single", "aoe", "aura", "single"]:
		print("[OK] 攻击模式 大橘single/夜瞳aoe/云朵aura/新猫默认single")
	else:
		fails += 1
		print("[FAIL] 攻击模式 %s" % [m1, m2, m3, m4])

	# 3. 升星：3 星后属性 ×1.6 且封顶
	cu.setup(null, "shiziwang", Vector2.ZERO)
	cu.star_up()
	cu.star_up()
	cu.star_up()
	cu.star_up()  # 第 4 次应封顶
	var expect: float = cats["shiziwang"]["atk"] * 1.6
	if abs(cu.dmg - expect) < 0.0001 and cu.star == 3:
		print("[OK] 升星 3 星属性 ×1.6、4 次封顶")
	else:
		fails += 1
		print("[FAIL] 升星 star=%d dmg=%s expect=%s" % [cu.star, cu.dmg, expect])

	# 4. 技能分配：v0.7 起 15 只全带技能
	var skilled := 0
	for id: String in cats:
		if String(cats[id]["skill"]) != "":
			skilled += 1
	if skilled == 15:
		print("[OK] 15 只猫全部带技能（v0.7 数据层）")
	else:
		fails += 1
		print("[FAIL] 带技能猫数=%d" % skilled)

	# 5. 颜色解析
	cu.setup(null, "daju", Vector2.ZERO)
	var col: Color = cu._cat_color()
	if col.r > 0.8 and col.g < 0.7:
		print("[OK] 颜色 hex 解析 %s" % col)
	else:
		fails += 1
		print("[FAIL] 颜色解析 %s" % col)

	if fails == 0:
		print("[PASS] 全部猫单位测试通过")
		quit(0)
	else:
		print("[FAIL] %d 个用例失败" % fails)
		quit(1)
