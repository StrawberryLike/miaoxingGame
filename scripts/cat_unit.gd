extends Node2D
# 猫单位（v0.6 泛化版）：15 只猫，配置来自 cat_data.gd
# 攻击模式：single 单体弹（追踪弹）/ aoe 范围诅咒（减速+伤害）/ aura 常驻光环（减速+周期伤害）
# 与 tower.gd 接口对齐（setup/cast_skill/_find_target/upgrade_cost），接入 main_td 时替换调用点即可

const ATTACK_MODE := {
	"daju": "single",
	"yetong": "aoe",
	"yunduo": "aura",
}

const SKILL_CD := {"daju": 20.0, "yetong": 24.0, "yunduo": 28.0}

var cat_id: String = "daju"
var main: Variant = null
var conf: Dictionary = {}
var star: int = 0                 # 升星 0-3（同名合成）
var level: int = 1                # 兼容旧 v0.3 升级接口
var dmg: float = 22.0
var max_hp: float = 220.0
var hp: float = 220.0
var atk_range: float = 210.0
var atk_interval: float = 0.75
var skill_cd: float = 20.0
# 羁绊加成后的基础值缓存（apply_bonds 基于此重算，避免叠加漂移）
var _base_dmg: float = 22.0
var _base_interval: float = 0.75
var _base_cd: float = 20.0
var _base_range: float = 210.0
var _base_max_hp: float = 220.0  # v1.2 词条 hp_pct 重算基准
var _base_move_speed: float = 160.0
var slow_on_hit: bool = false
var _cd_timer: float = 0.0
var _skill_timer: float = 0.0
var _flash: float = 0.0
var _dot_timer: float = 0.0
var facing: Vector2 = Vector2(1, 0)
# 技能 buff：{kind: {until: msec, value: float}}
# 乘数类（默认 1.0）：atk_spd；加成类（默认 0.0）：atk_pct/atk_spd_pct/cd_pct/dmg_reduce_pct/regen/crit
var buffs: Dictionary = {}
var crit_base: float = 0.0   # 羁绊暴击（multi2 +10%）
var item: Dictionary = {}    # 装备（v0.7，每猫 1 件）
var _bond_effects: Dictionary = {}   # 最近一次羁绊效果（equip 时重算用）
var _regen_timer: float = 0.0
var down_until: float = 0.0   # 瘫倒状态（>0 时无行动，到时满血复活）
var move_cd: float = 0.0      # v1.5 战斗期拖拽冷却（>0 时 wave 态不可拖拽，prep/shop 无视）
var awaken: String = ""       # v1.2 觉醒分支（""=未觉醒，"a"/"b"）
var _fear_until: float = 0.0  # v1.2 夜瞳觉醒B：恐惧领域剩余时间
var _fear_tick: float = 0.0   # 领域伤害节拍
var _fear_dmg: float = 0.0    # 领域每跳伤害
var _sprite: Sprite2D = null   # 真猫精灵（v0.7.5，null=几何回退）
var _sprite_flash: float = 0.0  # 精灵受击/技能闪烁
var _lunge: float = 0.0  # 挥爪前倾计时（近战表现）
var _lunge_dir: Vector2 = Vector2.RIGHT
var _beam_target: Vector2 = Vector2.INF  # 远程光束目标（_draw 画光柱，INF=无）
var _beam_t: float = 0.0                # 光束剩余显示时间

# v1.2 破甲：本猫装备破甲词条
func _pierce() -> float:
	return _item_bonus("pierce_pct")

# v1.2 觉醒
func can_awaken() -> bool:
	return awaken == "" and star >= load("res://scripts/shop_logic.gd").STAR_MAX

func do_awaken(branch: String) -> void:
	awaken = branch
	_flash = 1.0

# v0.8 远程施法：命中+目标粒子+光束视觉（无弹体）
func _do_ranged(t: Variant) -> void:
	facing = (t.global_position - global_position).normalized()
	var crit_roll: float = crit_base + _buff_crit()
	var is_crit: bool = randf() < crit_roll
	var dealt: float = dmg * (2.0 if is_crit else 1.0)
	t.take_hit(dealt)
	_beam_target = t.global_position
	_beam_t = 0.18
	main.fx_burst(t.global_position, Color(0.75, 0.65, 1.0), 6)
	if is_crit:
		main.float_text("暴击!", t.global_position, Color(1.0, 0.85, 0.2), 14)
	main.sfx_play("shoot")

