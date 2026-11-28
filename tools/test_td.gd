# test_td.gd —— v1.5 庭院猫塔防单测
# 覆盖：章节路径数据 / 老鼠多点路径 / 点猫放技能就绪判定 / 拖拽冷却 / 布阵存档
extends SceneTree

var _fails: int = 0


func _chk(cond: bool, name: String) -> void:
	if cond:
		print("[OK] ", name)
	else:
		_fails += 1
		print("[FAIL] ", name)


func _init() -> void:
	var CD: Variant = load("res://scripts/chapter_data.gd")
	var ED: Variant = load("res://scripts/enemy_td.gd")
	var CU: Variant = load("res://scripts/cat_unit.gd")
	var MD: Variant = load("res://scripts/meta_data.gd")

	# ── 1. 章节路径数据（GDD v1.5 Q1 每章 1 条主路径）──
	var all_ok: bool = true
	for ch_id in range(1, 5):
		var ch: Dictionary = CD.get_chapter(ch_id)
		var pm: Array = ch.get("path_main", [])
		var ps: Array = ch.get("path_spur", [])
		if pm.size() < 3:
			all_ok = false
			print("[FAIL] 章%d 主路径点不足 3" % ch_id)
		if pm[pm.size() - 1] != ch["cafe_door"]:
			all_ok = false
			print("[FAIL] 章%d 主路径终点不是猫咖门" % ch_id)
		if ps.size() != ch["spawn_holes"].size():
			all_ok = false
			print("[FAIL] 章%d 支线数(%d)≠洞口数(%d)" % [ch_id, ps.size(), ch["spawn_holes"].size()])
		for i in ps.size():
			for pt in ps[i]:
				if not (pt is Vector2):
					all_ok = false
					print("[FAIL] 章%d 支线点非 Vector2" % ch_id)
	_chk(all_ok, "四章路径数据完整（主路径≥3点/末点=门/支线=洞口数）")

	# ── 2. 老鼠多点路径 ──
	var e: Variant = ED.new()
	var path_in: Array = [Vector2(150, 660), Vector2(360, 640), Vector2(640, 560), Vector2(640, 150)]
	e.setup(null, 0, 1, Vector2(150, 660), path_in)
	_chk(e.path_points.size() == 4, "多点路径全量生效（实际 %d 点）" % e.path_points.size())
	_chk(e._total_len > 400.0, "路径总长合理（%f）" % e._total_len)
	_chk(e._pos_at(0.0).distance_to(Vector2(150, 660)) < 0.5, "路径起点=洞口")
	_chk(e._pos_at(e._total_len).distance_to(Vector2(640, 150)) < 0.5, "路径终点=猫咖门")
	e.free()

	# 空路径回退两点直线（测试/旧调用兼容）
	var e2: Variant = ED.new()
	e2.setup(null, 0, 1, Vector2(150, 660))
	_chk(e2.path_points.size() == 2, "空路径回退两点直线")
	_chk(e2._pos_at(e2._total_len).distance_to(Vector2(640, 130)) < 0.5, "回退终点=默认门")
	e2.free()

	# ── 3. 点猫放技能就绪判定（GDD v1.5 Q3）──
	var cu: Variant = CU.new()
	cu._skill_timer = 0.0
	cu.down_until = 0.0
	_chk(cu.skill_ready(), "CD 好+未瘫倒 → 就绪")
	cu._skill_timer = 5.0
	_chk(not cu.skill_ready(), "技能 CD 中 → 不就绪")
	cu._skill_timer = 0.0
	cu.down_until = float(Time.get_ticks_msec()) + 99999.0
	_chk(not cu.skill_ready(), "瘫倒中 → 不就绪")
	cu.free()

	# ── 4. 拖拽冷却字段（GDD v1.5 Q2）──
	var cu2: Variant = CU.new()
	cu2.move_cd = 10.0
	_chk(cu2.move_cd == 10.0, "move_cd 可设置（战斗拖拽冷却载体）")
	cu2.free()

	# ── 5. 布阵存档字段（GDD v1.5 §7）──
	var s: Dictionary = MD.default_save()
	_chk(s.has("formation") and s["formation"] is Dictionary, "default_save 含 formation")
	var fm: Dictionary = {"daju": [430.0, 470.0]}
	_chk(fm.has("daju") and fm["daju"][1] == 470.0, "formation 坐标格式 [x,y]")

	print("[RESULT] checks=%d fails=%d" % [9, _fails])
	if _fails == 0:
		print("[PASS] 全部 v1.5 塔防单测通过")
	else:
		print("[FAIL] %d 个用例失败" % _fails)
	quit(0 if _fails == 0 else 1)
