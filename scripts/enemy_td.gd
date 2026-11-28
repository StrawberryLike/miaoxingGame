extends Node2D
# 老鼠：沿蜿蜒小路从洞口走向猫咖。到达终点扣猫咖 1 心。

enum Kind { NORMAL, FAST, FAT, BIG, BURROW, SHIELD, BOSS }

const KIND_CONF := {
	Kind.NORMAL: {"hp": 32.0, "speed": 48.0, "radius": 11.0, "color": Color(0.62, 0.60, 0.58), "fish": 3},
	Kind.FAST:   {"hp": 18.0, "speed": 80.0, "radius": 8.0, "color": Color(0.82, 0.36, 0.32), "fish": 3},
	Kind.FAT:    {"hp": 64.0, "speed": 34.0, "radius": 17.0, "color": Color(0.45, 0.56, 0.78), "fish": 6},
	Kind.BIG:    {"hp": 130.0, "speed": 36.0, "radius": 22.0, "color": Color(0.55, 0.40, 0.26), "fish": 15},
	Kind.BURROW: {"hp": 70.0, "speed": 46.0, "radius": 12.0, "color": Color(0.78, 0.56, 0.24), "fish": 8},
	Kind.SHIELD: {"hp": 100.0, "speed": 32.0, "radius": 16.0, "color": Color(0.52, 0.52, 0.58), "fish": 8},
	Kind.BOSS:   {"hp": 1200.0, "speed": 22.0, "radius": 88.0, "color": Color(0.42, 0.28, 0.20), "fish": 60},
}
# 真精灵（assets/sprites/）；不存在则回退几何绘制
const KIND_SPRITE := {
	Kind.NORMAL: "enemy_normal",
	Kind.FAST: "enemy_fast",
	Kind.FAT: "enemy_fat",
	Kind.BIG: "enemy_big",
	Kind.BURROW: "enemy_burrow",
	Kind.SHIELD: "enemy_shield",
	Kind.BOSS: "enemy_boss",
}
const KIND_SCALE := {
	Kind.NORMAL: 0.28, Kind.FAST: 0.26, Kind.FAT: 0.44, Kind.BIG: 0.42,
	Kind.BURROW: 0.30, Kind.SHIELD: 0.38, Kind.BOSS: 1.35,
}

var kind: int = Kind.NORMAL
var main: Variant = null
var path_points: PackedVector2Array = PackedVector2Array()
var _seg_lens: PackedFloat32Array = PackedFloat32Array()
var _total_len: float = 1.0
var progress: float = 0.0          # 已走像素距离
var hp: float = 40.0
var max_hp: float = 40.0
var base_speed: float = 60.0
var fish: int = 3
var slow_power: float = 0.0        # 0~1
var slow_until: float = 0.0        # msec 时间戳
var stun_until: float = 0.0        # msec 时间戳（眩晕/定身期间不移动）
var _dead: bool = false
# 精英机制
var _burrow_timer: float = 6.0     # 钻地鼠：潜地周期
var _burrow_until: float = 0.0     # >0 时潜地（无敌+不动）
var _shell: bool = true            # 举盾鼠：硬壳存在
var _shell_hits: int = 0           # 已受击次数（8 次破壳）
var _crack_until: float = 0.0      # 破壳后 3s 易伤
var _summon_timer: float = 10.0    # Boss：召唤周期
var _burrow_dash_pending: bool = false
var _sprite: Sprite2D = null        # 真精灵（有则优先显示）
var _flash: float = 0.0             # 受击闪白
var _prev_x: float = 0.0            # 用于精灵左右翻转

func setup(p_main: Variant, p_kind: int, p_wave: int, p_spawn: Vector2 = Vector2(640.0, 715.0), p_path: Array = []) -> void:
	main = p_main
	kind = p_kind
	var conf: Dictionary = KIND_CONF[p_kind]
	hp = conf["hp"] * (1.0 + p_wave * 0.06)
	max_hp = hp
	base_speed = conf["speed"]
	fish = conf["fish"]
	# v1.5 塔防路径（GDD v1.5 Q1）：外部传入完整路径（[洞口] + 支线 + 主路径）；空则回退两点直线
	if p_path.size() >= 2:
		path_points = PackedVector2Array()
		for pt in p_path:
			path_points.append(Vector2(pt))
	else:
		# v0.8 防守战回退：出生洞口 → 猫咖门前（两点直线）
		var target: Vector2
		if is_instance_valid(main) and "cafe_door" in main:
			target = main.cafe_door
		elif is_instance_valid(main) and "CAFE_DOOR" in main:
			target = main.CAFE_DOOR
		else:
			target = Vector2(640.0, 130.0)
		path_points = PackedVector2Array([p_spawn, target])
	_recalc_segs()
	# 加载真精灵（不存在则几何回退）
	var tex_path: String = "res://assets/sprites/" + KIND_SPRITE[p_kind] + ".png"
	if ResourceLoader.exists(tex_path):
		_sprite = Sprite2D.new()
		_sprite.texture = load(tex_path)
		_sprite.scale = Vector2(KIND_SCALE[p_kind], KIND_SCALE[p_kind])
		_sprite.position = Vector2(0, -16)
		add_child(_sprite)
	_prev_x = global_position.x
	# 平衡性测试后门：DEBUG_HARD 环境变量放大敌人（正常游玩不存在该变量，无影响）
	if OS.get_environment("DEBUG_HARD") != "":
		hp *= 10.0
		max_hp = hp
		base_speed = conf["speed"] * 1.6
	# v1.3 章节场地效果（main._chapter 配置）
	if is_instance_valid(main) and "chapter_effect" in main:
		match main.chapter_effect:
			"mouse_speed_20":
				base_speed *= 1.2
			"snow_slow":
				apply_slow(0.15, 999999.0)  # 全程减速（雪地）