# 受伤（v0.7 Boss/精英可用）：减伤吃 dmg_reduce_pct
func take_damage(dmg_in: float) -> void:
	if down_until > 0.0:
		return
	var reduced: float = dmg_in * (1.0 - _buff_value("dmg_reduce_pct"))
	hp = maxf(0.0, hp - reduced)
	_sprite_flash = 0.25
	if hp <= 0.0:
		down_until = float(Time.get_ticks_msec()) + 3000.0
		_flash = 1.0
	else:
		_flash = 0.25

# v1.3 公园水池/治疗光环等外部回血入口
func heal(amount: float) -> void:
	if down_until > 0.0:
		return
	hp = mini(max_hp, hp + amount)

func setup(p_main: Variant, p_id: String, spot: Vector2) -> void:
	main = p_main
	cat_id = p_id
	conf = load("res://scripts/cat_data.gd").CATS[p_id]
	global_position = spot
	home = spot  # v0.8 驻防点（拖拽布防后=拖放位置）
	_apply_stats()
	# v0.7.5 真猫精灵：有 PNG 纹理就显示，无纹理回退几何绘制
	var tex_path: String = "res://assets/sprites/cat_" + p_id + ".png"
	if ResourceLoader.exists(tex_path):
		var tex: Texture2D = load(tex_path)
		_sprite = Sprite2D.new()
		_sprite.texture = tex
		_sprite.scale = Vector2(0.42, 0.42)  # 128 画布 → 约 54px 显示
		_sprite.position = Vector2(0, -6.0)  # 微上移，让视觉重心与原几何猫对齐
		add_child(_sprite)
	_sprite_flash = 0.0

func _apply_stats() -> void:
	var mult: float = load("res://scripts/shop_logic.gd").star_mult(star)
	_base_dmg = conf["atk"] * mult
	_base_max_hp = conf["hp"] * mult
	max_hp = _base_max_hp
	hp = max_hp
	# v0.8 职业距离（GDD v4 Q3）：猎手 100 / 守护 90 / 治愈 220 / 玄学 260
	_base_range = load("res://scripts/cat_data.gd").ROLE_ATTACK_RANGE.get(conf.get("role", "hunter"), 100.0)
	atk_range = _base_range
	_base_interval = conf["atk_spd"]
	_base_cd = SKILL_CD.get(cat_id, conf.get("skill_cd", 20.0))
	# 重置羁绊叠加
	dmg = _base_dmg
	atk_interval = _base_interval
	skill_cd = _base_cd
	slow_on_hit = false

# 应用羁绊加成（effects 来自 BondSystem.compute）
func apply_bonds(effects: Dictionary) -> void:
	_bond_effects = effects
	var atk_pct: float = effects.get("atk_pct", 0.0) + _item_bonus("atk_pct")
	var atk_spd_pct: float = effects.get("atk_spd_pct", 0.0) + _item_bonus("atk_spd_pct")
	var cd_pct: float = effects.get("cd_pct", 0.0) + _item_bonus("cd_pct")
	var hp_pct: float = effects.get("hp_pct", 0.0) + _item_bonus("hp_pct")
	var move_pct: float = effects.get("move_spd_pct", 0.0) + _item_bonus("move_spd_pct")
	dmg = _base_dmg * (1.0 + atk_pct)
	atk_interval = _base_interval / (1.0 + atk_spd_pct)
	skill_cd = _base_cd * (1.0 + cd_pct)
	max_hp = _base_max_hp * (1.0 + hp_pct)
	hp = mini(hp, max_hp)
	_move_speed = _base_move_speed * (1.0 + move_pct)
	# v1.3 雪山章节场地效果：猫移速 -10%
	if is_instance_valid(main) and "chapter_effect" in main and main.chapter_effect == "snow_slow":
		_move_speed *= 0.9
	atk_range = _base_range * (1.0 + _item_bonus("range_pct"))
	slow_on_hit = effects.get("slow_on_hit", false)
	crit_base = effects.get("crit_pct", 0.0) + _item_bonus("crit_pct")

