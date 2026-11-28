extends SceneTree
# v1.4 剧情漫画+成就墙集成测试：加载主场景、驱动状态机黑盒验证
# 用法 godot --headless --path miaoxing --script res://tools/test_story.gd
# 需要 APPDATA 重定向到可写目录（bash: export APPDATA='D:\ai_soft\dsh\miaoxing\godot_appdata'）

var step := 0
var main: Node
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
	root.size = Vector2i(1280, 720)
	var err := change_scene_to_file("res://scenes/main_td.tscn")
	print("[TEST] change_scene err=", err)
	process_frame.connect(_tick)

func _tick() -> void:
	step += 1
	if step == 2:
		main = current_scene
		if main == null:
			print("[FAIL] 主场景未加载")
			quit(1)
			return
		_chk(main.state == "menu", "初始为菜单态")
		main._start_game()  # 无存档 story_seen 空 → 应进 story
	elif step == 3:
		_chk(main.state == "story", "开场进漫画态（实际 %s）" % main.state)
		_chk(main._story_ch == 1, "漫画章节=1")
		_chk(main._story_idx == 0, "漫画格=1")
		_chk(main.story_layer != null and main.story_layer.visible, "漫画层可见")
		_chk(main._story_lbl.text != "" or (main._story_tex.texture != null and main._story_tex.visible), "漫画内容显示（图或文字回退）")
		main._story_next()  # 第2格
		main._story_next()  # 第3格
		main._story_next()  # finish → intro
	elif step == 4:
		_chk(main.state == "intro", "三格后进 intro（实际 %s）" % main.state)
		_chk(main._save["story_seen"].has(1), "story_seen 已记章 1")
		_chk(not main.story_layer.visible, "漫画层已隐藏")
		# 第二次开局：已看过漫画 → 直接 intro
		main.state = "menu"
		main._start_game()
	elif step == 5:
		_chk(main.state == "intro", "已看过章 1 → 跳过漫画直接 intro（实际 %s）" % main.state)
		# 成就墙
		main.state = "menu"
		main._open_achieve()
	elif step == 6:
		_chk(main.achieve_layer != null and main.achieve_layer.visible, "成就墙打开")
		_chk(main._ach_rows.size() == 16, "16 行槽位")
		_chk(main._count_unclaimed() == 0, "无成就时可领数=0")
		# 解锁一个成就再领奖
		main._save["achievements"]["b_first_win"] = true
		main._ach_refresh()
	elif step == 7:
		_chk(main._count_unclaimed() == 1, "解锁后未领=1")
		main._ach_claim_all()
	elif step == 8:
		_chk(int(main._save["money"]) == 50, "一键领奖入账 50（实际 %d）" % int(main._save["money"]))
		_chk(main._save["claimed"].has("b_first_win"), "已标记领取")
		_chk(main._count_unclaimed() == 0, "领后未领数归零")
		main._ach_tab_set("easter")
	elif step == 9:
		_chk(main._ach_tab == "easter", "切到彩蛋 tab")
		main._open_story_review()
	elif step == 10:
		_chk(main.state == "story" and main._play_review, "剧情回看模式")
		main._story_next()
		main._story_next()
		main._story_next()
	elif step == 11:
		_chk(main.state == "menu", "回看结束回主菜单（实际 %s）" % main.state)
		print("[RESULT] checks=%d fails=%d" % [checks, fails])
		if fails == 0:
			print("[PASS] 剧情与成就墙集成测试通过")
		quit(0 if fails == 0 else 1)
