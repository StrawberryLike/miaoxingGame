extends CharacterBody2D

## 玩家橘猫：移动 + 自动武器系统 + 成长属性 + 升级选项

const SPEED := 300.0

var dead := false
var max_hp := 5
var hp := 5
var body_radius := 18.0

var invuln_time := 0.0
var hurt_flash := 0.0

# 战斗属性
var damage := 1.0
var attack_interval := 0.6
var atk_speed_mul := 1.0
var bullet_speed := 520.0
var bullet_speed_mul := 1.0
var magnet_mul := 1.0
var move_speed_mul := 1.0
var crit_chance := 0.0
var scatter_count := 0
var orb_count := 0

# 成长
var exp := 0
var exp_to_next := 5
var level := 1

var attack_timer := 0.0
var facing := Vector2.DOWN
var main

var orb_angles: Array = []
var orb_hit_cd: Array = []

const FOLLOWER_COLORS := [
	Color(0.25, 0.22, 0.28),
	Color(0.88, 0.84, 0.9),
	Color(0.7, 0.7, 0.66),
	Color(0.55, 0.45, 0.38),
	Color(0.5, 0.56, 0.62),
]

const UPGRADES := {
	"scatter": {"name": "散射毛球", "desc": "每次攻击额外 +2 发散射弹", "max": 3},
	"orb": {"name": "环绕毛球", "desc": "+1 颗绕身毛球自动伤敌", "max": 4},
	"atkspd": {"name": "猫爪加速", "desc": "攻击速度 +18%", "max": 5},
	"dmg": {"name": "锋利猫爪", "desc": "毛球伤害 +1", "max": 6},
	"spd": {"name": "轻盈步伐", "desc": "移动速度 +8%", "max": 5},
	"bulletspd": {"name": "疾风毛球", "desc": "毛球飞行速度 +25%", "max": 4},
	"magnet": {"name": "鱼干引力", "desc": "小鱼干拾取范围 +30%", "max": 4},
	"maxhp": {"name": "猫有九命", "desc": "生命上限 +2 并回满", "max": 3},
	"crit": {"name": "猫咪直觉", "desc": "暴击率 +8%（2倍伤害）", "max": 5},
}

var _upgrade_levels := {}

func _ready() -> void:
	main = get_tree().current_scene
	position = Vector2(640, 360)
	for id in UPGRADES:
		_upgrade_levels[id] = 0

func _physics_process(delta: float) -> void:
	if dead or main.game_over:
		return
	invuln_time = maxf(invuln_time - delta, 0.0)
	hurt_flash = maxf(hurt_flash - delta, 0.0)
	var dir := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	velocity = dir * SPEED * move_speed_mul
	move_and_slide()
	position.x = clampf(position.x, 20, 1260)
	position.y = clampf(position.y, 20, 700)
	if dir.length() > 0.1:
		facing = dir.normalized()
	# 攻击
	attack_timer -= delta
	if attack_timer <= 0.0:
		attack_timer = attack_interval / atk_speed_mul
		_fire()
	# 环绕球
	for i in orb_count:
		orb_angles[i] += delta * 2.4
		orb_hit_cd[i] = maxf(orb_hit_cd[i] - delta, 0.0)
		_check_orb_hit(i)
	queue_redraw()

func _fire() -> void:
	var aim := _nearest_enemy_dir()
	var base_speed := bullet_speed * bullet_speed_mul
	main.spawn_bullet(global_position, aim * base_speed, damage, randf() < crit_chance)
	var extra := scatter_count * 2
	for i in extra:
		var a := (i / 2) + 1
		var sign := 1.0 if i % 2 == 0 else -1.0
		var ang := aim.angle() + sign * a * 0.12
		main.spawn_bullet(global_position, Vector2(cos(ang), sin(ang)) * base_speed * 0.95, damage, randf() < crit_chance)
	main.play_shoot()

func _nearest_enemy_dir() -> Vector2:
	var best_d := 1e30
	var best := facing
	var pos := global_position
	for e in main.enemies:
		if e.dead:
			continue
		var d: float = e.global_position.distance_squared_to(pos)
		if d < best_d:
			best_d = d
			best = (e.global_position - pos).normalized()
	return best

func _check_orb_hit(i: int) -> void:
	if orb_hit_cd[i] > 0.0:
		return
	var op := global_position + Vector2(cos(orb_angles[i]), sin(orb_angles[i])) * 44.0
	for e in main.enemies:
		if e.dead:
			continue
		if op.distance_squared_to(e.global_position) <= (14.0 + e.radius) * (14.0 + e.radius):
			e.take_hit(maxf(1.0, damage * 0.7), false)
			orb_hit_cd[i] = 0.4
			return