func _item_bonus(stat: String) -> float:
	# v1.2：主属性 + 随机词条累加
	var total: float = 0.0
	if not item.is_empty() and item.get("stat", "") == stat:
		total += float(item.get("value", 0.0))
	for suf in item.get("suffixes", []):
		if suf.get("stat", "") == stat:
			total += float(suf.get("value", 0.0))
	return total

# ── v0.7 装备 ──
func equip(it: Dictionary) -> void:
	item = it
	apply_bonds(_bond_effects)

# ── v0.7 技能 buff 系统 ──
# duration <= 0 = 永久（装备用）
func add_buff(kind: String, value: float, duration: float) -> void:
	var until: float = 1e18 if duration <= 0.0 else float(Time.get_ticks_msec()) + duration * 1000.0
	buffs[kind] = {"until": until, "value": value}

func _buff_value(kind: String) -> float:
	var now_ms: float = float(Time.get_ticks_msec())
	var b: Dictionary = buffs.get(kind, {})
	if b.is_empty() or now_ms > b["until"]:
		return 1.0 if kind == "atk_spd" else 0.0
	return b["value"]

func _buff_spd_mult() -> float:
	return _buff_value("atk_spd")

func _buff_crit() -> float:
	return _buff_value("crit")

func _do_attack(dmg_mult: float = 1.0) -> void:
	# 近战表现（画面反馈⑤：去弹幕感，改扑咬）——直接命中+挥爪特效，无弹体
	var t: Variant = _find_target()
	if not is_instance_valid(t):
		return
	facing = (t.global_position - global_position).normalized()
	var crit_roll: float = crit_base + _buff_crit()
	var is_crit: bool = randf() < crit_roll
	var dealt: float = dmg * dmg_mult * (2.0 if is_crit else 1.0)
	# v1.2 破甲词条：对举盾鼠/Boss 无视护甲（enemy 的 _shell 减伤被穿透）
	if t.get("_shell") != null and t._shell:
		dealt *= 1.0 + _pierce()
	t.take_hit(dealt)
	# v1.2 嗜血词条：击杀回血
	var ls: float = _item_bonus("lifesteal")
	if ls > 0.0 and t.has_method("is_dead") and t.is_dead():
		hp = mini(hp + ls, max_hp)
	# v0.8 近战拦截感：命中带小击退（老鼠被猫拍退，攻击窗口变长）
	if t.has_method("knockback"):
		t.knockback(14.0)
	_lunge = 0.15
	_lunge_dir = facing
	main.fx_burst(global_position + facing * 34.0, Color(1.0, 1.0, 0.92), 5)
	if is_crit:
		main.float_text("暴击!", t.global_position, Color(1.0, 0.85, 0.2), 14)
	main.sfx_play("swipe")

# v0.8 攻击模式由职业决定（GDD v4 Q3）：
# hunter/guardian → melee 近战挥爪；mystic → ranged 远程施法；healer → heal 治疗光环
func attack_mode() -> String:
	var role: String = conf.get("role", "hunter")
	if role == "healer":
		return "heal"
	if role == "mystic":
		return "ranged"
	return "melee"

func star_up() -> void:
	star = mini(star + 1, load("res://scripts/shop_logic.gd").STAR_MAX)
	_apply_stats()

# v1.5 技能就绪判定（点击猫放技能用：CD 好且未瘫倒）
func skill_ready() -> bool:
	return _skill_timer <= 0.0 and down_until <= 0.0

# ── 兼容旧升级接口（v0.3 遗留；v0.6 起成长走升星/装备）──
func upgrade_cost() -> int:
	return -1

func apply_upgrade() -> void:
	pass

func _find_target() -> Variant:
	if not is_instance_valid(main):
		return null
	var best: Variant = null
	var best_prog: float = -1.0
	for e in main.enemies:
		if is_instance_valid(e) and e.has_method("take_hit"):
			if global_position.distance_to(e.global_position) <= atk_range + 20.0:
				if e.progress > best_prog:
					best_prog = e.progress
					best = e
	return best

