extends SceneTree
# v1.4 成就系统单测：用法 godot --headless --path miaoxing --script res://tools/test_achieve.gd

var checks := 0
var fails := 0

func _chk(cond: bool, name: String) -> void:
	checks += 1
	if not cond:
		fails += 1
		print("[FAIL] %s" % name)
	else:
		print("[OK] %s" % name)

func _empty_save() -> Dictionary:
	return {
		"money": 0, "adopted": [], "facilities": {}, "stars": {},
		"achievements": {}, "claimed": {}, "story_seen": [],
		"stats": {"kills": 0, "boss_kills": 0, "games": 0, "wins": 0,
			"guests": 0, "rerolls": 0, "failures": 0, "skills_used": 0, "adoptions": 0},
		"guests_met": [], "awakened": [], "chapters_won": [],
		"team_streak": 0, "last_roster": [],
	}

func _empty_run() -> Dictionary:
	return {
		"win": false, "wave": 0, "hearts": 0, "fish": 0, "kills": 0, "boss_kills": 0,
		"bells": 0, "skills_used": 0, "skill_damage": 0,
		"no_hit_waves": 0, "any_down": false, "tech_total": 0, "roster_full": false,
		"star3_any": false, "combo10": false, "refuse_swaps": 0, "pool_heal": 0.0,
		"shield_boss_blocked": false, "bought_any": false,
		"roster_all_n": false, "roster_all_sr": false, "roster_all_ssr": false,
		"chapter": 1, "pool_size": 3, "stars3_count": 0, "has_ssr3": false,
	}

