extends SceneTree
# 单测：tech_data.gd 科技数据层
# 用法：godot --headless --path miaoxing --script res://tools/test_tech.gd

const TECH = preload("res://scripts/tech_data.gd")

var _fails := 0
var _checks := 0

func _init() -> void:
	_check(TECH.TECH_ORDER.size() == 6, "科技树共 6 项")
	_check(TECH.TECHS.has("discount") and TECH.TECHS.has("recruit") and TECH.TECHS.has("scratch") and TECH.TECHS.has("bell") and TECH.TECHS.has("night") and TECH.TECHS.has("mint"), "六项 id 齐全")
	# 等级与费用
	_check(TECH.cost("discount", 1) == 1, "打折研究 1 级费用 1")
	_check(TECH.cost("discount", 3) == 3, "打折研究 3 级费用 3")
	_check(TECH.cost("bell", 1) == 2, "招财铃费用 2")
	_check(TECH.cost("mint", 1) == 2, "猫薄荷狂热费用 2")
	# 效果
	var fx: Dictionary = TECH.effects("discount", 2)
	_check(fx["shop_discount_pct"] == 0.2, "打折研究 2 级=商店-20%")
	fx = TECH.effects("recruit", 2)
	_check(fx["refresh_discount"] == 2, "招募达人 2 级=刷新费-2")
	fx = TECH.effects("scratch", 3)
	_check(is_equal_approx(float(fx["atk_spd_pct"]), 0.15), "猫抓板 3 级=攻速+15%")
	fx = TECH.effects("bell", 1)
	_check(fx["interest_mult"] == 1.5, "招财铃=利息×1.5")
	fx = TECH.effects("night", 1)
	_check(fx["night_atk_pct"] == 0.1, "夜视=前5波攻击+10%")
	fx = TECH.effects("mint", 1)
	_check(fx["skill_dmg_pct"] == 0.15, "猫薄荷狂热=技能伤害+15%")
	# 满级
	_check(int(TECH.TECHS["night"]["max_level"]) == 1, "夜视满级=1 级")
	_check(int(TECH.TECHS["discount"]["max_level"]) == 3, "打折研究满级=3 级")
	if _fails == 0:
		print("[PASS] 全部科技测试通过（%d 项）" % _checks)
	else:
		print("[FAIL] %d/%d 失败" % [_fails, _checks])
	quit()

func _check(cond: bool, label: String) -> void:
	_checks += 1
	if cond:
		print("[OK] " + label)
	else:
		_fails += 1
		print("[FAIL] " + label)