func cast_skill() -> void:
	if not is_instance_valid(main):
		return
	if main.has_method("report_skill_use"):
		main.report_skill_use()  # v1.4 成就统计
	var sk: String = conf.get("skill", "")
	# v1.1 猫薄荷狂热科技：技能伤害乘数（临时放大 dmg，match 结束后恢复）
	var sk_mult: float = main.tech_mult("skill_dmg_pct") if main.has_method("tech_mult") else 1.0
	var old_dmg: float = dmg
	if sk_mult != 1.0:
		dmg = old_dmg * sk_mult
	match sk:
		"taishan":  # 泰山压顶：全场 dmg×2；觉醒A ×3 / 觉醒B 压顶后自身攻速×1.5 5s
			var t_mult: float = 2.0
			if awaken == "a":
				t_mult = 3.0
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("take_hit"):
					e.take_hit(dmg * t_mult)
					main.report_skill_damage(dmg * t_mult)  # v1.4 成就统计
					main.fx_burst(e.global_position, Color(0.95, 0.8, 0.35), 8)
			main.shake(0.5)
			if awaken == "b":
				add_buff("atk_spd", 1.5, 5.0)
				main.float_text("泰山压顶！觉醒·狂战", global_position + Vector2(0, -60), Color(1.0, 0.85, 0.4))
			else:
				main.float_text("泰山压顶！", global_position + Vector2(0, -60), Color(1.0, 0.85, 0.4))
		"yekong":  # 夜之恐惧：全场减速 60% 3s + 圈内 dmg×3；觉醒A 减速80% / 觉醒B 圈内恐惧领域
			var slow_amt: float = 0.8 if awaken == "a" else 0.6
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("apply_slow"):
					e.apply_slow(slow_amt, 3.0)
				if is_instance_valid(e) and e.has_method("take_hit") and global_position.distance_to(e.global_position) <= atk_range + 40.0:
					e.take_hit(dmg * 3.0)
					main.report_skill_damage(dmg * 3.0)  # v1.4 成就统计
			_flash = 0.5
			if awaken == "b":
				_fear_until = float(Time.get_ticks_msec()) + 3000.0
				_fear_tick = float(Time.get_ticks_msec()) + 500.0
				_fear_dmg = dmg * 0.3
				main.float_text("夜之恐惧！觉醒·领域", global_position + Vector2(0, -60), Color(0.6, 0.5, 0.95))
			else:
				main.float_text("夜之恐惧！", global_position + Vector2(0, -60), Color(0.6, 0.5, 0.95))
		"wenrou":  # 温柔之光：回 1 心；觉醒A 回 2 心 / 觉醒B 全队 10s 回血光环
			if awaken == "a":
				main.heal_heart(2)
				main.float_text("温柔之光！觉醒·双倍", global_position + Vector2(0, -60), Color(1.0, 0.8, 0.9))
			elif awaken == "b":
				for cu in main.cat_units:
					if is_instance_valid(cu):
						cu.add_buff("regen", 1.0, 10.0)
				main.float_text("温柔之光！觉醒·光环", global_position + Vector2(0, -60), Color(1.0, 0.8, 0.9))
			else:
				main.heal_heart()
			_flash = 0.5
		"lianhuan":  # 虎子·连环爪：进度最大 3 只各 1.8×dmg
			var tops: Array = _top_targets(3)
			for e in tops:
				if is_instance_valid(e):
					e.take_hit(dmg * 1.8)
					main.report_skill_damage(dmg * 1.8)  # v1.4 成就统计
					main.fx_burst(e.global_position, Color(1.0, 0.7, 0.3), 6)
			if tops.size() > 0:
				main.float_text("连环爪×3！", global_position + Vector2(0, -60), Color(1.0, 0.6, 0.3))
		"chongzhuang":  # 奶盖·奶牛冲撞：击退 120px + 眩晕 1s + 1.5×dmg
			var t1: Variant = _find_target()
			if is_instance_valid(t1):
				t1.take_hit(dmg * 1.5)
				main.report_skill_damage(dmg * 1.5)  # v1.4 成就统计
				if t1.has_method("knockback"):
					t1.knockback(120.0)
				if t1.has_method("stun"):
					t1.stun(1.0)
				main.fx_burst(t1.global_position, Color(0.95, 0.95, 0.99), 10)
				main.float_text("奶牛冲撞！", global_position + Vector2(0, -60), Color(0.9, 0.9, 1.0))
		"xingyun":  # 花卷·幸运爪：自己暴击 +40% 10s
			add_buff("crit", 0.4, 10.0)
			_flash = 0.5
			main.float_text("幸运爪！暴击+40%", global_position + Vector2(0, -60), Color(1.0, 0.9, 0.5))
		"jifeng":  # 芝麻·疾风扑击：自己攻速 ×1.6 8s
			add_buff("atk_spd", 1.6, 8.0)
			_flash = 0.5
			main.float_text("疾风扑击！", global_position + Vector2(0, -60), Color(0.6, 0.9, 1.0))
		"tiebi":  # 灰灰·铁壁肉垫：猫咖护盾 8s（挡 1 只漏鼠）
			if main.has_method("set_cafe_shield"):
				main.set_cafe_shield(8.0, 1)
			main.float_text("铁壁肉垫！护盾展开", global_position + Vector2(0, -60), Color(0.7, 0.8, 0.95))
		"luoben":  # 无毛·裸奔加速：全队攻速 ×1.4 8s
			for cu in main.cat_units:
				if is_instance_valid(cu) and cu != self:
					cu.add_buff("atk_spd", 1.4, 8.0)
			add_buff("atk_spd", 1.4, 8.0)
			main.float_text("裸奔加速！全队攻速+40%", global_position + Vector2(0, -60), Color(1.0, 0.7, 0.7))
		"xueqiugun":  # 雪球·雪球滚：全场 dmg×1.2 + 击退 80px
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("take_hit"):
					e.take_hit(dmg * 1.2)
					main.report_skill_damage(dmg * 1.2)  # v1.4 成就统计
					if e.has_method("knockback"):
						e.knockback(80.0)
			main.shake(0.35)
			main.float_text("雪球滚！", global_position + Vector2(0, -60), Color(0.85, 0.95, 1.0))
		"sajiao":  # 圆圆·撒娇打滚：半径 200 内敌人定身 5s
			var n: int = 0
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("stun"):
					if global_position.distance_to(e.global_position) <= 200.0:
						e.stun(5.0)
						n += 1
			if n > 0:
				main.float_text("撒娇打滚！%d 只老鼠看呆了" % n, global_position + Vector2(0, -60), Color(1.0, 0.75, 0.85))
		"shanxian":  # 咖啡·闪现突袭：进度最大 3 只各 2.5×dmg
			var tops2: Array = _top_targets(3)
			for e in tops2:
				if is_instance_valid(e):
					e.take_hit(dmg * 2.5)
					main.report_skill_damage(dmg * 2.5)  # v1.4 成就统计
					main.fx_burst(e.global_position, Color(0.6, 0.4, 0.2), 5)
			if tops2.size() > 0:
				main.float_text("闪现突袭！", global_position + Vector2(0, -60), Color(0.8, 0.6, 0.4))
		"feipan":  # 小短腿·贴地飞盘：全场穿透 dmg×0.9
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("take_hit"):
					e.take_hit(dmg * 0.9)
					main.report_skill_damage(dmg * 0.9)  # v1.4 成就统计
			main.shake(0.25)
			main.float_text("贴地飞盘！", global_position + Vector2(0, -60), Color(0.9, 0.8, 0.5))
		"shihou":  # 狮子王·狮吼：全场眩晕 1.5s
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("stun"):
					e.stun(1.5)
			main.shake(0.6)
			main.float_text("狮吼！！", global_position + Vector2(0, -60), Color(1.0, 0.6, 0.2), 26)
		"xueshi_mane":  # 雪狮·雪狮之鬃：猫咖护盾 10s（挡 2 只漏鼠）
			if main.has_method("set_cafe_shield"):
				main.set_cafe_shield(10.0, 2)
			_flash = 0.5
			main.float_text("雪狮之鬃！护盾展开", global_position + Vector2(0, -60), Color(0.75, 0.9, 1.0))
		_:
			pass
	dmg = old_dmg  # v1.1 恢复（技能乘数只在 cast_skill 内生效）
	# 技能音效映射：打击类/位移类/吼叫类各有专属，其余（buff/治疗）用 levelup
	var sk_sfx: Dictionary = {
		"taishan": "kill", "lianhuan": "swipe", "chongzhuang": "dash",
		"xueqiugun": "swipe", "shanxian": "dash", "feipan": "swipe",
		"shihou": "roar", "yekong": "hurt", "sajiao": "purr",
	}
	main.sfx_play(sk_sfx.get(sk, "levelup"))