func _recalc_segs() -> void:
	_seg_lens.clear()
	_total_len = 0.0
	for i in range(path_points.size() - 1):
		var l: float = path_points[i].distance_to(path_points[i + 1])
		_seg_lens.append(l)
		_total_len += l

func _pos_at(p: float) -> Vector2:
	var d: float = clampf(p, 0.0, _total_len)
	for i in range(_seg_lens.size()):
		if d <= _seg_lens[i]:
			var t: float = d / _seg_lens[i] if _seg_lens[i] > 0.0 else 0.0
			return path_points[i].lerp(path_points[i + 1], t)
		d -= _seg_lens[i]
	return path_points[path_points.size() - 1]

func apply_slow(power: float, duration: float) -> void:
	if kind == Kind.BURROW:
		return  # 钻地鼠免疫减速
	slow_power = maxf(slow_power, power)
	var now_ms: float = float(Time.get_ticks_msec())
	slow_until = maxf(slow_until, now_ms + duration * 1000.0)

# 眩晕/定身（技能用）：期间完全停止移动
func stun(duration: float) -> void:
	var now_ms: float = float(Time.get_ticks_msec())
	stun_until = maxf(stun_until, now_ms + duration * 1000.0)

# 沿路径击退：progress 倒退 dist 像素（不倒退出洞口）
func knockback(dist: float) -> void:
	progress = maxf(0.0, progress - dist)
	global_position = _pos_at(progress)
	_update_dir()

func take_hit(damage: float) -> void:
	if _dead:
		return
	var now_ms: float = float(Time.get_ticks_msec())
	if kind == Kind.BURROW and now_ms < _burrow_until:
		return  # 潜地无敌
	_flash = 0.15
	var dealt: float = damage
	if kind == Kind.SHIELD:
		if _shell:
			dealt = damage * 0.1  # 硬壳减伤 90%
			_shell_hits += 1
			if _shell_hits >= 8:
				_shell = false
				_crack_until = now_ms + 3000.0
				if is_instance_valid(main) and main.has_method("float_text"):
					main.float_text("壳碎了！", global_position + Vector2(0, -40), Color(0.7, 0.85, 1.0), 18, 0.9, -40.0)
		elif now_ms < _crack_until:
			dealt = damage * 2.0  # 破壳易伤
	hp -= dealt
	if hp <= 0.0:
		die()

func die() -> void:
	if _dead:
		return
	_dead = true
	if is_instance_valid(main) and main.has_method("on_enemy_killed"):
		main.on_enemy_killed(self)
	queue_free()

# 到达猫咖扣心数：Boss 扣 3
func heart_cost() -> int:
	return 3 if kind == Kind.BOSS else 1

func _process(delta: float) -> void:
	if _dead:
		return
	var now_ms: float = float(Time.get_ticks_msec())
	_update_sprite(delta, now_ms)
	if now_ms < stun_until:
		queue_redraw()
		return  # 定身：不移动
	# 钻地鼠潜地循环
	if kind == Kind.BURROW:
		if now_ms >= _burrow_until:
			if _burrow_dash_pending:
				# 潜地结束瞬间前冲 80px
				progress = minf(_total_len, progress + 80.0)
				_burrow_dash_pending = false
				if is_instance_valid(main) and main.has_method("fx_burst"):
					main.fx_burst(global_position, Color(0.78, 0.56, 0.24), 10)
			_burrow_timer -= delta
			if _burrow_timer <= 0.0:
				_burrow_until = now_ms + 600.0   # 潜地 0.6s（无敌）
				_burrow_timer = 6.0
				_burrow_dash_pending = true
		else:
			queue_redraw()
			return  # 潜地中：不动
	# Boss 机制（v1.3 章节专属，按 boss_id 分流）
	if kind == Kind.BOSS:
		_summon_timer -= delta
		if _summon_timer <= 0.0:
			_boss_act()
	if now_ms > slow_until:
		slow_power = 0.0
	var speed: float = base_speed * (1.0 - slow_power)
	progress += speed * delta
	if progress >= _total_len:
		progress = _total_len
		if is_instance_valid(main) and main.has_method("on_enemy_reached"):
			main.on_enemy_reached(self)
		queue_free()
		return
	global_position = _pos_at(progress)
	_update_dir()

