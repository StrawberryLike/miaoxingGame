extends SceneTree
# v1.3 章节数据层单测：用法 godot --headless --path miaoxing --script res://tools/test_chapter.gd

var checks := 0
var fails := 0

func _chk(cond: bool, name: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("[FAIL] %s" % name)
	else:
		print("[OK] %s" % name)

func _init() -> void:
	var C := load("res://scripts/chapter_data.gd")
	# 1. 4 章且字段齐全
	_chk(C.chapter_count() == 4, "章数=4")
	for i in C.chapter_count():
		var ch: Dictionary = C.get_chapter(i + 1)
		_chk(not ch.is_empty(), "章%d 非空" % (i + 1))
		for key in ["name", "waves", "cafe_door", "spawn_holes", "cat_spots", "effect", "boss", "bg"]:
			_chk(ch.has(key), "章%d 有字段 %s" % [i + 1, key])
		_chk(ch["waves"] >= 10, "章%d 波数合理(%d)" % [i + 1, ch["waves"]])
		_chk(ch["spawn_holes"].size() >= 1, "章%d 洞口>=1" % (i + 1))
		_chk(ch["cat_spots"].size() >= 6, "章%d 猫位>=6" % (i + 1))
	# 2. 章差异
	_chk(C.get_chapter(2)["effect"] == "mouse_speed_20", "章2 鼠速+20%")
	_chk(C.get_chapter(3)["effect"] == "pool_regen", "章3 水池回血")
	_chk(C.get_chapter(4)["effect"] == "snow_slow", "章4 全场减速")
	# 3. BOSSES 表
	_chk(C.BOSSES.has("shuwang") and C.BOSSES.has("lajiche") and C.BOSSES.has("wuyawang") and C.BOSSES.has("xuebengshou"), "4 Boss 齐")
	for bk in ["shuwang", "lajiche", "wuyawang", "xuebengshou"]:
		var bc: Dictionary = C.BOSSES[bk]
		_chk(bc.has("name") and bc.has("hp") and bc.has("speed"), "Boss %s 字段齐" % bk)
		_chk(bc["hp"] >= 1200.0, "Boss %s 血量>=1200" % bk)
	# 4. 章→Boss 对应
	for i in C.chapter_count():
		var ch: Dictionary = C.get_chapter(i + 1)
		_chk(C.BOSSES.has(ch["boss"]), "章%d 的 Boss 在表内" % (i + 1))
	# 5. EFFECTS 参数表
	_chk(C.EFFECTS.has("mouse_speed_20") and C.EFFECTS.has("pool_regen") and C.EFFECTS.has("snow_slow"), "场地效果 3 项齐")
	_chk(C.EFFECTS["pool_regen"].has("pool_pos") and C.EFFECTS["pool_regen"].has("pool_radius"), "水池参数齐")

	print("[RESULT] checks=%d fails=%d" % [checks, fails])
	if fails == 0:
		print("[PASS] 全部章节测试通过")
	quit(0 if fails == 0 else 1)