func _top_targets(n: int) -> Array:
	var lst: Array = []
	for e in main.enemies:
		if is_instance_valid(e) and e.has_method("take_hit"):
			lst.append(e)
	lst.sort_custom(func(a, b): return a.progress > b.progress)
	return lst.slice(0, n)

# ── v0.8 防守战行为：驻防点(home)=拖拽位置；敌人进入视野迎击，无敌归位 ──
var home: Vector2 = Vector2(640.0, 430.0)
var _move_speed: float = 160.0

func _nearest_enemy() -> Variant:
	var best: Variant = null
	var best_d: float = INF
	for e in main.enemies:
		if is_instance_valid(e) and e.has_method("take_hit"):
			var d: float = global_position.distance_to(e.global_position)
			if d < best_d:
				best_d = d
				best = e
	return best

func _go_home(delta: float) -> void:
	var to_home: Vector2 = home - global_position
	if to_home.length() > 6.0:
		global_position += to_home.normalized() * _move_speed * delta
		facing = to_home.normalized()
		_sync_name_lbl()

func _guard_follow_wounded(delta: float) -> void:
	var best: Variant = null
	var best_r: float = 1.0
	for cu in main.cat_units:
		if is_instance_valid(cu) and cu != self and not cu.down_until > 0.0:
			var r: float = cu.hp / maxf(cu.max_hp, 1.0)
			if r < best_r:
				best_r = r
				best = cu
	if best != null and best_r < 1.0:
		var d: float = global_position.distance_to(best.global_position)
		if d > atk_range * 0.8:
			var dir: Vector2 = (best.global_position - global_position).normalized()
			var target_pos: Vector2 = global_position + dir * _move_speed * delta
			if home.distance_to(target_pos) <= 120.0:
				global_position = target_pos
				facing = dir
				_sync_name_lbl()
	else:
		_go_home(delta)

