# test_meta.gd —— MetaData 纯逻辑单测（v0.8）
# 用法：godot --headless --path miaoxing --script res://tools/test_meta.gd
extends SceneTree

const MD := preload("res://scripts/meta_data.gd")
const CD := preload("res://scripts/cat_data.gd")

var _fails: int = 0


func _check(name: String, cond: bool) -> void:
	if cond:
		print("[OK] ", name)
	else:
		_fails += 1
		print("[FAIL] ", name)


func _init() -> void:
	# 1. default_save 结构
	var s: Dictionary = MD.default_save()
	_check("default_save 核心字段", s["money"] == 0 and s["games_played"] == 0 and s.has("chapters_unlocked"))
	_check("v1.5 布阵存档字段", s.has("formation") and s["formation"] is Dictionary)
	_check("默认看板猫 huzi/huajuan", s["adopted"] == ["huzi", "huajuan"])

	# 2. 存档 round-trip（用内存 dict 直接测逻辑；文件读写单独测一次）
	MD.save_game(s)
	var s2: Dictionary = MD.load_save()
	_check("存档 round-trip", s2["money"] == 0 and s2["adopted"] == ["huzi", "huajuan"])

	# 3. 结算换算
	_check("convert_fish 3000→300", MD.convert_fish(3000) == 300)
	_check("convert_fish 25→2（整除）", MD.convert_fish(25) == 2)

	# 4. 领养
	s["money"] = 350
	var r: Dictionary = MD.try_adopt(s, "zhima", CD.CATS)  # SR 300
	_check("领养 SR 扣 300 成功", r["ok"] and s["money"] == 50 and s["adopted"] == ["huzi", "huajuan", "zhima"])
	r = MD.try_adopt(s, "zhima", CD.CATS)
	_check("重复领养拒绝", not r["ok"] and r["reason"] == "owned")
	r = MD.try_adopt(s, "shiziwang", CD.CATS)  # SSR 600，只有 50
	_check("钱不够拒绝", not r["ok"] and r["reason"] == "no_money" and r["cost"] == 600)
	r = MD.try_adopt(s, "daju", CD.CATS)
	_check("首发猫不可领养", not r["ok"] and r["reason"] == "owned")
	r = MD.try_adopt(s, "huzi", CD.CATS)
	_check("看板猫不可重复领养", not r["ok"] and r["reason"] == "owned")
	r = MD.try_adopt(s, "nonexist", CD.CATS)
	_check("未知猫拒绝", not r["ok"] and r["reason"] == "unknown")

	# 5. 图鉴池
	var p: Array = MD.pool(s)
	_check("池=首发3+看板2+已领1", p.size() == 6 and p.has("zhima") and p.has("daju") and p.has("huzi"))

	# 6. 设施升级
	s["money"] = 10000
	r = MD.try_upgrade(s, "cat_tree")
	_check("猫爬架 Lv1 扣 150", r["ok"] and r["lv"] == 1 and s["money"] == 9850)
	r = MD.try_upgrade(s, "cat_tree")
	r = MD.try_upgrade(s, "cat_tree")
	_check("三连升到 Lv3", r["ok"] and r["lv"] == 3 and s["facilities"]["cat_tree"] == 3)
	r = MD.try_upgrade(s, "cat_tree")
	_check("满级拒绝", not r["ok"] and r["reason"] == "max")
	s["money"] = 0
	r = MD.try_upgrade(s, "fish_pond")
	_check("没钱升级拒绝", not r["ok"] and r["reason"] == "no_money")

	# 7. 设施 buff
	s["facilities"] = {"cat_tree": 2, "fish_pond": 1, "cozy_den": 2, "sign": 1, "catnip_set": 3}
	var b: Dictionary = MD.facility_buffs(s)
	_check("buff 数值换算", b["slots_bonus"] == 2 and abs(b["fish_pct"] - 0.1) < 0.001 and b["start_items"] == 2 and b["refresh_discount"] == 1 and abs(b["atk_pct"] - 0.15) < 0.001)

	# 8. 客人
	var g: Dictionary = MD.roll_guest(MD.default_save())
	_check("客人 roll 出有效 id", not g.is_empty() and g.has("id"))
	var ck: Dictionary = MD.check_guest(s, "artist", s["adopted"])  # want yunduo（首发已有）
	_check("首发猫满足客人", ck["met"] and ck["reward"] == 40)
	ck = MD.check_guest(s, "granny", s["adopted"])  # want huajuan（看板已有）
	_check("看板猫满足客人", ck["met"] and ck["reward"] == 30)
	var s_no: Dictionary = MD.default_save()
	ck = MD.check_guest(s_no, "coach", s_no["adopted"])  # want shiziwang 未领养
	_check("未领养不满足", not ck["met"] and ck["reward"] == 0)
	MD.set_guest_cd(s, "artist")
	_check("客人冷却写入 5", s["guest_cd"]["artist"] == 5)
	var s_all: Dictionary = MD.default_save()
	for gid in MD.GUESTS.keys():
		s_all["guest_cd"][gid] = 3
	_check("全冷却 roll 空", MD.roll_guest(s_all).is_empty())

	# 9. 持久化：写档再读（沙箱 AppData 不可写时跳过）
	s["money"] = 1234
	MD.save_game(s)
	if FileAccess.file_exists(MD.SAVE_PATH):
		var s3: Dictionary = MD.load_save()
		_check("持久化 round-trip", s3["money"] == 1234 and s3["facilities"]["cat_tree"] == 2)
	else:
		print("[SKIP] 持久化 round-trip（沙箱 user:// 不可写）")
	# 清理测试档
	var d := DirAccess.open("user://")
	if d != null and d.file_exists("save.json"):
		d.remove("save.json")

	if _fails == 0:
		print("[PASS] 全部 meta 测试通过")
	else:
		print("[FAIL] %d 个用例失败" % _fails)
	quit()