func _init() -> void:
	var A := load("res://scripts/achieve_data.gd")
	# 1. 配置完整性与数量
	var n_battle := 0
	var n_collect := 0
	var n_easter := 0
	var ids: Array = []
	for id in A.ACHIEVES:
		var c: Dictionary = A.ACHIEVES[id]
		ids.append(id)
		_chk(c.has("name") and c.has("desc") and c.has("category"), "成就 %s 字段齐" % id)
		_chk(A.CATEGORY_REWARD.has(str(c["category"])), "成就 %s 分类合法" % id)
		match str(c["category"]):
			"battle": n_battle += 1
			"collect": n_collect += 1
			"easter": n_easter += 1
	_chk(ids.size() == 40, "成就总数=40（实际 %d）" % ids.size())
	_chk(n_battle == 14 and n_collect == 16 and n_easter == 10, "分类 14/16/10（实际 %d/%d/%d）" % [n_battle, n_collect, n_easter])
	# 2. 奖励映射
	_chk(A.reward("b_first_win") == 50, "战斗奖励 50")
	_chk(A.reward("c_adopt_first") == 100, "收集奖励 100")
	_chk(A.reward("e_afk_win") == 150, "彩蛋奖励 150")
	_chk(A.reward("no_such") == 0, "未知 id 奖励 0")
	# 3. 剧情数据
	_chk(A.STORY.size() == 4, "剧情 4 章")
	for ch in A.STORY:
		_chk(A.STORY[ch].size() == 3, "章 %d 有 3 格" % ch)
		for p in A.STORY[ch]:
			_chk(p.has("img") and p.has("text") and str(p["text"]) != "", "章 %d 格字段齐" % ch)
	# 4. 空输入不解锁
	_chk(A.check_all(_empty_save(), _empty_run()).is_empty(), "空存档空局 → 无新解锁")
	# 5. b_first_win
	var s := _empty_save()
	s["stats"]["wins"] = 1
	var r := _empty_run()
	r["win"] = true
	_chk(A.check_all(s, r).has("b_first_win"), "首胜解锁")
	s["stats"]["wins"] = 2
	_chk(not A.check_all(s, r).has("b_first_win"), "第二胜不再解锁首胜")
	# 6. b_wave10
	s = _empty_save()
	r = _empty_run()
	r["wave"] = 10
	_chk(A.check_all(s, r).has("b_wave10"), "第 10 波解锁")
	r["wave"] = 9
	_chk(not A.check_all(s, r).has("b_wave10"), "第 9 波不解锁")
	# 7. b_kill_100（累计）
	s = _empty_save()
	s["stats"]["kills"] = 99
	r = _empty_run()
	r["kills"] = 1
	_chk(A.check_all(s, r).has("b_kill_100"), "累计击杀 100 解锁")
	r["kills"] = 0
	_chk(not A.check_all(s, r).has("b_kill_100"), "累计 99 不解锁")
	# 8. b_full_hearts
	s = _empty_save()
	r = _empty_run()
	r["win"] = true
	r["hearts"] = 10
	_chk(A.check_all(s, r).has("b_full_hearts"), "满心通关解锁")
	# 9. b_all_chapters
	s = _empty_save()
	s["chapters_won"] = [1, 2, 3, 4]
	_chk(A.check_all(s, _empty_run()).has("b_all_chapters"), "全章通关解锁")
	# 10. c_save_5000 / 20000
	s = _empty_save()
	s["money"] = 5000
	_chk(A.check_all(s, _empty_run()).has("c_save_5000"), "存款 5000 解锁")
	s["money"] = 19999
	var got: Array = A.check_all(s, _empty_run())
	_chk(not got.has("c_save_20000"), "存款 19999 不解锁 20000")
	# 11. c_facility_5 / 15
	s = _empty_save()
	s["facilities"] = {"cat_tree": 1, "fish_pond": 1, "cozy_den": 1, "sign": 1, "catnip_set": 1}
	_chk(A.check_all(s, _empty_run()).has("c_facility_5"), "五设施 1 级解锁")
	s["facilities"] = {"cat_tree": 3, "fish_pond": 3, "cozy_den": 3, "sign": 3, "catnip_set": 2}
	_chk(not A.check_all(s, _empty_run()).has("c_facility_15"), "设施未全 3 级不解锁")
	# 12. c_cats_15 / c_ssr_3
	s = _empty_save()
	r = _empty_run()
	r["pool_size"] = 15
	_chk(A.check_all(s, r).has("c_cats_15"), "图鉴 15 只解锁")
	r = _empty_run()
	r["has_ssr3"] = true
	_chk(A.check_all(s, r).has("c_ssr_3"), "三大 SSR 齐解锁")
	# 13. c_awaken_3
	s = _empty_save()
	s["awakened"] = ["daju", "yetong", "yunduo"]
	_chk(A.check_all(s, _empty_run()).has("c_awaken_3"), "首发三猫觉醒解锁")
	# 14. e_team_common / e_afk_win
	s = _empty_save()
	r = _empty_run()
	r["win"] = true
	r["roster_all_n"] = true
	_chk(A.check_all(s, r).has("e_team_common"), "全 N 阵容通关解锁")
	r = _empty_run()
	r["win"] = true
	r["chapter"] = 1
	r["bought_any"] = false
	_chk(A.check_all(s, r).has("e_afk_win"), "第一章不买猫通关解锁")
	r["bought_any"] = true
	_chk(not A.check_all(s, r).has("e_afk_win"), "买过猫不解锁猫之信任")
	# 15. e_star_money / e_same_team_3
	s = _empty_save()
	s["money"] = 666
	_chk(A.check_all(s, _empty_run()).has("e_star_money"), "存款 666 解锁")
	s = _empty_save()
	s["team_streak"] = 3
	_chk(A.check_all(s, _empty_run()).has("e_same_team_3"), "连续 3 局同阵容解锁")
	# 16. e_no_death
	s = _empty_save()
	r = _empty_run()
	r["wave"] = 5
	r["any_down"] = false
	_chk(A.check_all(s, r).has("e_no_death"), "无瘫倒过解锁")
	r["any_down"] = true
	_chk(not A.check_all(s, r).has("e_no_death"), "瘫倒过不解锁")
	# 17. 已解锁不重复返回
	s = _empty_save()
	s["achievements"] = {"b_wave10": true}
	r = _empty_run()
	r["wave"] = 12
	_chk(not A.check_all(s, r).has("b_wave10"), "已解锁不重复返回")
	# 18. progress_text
	s = _empty_save()
	s["stats"]["kills"] = 12
	var pt: String = A.progress_text("b_kill_100", s, _empty_run())
	_chk(pt.contains("12/100"), "进度文本含 12/100（%s）" % pt)
	# 19. e_skill_perfect
	s = _empty_save()
	r = _empty_run()
	r["skill_damage"] = 500
	_chk(A.check_all(s, r).has("e_skill_perfect"), "技能伤害 500 解锁")
	# 20. c_shield_save / b_combo10
	s = _empty_save()
	r = _empty_run()
	r["shield_boss_blocked"] = true
	_chk(A.check_all(s, r).has("c_shield_save"), "护盾挡 Boss 解锁")
	r = _empty_run()
	r["combo10"] = true
	_chk(A.check_all(s, r).has("b_combo10"), "10 连杀解锁")

	print("[RESULT] checks=%d fails=%d" % [checks, fails])
	if fails == 0:
		print("[PASS] 全部成就测试通过")
	quit(0 if fails == 0 else 1)