func _update_guard_move(delta: float) -> void:
	if main.get("_drag_cat") == self:
		return  # 玩家拖拽布防中：不动
	if attack_mode() == "heal":
		_guard_follow_wounded(delta)
		return
	var t: Variant = _nearest_enemy()
	if is_instance_valid(t):
		var dir: Vector2 = (t.global_position - global_position).normalized()
		facing = dir
		var d: float = global_position.distance_to(t.global_position)
		# 站桩塔防：最多前压 home 外 80px 拦截，不追出防线（防追击漏防）
		if d > atk_range + 10.0:
			var target_pos: Vector2 = global_position + dir * _move_speed * delta
			if home.distance_to(target_pos) <= 80.0:
				global_position = target_pos
				_sync_name_lbl()
	else:
		_go_home(delta)

func _sync_name_lbl() -> void:
	var nl: Variant = get_meta("name_lbl")
	if nl != null and is_instance_valid(nl):
		nl.position = global_position + Vector2(-90, -72)

func _process(delta: float) -> void:
	if not is_instance_valid(main):
		return
	_flash = maxf(0.0, _flash - delta)
	_skill_timer = maxf(0.0, _skill_timer - delta)
	move_cd = maxf(0.0, move_cd - delta)  # v1.5 战斗拖拽冷却
	_cd_timer -= delta
	_beam_t = maxf(0.0, _beam_t - delta)
	# 回血（羁绊 regen + 装备 regen + v1.2 觉醒光环 buff）
	var regen_total: float = _bond_effects.get("regen", 0.0) + _item_bonus("regen") + _buff_value("regen")
	if regen_total > 0.0 and not down_until > 0.0:
		_regen_timer -= delta
		if _regen_timer <= 0.0:
			_regen_timer = 1.0
			hp = minf(max_hp, hp + regen_total)
	# v1.2 夜瞳觉醒B：恐惧领域——范围内敌人每 0.5s 一跳
	var now_f: float = float(Time.get_ticks_msec())
	if now_f < _fear_until and now_f >= _fear_tick:
		_fear_tick = now_f + 500.0
		var n_fear: int = 0
		for e in main.enemies:
			if is_instance_valid(e) and e.has_method("take_hit") and global_position.distance_to(e.global_position) <= atk_range + 40.0:
				e.take_hit(_fear_dmg)
				main.fx_burst(e.global_position, Color(0.55, 0.45, 0.9), 3)
				n_fear += 1
		if n_fear > 0:
			main.sfx_play("hit")
	# 瘫倒恢复
	if down_until > 0.0:
		if float(Time.get_ticks_msec()) >= down_until:
			down_until = 0.0
			hp = max_hp
		else:
			queue_redraw()
			return
	# v0.8 防守战：迎敌/归位（拖拽中的猫不自动移动）
	_update_guard_move(delta)
	match attack_mode():
		"melee", "single":
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval / _buff_spd_mult()
					_do_attack()
		"ranged":
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval / _buff_spd_mult()
					_do_ranged(t)
		"heal":
			_dot_timer -= delta
			if _dot_timer <= 0.0:
				_dot_timer = 1.0
				var healed: bool = false
				for cu in main.cat_units:
					if is_instance_valid(cu) and cu != self and not cu.down_until > 0.0 and cu.hp < cu.max_hp:
						if global_position.distance_to(cu.global_position) <= atk_range:
							cu.hp = minf(cu.max_hp, cu.hp + dmg)
							healed = true
				if healed:
					_flash = 0.3
		"aoe":
			if _cd_timer <= 0.0:
				var t: Variant = _find_target()
				if is_instance_valid(t):
					_cd_timer = atk_interval
					facing = (t.global_position - global_position).normalized()
					_flash = 0.25
					for e in main.enemies:
						if is_instance_valid(e) and e.has_method("take_hit"):
							if global_position.distance_to(e.global_position) <= atk_range + 20.0:
								e.take_hit(dmg)
								e.apply_slow(0.35, 1.2)
		"aura":
			var any_near: bool = false
			for e in main.enemies:
				if is_instance_valid(e) and e.has_method("apply_slow"):
					if global_position.distance_to(e.global_position) <= atk_range + 20.0:
						e.apply_slow(0.12, 0.5)
						any_near = true
			_dot_timer -= delta
			if any_near and _dot_timer <= 0.0:
				_dot_timer = 2.0
				for e in main.enemies:
					if is_instance_valid(e) and e.has_method("take_hit"):
						if global_position.distance_to(e.global_position) <= atk_range + 20.0:
							e.take_hit(dmg)
	# 精灵朝向与闪烁（v0.7.5）
	if _sprite != null:
		_sprite.flip_h = facing.x < 0.0
		var mod_col: Color = Color.WHITE
		if down_until > 0.0:
			mod_col = Color(0.45, 0.45, 0.45)
		elif _sprite_flash > 0.0:
			_sprite_flash -= delta
			mod_col = Color(1.6, 1.6, 1.6)
		_sprite.modulate = mod_col
		# 挥爪前倾：朝目标方向小幅突进后回位
		var lunge_off: Vector2 = Vector2(0, -6.0)
		if _lunge > 0.0:
			_lunge -= delta
			var k: float = _lunge / 0.15
			lunge_off.x = _lunge_dir.x * 6.0 * k
			lunge_off.y = -6.0 - 2.0 * (1.0 - absf(k - 0.5) * 2.0)
		_sprite.position = lunge_off
	else:
		_lunge = 0.0
	queue_redraw()