func _update_dir() -> void:
	if _sprite == null:
		return
	var dx: float = global_position.x - _prev_x
	if absf(dx) > 0.01:
		_sprite.flip_h = dx < 0.0
	_prev_x = global_position.x

# v1.3 Boss 行为（按 boss_id）：shuwang 召唤 3 普通 / lajiche 冲撞+2 快鼠 / wuyawang 轰炸猫+4 小乌鸦 / xuebengshou 碾压+3 举盾
var boss_id: String = "shuwang"
var boss_name: String = "鼠王"

func _boss_act() -> void:
	if not (is_instance_valid(main) and main.has_method("_spawn_one")):
		return
	match boss_id:
		"lajiche":
			_summon_timer = 8.0
			# 直线冲撞：progress 突进 300px（撞飞路径附近的猫不实现碰撞，仅突进+震屏）
			progress += 300.0
			if main.has_method("shake"):
				main.shake(0.5)
			for i in 2:
				main._spawn_one(Kind.FAST, main.wave)
			if main.has_method("float_text"):
				main.float_text("垃圾车鼠 全速冲撞！", Vector2(640, 300), Color(0.75, 0.6, 0.35), 20, 1.0, -40.0)
		"wuyawang":
			_summon_timer = 12.0
			# 俯冲轰炸：随机 3 只猫各受 10 伤
			var targets: Array = []
			if "cat_units" in main:
				for cu in main.cat_units:
					if is_instance_valid(cu):
						targets.append(cu)
			var rng := RandomNumberGenerator.new()
			rng.randomize()
			for i in mini(3, targets.size()):
				var cu2: Variant = targets[rng.randi_range(0, targets.size() - 1)]
				if cu2.has_method("take_damage"):
					cu2.take_damage(10.0)
				if main.has_method("fx_burst"):
					main.fx_burst(cu2.global_position, Color(0.35, 0.3, 0.5), 8)
			for i in 4:
				main._spawn_one(Kind.NORMAL, main.wave)
			if main.has_method("float_text"):
				main.float_text("乌鸦王 俯冲轰炸！", Vector2(640, 300), Color(0.6, 0.5, 0.8), 20, 1.0, -40.0)
		"xuebengshou":
			_summon_timer = 10.0
			# 滚雪球：全场猫各受 8 伤（碾压）
			if "cat_units" in main:
				for cu in main.cat_units:
					if is_instance_valid(cu) and cu.has_method("take_damage"):
						cu.take_damage(8.0)
						if main.has_method("fx_burst"):
							main.fx_burst(cu.global_position, Color(0.85, 0.9, 1.0), 6)
			for i in 3:
				main._spawn_one(Kind.SHIELD, main.wave)
			if main.has_method("float_text"):
				main.float_text("雪崩兽 滚来雪球！", Vector2(640, 300), Color(0.8, 0.9, 1.0), 20, 1.0, -40.0)
		_:
			_summon_timer = 10.0
			for i in 3:
				main._spawn_one(Kind.NORMAL, main.wave)
			if main.has_method("float_text"):
				main.float_text("%s召唤了小弟！" % boss_name, Vector2(640, 300), Color(0.9, 0.5, 0.3), 20, 1.0, -40.0)

func _update_sprite(delta: float, now_ms: float) -> void:
	if _sprite == null:
		return
	_flash = maxf(0.0, _flash - delta)
	var m: Color = Color(1, 1, 1, 1)
	if kind == Kind.BURROW and now_ms < _burrow_until:
		m = Color(0.72, 0.66, 0.52, 0.18)  # 潜地：半透明土色
	elif kind == Kind.SHIELD and not _shell and now_ms < _crack_until:
		m = Color(1.35, 0.85, 0.5, 1.0)    # 破壳易伤：橙红
	if _flash > 0.0:
		m = Color(1.7, 1.7, 1.7, m.a)      # 受击闪白
	_sprite.modulate = m