func gain_exp(n: int) -> void:
	if dead or main.game_over:
		return
	exp += n
	if exp >= exp_to_next:
		exp -= exp_to_next
		level += 1
		exp_to_next += 3 + level
		hp = minf(hp + 1, max_hp)
		main.open_levelup()

func take_damage(n: int) -> void:
	if dead or invuln_time > 0.0:
		return
	hp -= n
	invuln_time = 0.7
	hurt_flash = 0.25
	main.shake(9.0)
	main.play_hurt()
	main.spawn_damage_number(global_position + Vector2(0, -30), "-" + str(n), Color(1, 0.4, 0.4), 20)
	if hp <= 0:
		dead = true
		main.spawn_burst(global_position, Color(1, 0.6, 0.3), 26, 160.0)
		main._end_game(false)

func get_levelup_choices() -> Array:
	var avail: Array = []
	for id in UPGRADES:
		if _upgrade_levels[id] < UPGRADES[id]["max"]:
			avail.append(id)
	avail.shuffle()
	var out: Array = []
	for id in avail.slice(0, 3):
		var lv: int = _upgrade_levels[id] + 1
		out.append({
			"id": id,
			"name": UPGRADES[id]["name"],
			"desc": UPGRADES[id]["desc"] + "（%d/%d级）" % [lv, UPGRADES[id]["max"]],
		})
	return out

func apply_upgrade(id: String) -> void:
	_upgrade_levels[id] += 1
	match id:
		"scatter":
			scatter_count += 1
		"orb":
			orb_count += 1
			orb_angles.append(randf() * TAU)
			orb_hit_cd.append(0.0)
		"atkspd":
			atk_speed_mul *= 1.18
		"dmg":
			damage += 1.0
		"spd":
			move_speed_mul *= 1.08
		"bulletspd":
			bullet_speed_mul *= 1.25
		"magnet":
			magnet_mul *= 1.3
		"maxhp":
			max_hp += 2
			hp = max_hp
		"crit":
			crit_chance += 0.08

func _follower_pos(i: int, n: int) -> Vector2:
	var t := Time.get_ticks_msec() / 1000.0 * 1.4
	var angle := t + TAU * float(i) / float(max(n, 1))
	return Vector2(cos(angle), sin(angle)) * 36.0

func _draw() -> void:
	# 随行猫（等级成长，纯装饰）
	var fcount := level - 1
	for i in fcount:
		var p := _follower_pos(i, fcount)
		var col: Color = FOLLOWER_COLORS[i % FOLLOWER_COLORS.size()]
		draw_circle(p, 8.0, col)
		draw_circle(p + Vector2(-4, -7), 3.6, col.darkened(0.1))
		draw_circle(p + Vector2(4, -7), 3.6, col.darkened(0.1))
		draw_circle(p + Vector2(-2.5, 0), 1.3, Color(1, 0.85, 0.4))
		draw_circle(p + Vector2(2.5, 0), 1.3, Color(1, 0.85, 0.4))
	# 环绕护体球（武器）
	for i in orb_count:
		var op := Vector2(cos(orb_angles[i]), sin(orb_angles[i])) * 44.0
		draw_circle(op, 5.0, Color(1, 0.8, 0.3))
		draw_arc(op, 7.5, 0, TAU, 16, Color(1, 0.8, 0.3, 0.5), 1.5)
	# 身体
	var tint := Color.WHITE if hurt_flash > 0.0 else Color(1.0, 0.55, 0.24)
	draw_circle(Vector2.ZERO, body_radius, tint)
	# 耳朵
	var ear_l := Vector2(-9, -10)
	var ear_r := Vector2(9, -10)
	draw_colored_polygon(PackedVector2Array([ear_l + Vector2(-6, -8), ear_l + Vector2(6, -8), ear_l]), tint.darkened(0.05))
	draw_colored_polygon(PackedVector2Array([ear_r + Vector2(-6, -8), ear_r + Vector2(6, -8), ear_r]), tint.darkened(0.05))
	# 肚皮
	draw_circle(Vector2(0, 5), 10.0, Color(1, 0.86, 0.66))
	# 眼睛与鼻子（随朝向）
	var side := Vector2(-facing.y, facing.x) * 5.0
	var eye_off := facing * 5.0
	draw_circle(eye_off + side, 2.4, Color(0.1, 0.1, 0.12))
	draw_circle(eye_off - side, 2.4, Color(0.1, 0.1, 0.12))
	draw_circle(facing * 9.0, 1.8, Color(0.85, 0.35, 0.45))
	# 尾巴
	draw_arc(-facing * 6.0, 12.0, facing.angle() - 0.9, facing.angle() + 0.9, 10, tint.darkened(0.12), 4.0)
