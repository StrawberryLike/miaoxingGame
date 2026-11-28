# chapter_data.gd —— v1.3 章节数据层
class_name ChapterData

# 章节配置：4 章地图/洞口/猫位/场地效果/Boss
# spawn_holes: 洞口坐标数组；cat_spots: 默认猫位数组；waves: 总波数
# effect: 场地效果描述键（实现于 main_td._apply_chapter_effect）
# v1.5 塔防路径（GDD v1.5 Q1 按推荐：每章 1 条主路径，各洞口经支线汇入）：
#   path_main: 主路径点数组（首点=汇合点，末点=猫咖门）
#   path_spur: 与 spawn_holes 一一对应的支线数组（洞口→汇合点的中间点，不含洞口自身）
const CHAPTERS := {
	1: {
		"name": "猫咖后院",
		"waves": 15,
		"cafe_door": Vector2(640.0, 150.0),
		"path_main": [
			Vector2(640.0, 560.0), Vector2(640.0, 440.0), Vector2(490.0, 340.0),
			Vector2(560.0, 240.0), Vector2(640.0, 150.0),
		],
		"path_spur": [
			[Vector2(360.0, 640.0)],
			[],
			[Vector2(920.0, 640.0)],
		],
		"spawn_holes": [Vector2(150.0, 660.0), Vector2(640.0, 690.0), Vector2(1130.0, 660.0)],
		"cat_spots": [
			Vector2(430.0, 470.0), Vector2(640.0, 470.0), Vector2(850.0, 470.0),
			Vector2(330.0, 540.0), Vector2(530.0, 560.0), Vector2(750.0, 560.0),
			Vector2(950.0, 540.0), Vector2(640.0, 380.0),
		],
		"effect": "",          # 无（新手章）
		"boss": "shuwang",     # 现有鼠王
		"bg": "bg_grass",      # 现有草地背景（三精灵：grass/house/hole）
	},
	2: {
		"name": "深夜小巷",
		"waves": 12,
		"cafe_door": Vector2(640.0, 130.0),
		"path_main": [
			Vector2(640.0, 540.0), Vector2(530.0, 430.0), Vector2(640.0, 320.0),
			Vector2(640.0, 130.0),
		],
		"path_spur": [
			[Vector2(380.0, 590.0)],
			[Vector2(900.0, 590.0)],
		],
		"spawn_holes": [Vector2(150.0, 600.0), Vector2(1130.0, 600.0)],  # 两洞口
		"cat_spots": [
			Vector2(430.0, 440.0), Vector2(640.0, 440.0), Vector2(850.0, 440.0),
			Vector2(330.0, 520.0), Vector2(530.0, 540.0), Vector2(750.0, 540.0),
			Vector2(950.0, 520.0), Vector2(640.0, 350.0),
		],
		"effect": "mouse_speed_20",  # 老鼠移速 +20%，12 波更快节奏
		"boss": "lajiche",      # 垃圾车鼠
		"bg": "bg_alley",       # v1.3 新背景
	},
	3: {
		"name": "公园草地",
		"waves": 15,
		"cafe_door": Vector2(640.0, 140.0),
		"path_main": [
			Vector2(640.0, 580.0), Vector2(640.0, 450.0), Vector2(560.0, 330.0),
			Vector2(640.0, 220.0), Vector2(640.0, 140.0),
		],
		"path_spur": [
			[Vector2(340.0, 660.0)],
			[Vector2(560.0, 680.0)],
			[Vector2(720.0, 680.0)],
			[Vector2(940.0, 660.0)],
		],
		"spawn_holes": [Vector2(150.0, 660.0), Vector2(470.0, 700.0), Vector2(810.0, 700.0), Vector2(1130.0, 660.0)],  # 四洞口
		"cat_spots": [
			Vector2(400.0, 460.0), Vector2(640.0, 460.0), Vector2(880.0, 460.0),
			Vector2(300.0, 540.0), Vector2(520.0, 560.0), Vector2(760.0, 560.0),
			Vector2(980.0, 540.0), Vector2(640.0, 370.0),
		],
		"effect": "pool_regen",  # 水池旁（距水池 <200px）猫回血 +1/s
		"boss": "wuyawang",     # 乌鸦王
		"bg": "bg_park",
	},
	4: {
		"name": "雪山之巅",
		"waves": 15,
		"cafe_door": Vector2(640.0, 140.0),
		"path_main": [
			Vector2(640.0, 560.0), Vector2(510.0, 450.0), Vector2(640.0, 330.0),
			Vector2(750.0, 240.0), Vector2(640.0, 140.0),
		],
		"path_spur": [
			[Vector2(360.0, 640.0)],
			[],
			[Vector2(920.0, 640.0)],
		],
		"spawn_holes": [Vector2(150.0, 660.0), Vector2(640.0, 700.0), Vector2(1130.0, 660.0)],
		"cat_spots": [
			Vector2(430.0, 460.0), Vector2(640.0, 460.0), Vector2(850.0, 460.0),
			Vector2(330.0, 540.0), Vector2(530.0, 560.0), Vector2(750.0, 560.0),
			Vector2(950.0, 540.0), Vector2(640.0, 360.0),
		],
		"effect": "snow_slow",   # 全场老鼠减速 15%（猫移速 -10%）
		"boss": "xuebengshou",  # 雪崩兽
		"bg": "bg_snow",
	},
}

# 场地效果参数（main_td._apply_chapter_effect 读取）
const EFFECTS := {
	"": {},
	"mouse_speed_20": {"mouse_spd_pct": 0.20},
	"pool_regen": {"pool_pos": Vector2(640.0, 300.0), "pool_radius": 200.0, "regen": 1.0},
	"snow_slow": {"mouse_slow_pct": 0.15, "cat_slow_pct": 0.10},
}

# Boss 配置（enemy_td 按 boss_id 走新机制；血量随波次缩放沿用 hp_scale）
const BOSSES := {
	"shuwang":    {"name": "鼠王", "hp": 1200.0, "speed": 26.0, "radius": 88.0},
	"lajiche":    {"name": "垃圾车鼠", "hp": 1500.0, "speed": 22.0, "radius": 92.0},
	"wuyawang":   {"name": "乌鸦王", "hp": 1800.0, "speed": 30.0, "radius": 86.0},
	"xuebengshou": {"name": "雪崩兽", "hp": 2200.0, "speed": 20.0, "radius": 100.0},
}

static func chapter_count() -> int:
	return CHAPTERS.size()

static func get_chapter(id: int) -> Dictionary:
	return CHAPTERS.get(id, CHAPTERS[1])