func _cat_color() -> Color:
	var col := Color.from_string(conf.get("color", "#FFFFFF"), Color.WHITE)
	return col

# 吟游之诗式信息层：猫头顶 血条 + 技能冷却条（常显）
func _draw_status_bars() -> void:
	var y0: float = -46.0  # 名牌（hud 层 -72~-46）之下
	var w: float = 46.0
	# 血条
	var hp_k: float = clampf(hp / max_hp, 0.0, 1.0)
	draw_rect(Rect2(-w / 2.0 - 1.0, y0 - 1.0, w + 2.0, 7.0), Color(0.05, 0.05, 0.08, 0.85))
	draw_rect(Rect2(-w / 2.0, y0, w, 5.0), Color(0.2, 0.08, 0.08))
	draw_rect(Rect2(-w / 2.0, y0, w * hp_k, 5.0), Color(0.45, 0.9, 0.4))
	# 技能冷却条（蓝条；准备就绪=满亮）
	var cd_k: float = 1.0 - clampf(_skill_timer / maxf(skill_cd, 0.01), 0.0, 1.0)
	draw_rect(Rect2(-w / 2.0, y0 + 7.0, w, 3.0), Color(0.2, 0.2, 0.25, 0.9))
	draw_rect(Rect2(-w / 2.0, y0 + 7.0, w * cd_k, 3.0), Color(0.45, 0.7, 1.0) if cd_k < 1.0 else Color(0.95, 0.9, 0.4))