func _draw() -> void:
	var conf: Dictionary = KIND_CONF[kind]
	var r: float = conf["radius"]
	var col: Color = conf["color"]
	var now_ms: float = float(Time.get_ticks_msec())
	# 钻地鼠潜地中：只画小土堆
	if kind == Kind.BURROW and now_ms < _burrow_until:
		draw_circle(Vector2.ZERO, r * 0.6, col.darkened(0.35))
		draw_circle(Vector2(-3, -2), 2.0, Color(0.95, 0.85, 0.5))
		return
	if _sprite != null:
		# 破壳易伤标记
		if kind == Kind.SHIELD and not _shell and now_ms < _crack_until:
			draw_circle(Vector2.ZERO, r * 0.6, Color(0.95, 0.6, 0.25, 0.35))
		# 定身标记：头顶问号
		if now_ms < stun_until:
			draw_circle(Vector2(0, -r - 14.0), r * 0.5, Color(0.95, 0.9, 0.3, 0.85))
			draw_string(ThemeDB.fallback_font, Vector2(-4.0, -r - 8.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.15, 0.12, 0.05))
		_draw_hp_bar(r)
		if kind == Kind.BOSS:
			draw_string(ThemeDB.fallback_font, Vector2(-r, -r - 22.0), boss_name, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(1.0, 0.85, 0.4))
		return
	# 尾巴
	draw_line(Vector2.ZERO, Vector2(-r * 1.6, -r * 0.2), Color(0.85, 0.72, 0.72), 2.0)
	# 身体
	draw_circle(Vector2.ZERO, r, col)
	# Boss 头顶王冠标记
	if kind == Kind.BOSS:
		draw_circle(Vector2(-r * 0.25, -r * 1.15), r * 0.28, Color(0.95, 0.8, 0.25))
		draw_circle(Vector2(0, -r * 1.3), r * 0.28, Color(0.95, 0.8, 0.25))
		draw_circle(Vector2(r * 0.25, -r * 1.15), r * 0.28, Color(0.95, 0.8, 0.25))
	# 举盾鼠：盾牌
	if kind == Kind.SHIELD and _shell:
		draw_arc(Vector2(r * 0.5, 0), r * 1.1, -PI / 2.0, PI / 2.0, 16, Color(0.75, 0.75, 0.8), 4.0)
		draw_arc(Vector2(r * 0.5, 0), r * 0.9, -PI / 2.0, PI / 2.0, 12, Color(0.55, 0.55, 0.62), 2.0)
	elif kind == Kind.SHIELD and float(Time.get_ticks_msec()) < _crack_until:
		draw_circle(Vector2.ZERO, r * 0.5, Color(0.95, 0.6, 0.25, 0.35))  # 破壳易伤标记
	# 耳朵
	draw_circle(Vector2(-r * 0.5, -r * 0.85), r * 0.45, col)
	draw_circle(Vector2(r * 0.5, -r * 0.85), r * 0.45, col)
	# 眼睛（Boss 红光大眼）
	if kind == Kind.BOSS:
		draw_circle(Vector2(r * 0.32, -r * 0.15), r * 0.2, Color(1.0, 0.2, 0.1))
		draw_circle(Vector2(-r * 0.32, -r * 0.15), r * 0.2, Color(1.0, 0.2, 0.1))
	else:
		draw_circle(Vector2(r * 0.32, -r * 0.15), r * 0.16, Color(0.9, 0.15, 0.12))
		draw_circle(Vector2(-r * 0.32, -r * 0.15), r * 0.16, Color(0.9, 0.15, 0.12))
	# 定身标记：头顶问号（几何回退路径）
	if now_ms < stun_until:
		draw_circle(Vector2(0, -r - 14.0), r * 0.5, Color(0.95, 0.9, 0.3, 0.85))
		draw_string(ThemeDB.fallback_font, Vector2(-4.0, -r - 8.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.15, 0.12, 0.05))
	_draw_hp_bar(r)
	if kind == Kind.BOSS:
		draw_string(ThemeDB.fallback_font, Vector2(-r, -r - 22.0), boss_name, HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 12, Color(1.0, 0.85, 0.4))

# 吟游之诗式信息层：常显血条（黑描边+血格渐变）
func _draw_hp_bar(r: float) -> void:
	var w: float = r * 2.2
	var hp_k: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-w / 2.0 - 1.5, -r - 11.5, w + 3.0, 7.0), Color(0.05, 0.05, 0.07, 0.9))
	draw_rect(Rect2(-w / 2.0, -r - 10.0, w, 4.0), Color(0.22, 0.07, 0.06))
	var bar_col: Color = Color(0.95, 0.32, 0.28).lerp(Color(0.95, 0.8, 0.25), clampf((hp_k - 0.45) * 1.8, 0.0, 1.0))
	draw_rect(Rect2(-w / 2.0, -r - 10.0, w * hp_k, 4.0), bar_col)