func _draw() -> void:
	var col: Color = _cat_color()
	var belly: Color = col.lightened(0.35)
	# 瘫倒状态整体变暗
	if down_until > 0.0:
		col = col.darkened(0.45)
		belly = belly.darkened(0.45)
	# 猫位垫
	draw_circle(Vector2.ZERO, 30.0, Color(0.35, 0.32, 0.24, 0.55))
	draw_arc(Vector2.ZERO, 30.0, 0, TAU, 24, Color(0.75, 0.7, 0.55, 0.8), 2.0)
	# 攻击范围圈
	var ring_col: Color
	match attack_mode():
		"heal":
			ring_col = Color(0.55, 0.95, 0.6, 0.2 + _flash * 0.4)
		"ranged", "aoe":
			ring_col = Color(0.65, 0.55, 0.95, 0.12 + _flash * 0.6)
		_:
			ring_col = Color(0.95, 0.85, 0.6, 0.06)
	draw_arc(Vector2.ZERO, atk_range, 0, TAU, 48, ring_col, 2.0)
	# 挥爪弧线（近战特效）
	if _lunge > 0.0:
		var k: float = _lunge / 0.15
		var ang: float = facing.angle()
		draw_arc(Vector2.ZERO, 40.0, ang - 0.9, ang + 0.9, 10, Color(1.0, 1.0, 0.95, 0.75 * k), 4.0)
	# 远程光束（v0.8 玄学施法视觉）
	if _beam_t > 0.0:
		var k2: float = _beam_t / 0.18
		draw_line(Vector2.ZERO, _beam_target - global_position, Color(0.8, 0.7, 1.0, 0.7 * k2), 3.0)
		draw_circle(_beam_target - global_position, 6.0 * k2, Color(0.85, 0.75, 1.0, 0.5 * k2))
	# 有真猫精灵：不画几何身体（v0.7.5）
	if _sprite != null:
		_draw_status_bars()
		for i in range(star):
			draw_circle(Vector2(-24.0 + i * 10.0, -34.0), 3.0, Color(1.0, 0.9, 0.4))
		return
	_draw_status_bars()
	# 猫身体
	var perp: Vector2 = Vector2(-facing.y, facing.x)
	draw_line(Vector2.ZERO, -facing * 26.0 + perp * 8.0, col, 5.0)
	draw_circle(-facing * 26.0 + perp * 8.0, 4.0, col)
	draw_circle(Vector2.ZERO, 17.0, col)
	draw_circle(facing * 5.0, 11.0, belly)
	draw_circle(facing * 4.0 + perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 - perp * 13.0, 6.5, col)
	draw_circle(facing * 4.0 + perp * 13.0, 3.2, belly)
	draw_circle(facing * 4.0 - perp * 13.0, 3.2, belly)
	draw_circle(facing * 9.0 + perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 9.0 - perp * 6.0, 2.6, Color(0.95, 0.9, 0.4))
	draw_circle(facing * 10.0 + perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	draw_circle(facing * 10.0 - perp * 6.0, 1.1, Color(0.1, 0.1, 0.1))
	draw_circle(facing * 13.0, 1.8, Color(0.88, 0.5, 0.5))
	# 升星标记
	for i in range(star):
		draw_circle(Vector2(-24.0 + i * 10.0, -28.0), 3.0, Color(1.0, 0.9, 0.4))
