class_name RPGCatalog
extends RefCounted

## Static definitions for weapons, active skills, in-run relics, village buildings, and bounties.

const WEAPON_ORDER := ["sword", "hammer", "bow"]

const WEAPONS := {
	"sword": {
		"id": "sword",
		"name": "骑士剑",
		"base_atk": 16,
		"desc": "前3格斩击 · 破绽1.5x",
		"color": "#42f5ff",
	},
	"hammer": {
		"id": "hammer",
		"name": "重锤",
		"base_atk": 20,
		"desc": "前3×3击退 · 碎石 · 冰冻2.0x碎冰",
		"color": "#ffbe3b",
	},
	"bow": {
		"id": "bow",
		"name": "猎弓",
		"base_atk": 15,
		"desc": "直线4格穿透 · 贴身伤害减半",
		"color": "#7cff96",
	},
}

const SKILLS := {
	"lunge": {
		"id": "lunge",
		"key": "Q",
		"name": "突刺飞跃",
		"cost": 2,
		"damage": 18,
		"desc": "跨2格(可越水/刺)并斩击落点前方",
	},
	"frost_nova": {
		"id": "frost_nova",
		"key": "E",
		"name": "冰霜新星",
		"cost": 3,
		"freeze_turns": 2,
		"desc": "冻结周围3×3敌人2回合",
	},
	"parry": {
		"id": "parry",
		"key": "F",
		"name": "盾反架势",
		"cost": 1,
		"reflect_dmg": 14,
		"desc": "本回合格挡来袭攻击并反伤眩晕",
	},
}

const RELICS := {
	"swift_step": {"name": "迅捷步伐", "desc": "每走 4 步，下次攻击 1.8x 暴击"},
	"blast_master": {"name": "爆破专家", "desc": "炸药桶不伤己，爆炸伤害升至 30"},
	"blood_crest": {"name": "嗜血徽章", "desc": "每次击杀回复 3 点 HP"},
	"crate_master": {"name": "推箱大师", "desc": "推箱撞击敌人造成 14 点伤害"},
	"frost_heart": {"name": "寒霜之心", "desc": "冰霜新星减 1 SP 消耗且造成 6 点伤害"},
	"ember_edge": {"name": "余烬之刃", "desc": "切换武器后下一次攻击 +5 伤害"},
}

const BUILDING_ORDER := ["plaza", "smith", "alchemy", "shrine", "portal"]

const BUILDINGS := {
	"plaza": {
		"id": "plaza",
		"name": "冒险营火广场",
		"max_level": 3,
		"desc": "村庄中心营火与悬赏公告板，提升探险者基础生命上限。",
		"level_bonuses": [
			"废墟营地",
			"Lv.1：基础HP +0，解锁 1 个悬赏槽",
			"Lv.2：基础HP +15，解锁 2 个悬赏槽",
			"Lv.3：基础HP +30，解锁全部 3 个悬赏槽",
		],
		"costs": {
			1: {"gold": 10, "wood": 4},
			2: {"gold": 25, "wood": 6, "stone": 4},
			3: {"gold": 50, "wood": 10, "stone": 8, "mithril": 2},
		},
	},
	"smith": {
		"id": "smith",
		"name": "铁匠铺",
		"max_level": 3,
		"desc": "锻造与淬火剑/锤/弓，提高地下城武器基础攻击力。",
		"level_bonuses": [
			"废弃铁砧",
			"Lv.1：武器可锻造至 +1 阶",
			"Lv.2：武器可锻造至 +2 阶",
			"Lv.3：武器可锻造至 +3 阶（大师淬火）",
		],
		"costs": {
			1: {"gold": 15, "wood": 4, "stone": 4},
			2: {"gold": 30, "wood": 6, "stone": 6, "mithril": 1},
			3: {"gold": 65, "wood": 10, "stone": 10, "mithril": 3},
		},
	},
	"alchemy": {
		"id": "alchemy",
		"name": "炼金工坊",
		"max_level": 3,
		"desc": "调配地下城携带药水与探险补给，提升续航能力。",
		"level_bonuses": [
			"待建造（救回炼金师或花费资源修建）",
			"Lv.1：可携带 1 瓶治疗药水",
			"Lv.2：可携带 2 瓶治疗药水，恢复量提升",
			"Lv.3：可携带 3 瓶治疗药水，出发自带护盾",
		],
		"costs": {
			1: {"gold": 20, "wood": 6, "stone": 4},
			2: {"gold": 40, "wood": 8, "mithril": 2},
			3: {"gold": 75, "wood": 12, "mithril": 4},
		},
	},
	"shrine": {
		"id": "shrine",
		"name": "先祖神殿",
		"max_level": 3,
		"desc": "点亮先祖赐福天赋，提高阵亡资源保留率与起始精力。",
		"level_bonuses": [
			"倾颓石坛（需石砖与魂晶修复）",
			"Lv.1：可激活 1 阶神殿赐福",
			"Lv.2：可激活 2 阶神殿赐福",
			"Lv.3：可激活全部 3 阶神殿赐福",
		],
		"costs": {
			1: {"gold": 20, "stone": 8, "soul_crystal": 1},
			2: {"gold": 45, "stone": 12, "soul_crystal": 2},
			3: {"gold": 80, "stone": 16, "soul_crystal": 4},
		},
	},
	"portal": {
		"id": "portal",
		"name": "地下城传送门",
		"max_level": 3,
		"desc": "稳定深渊空间通道，开启更高层数直通入口。",
		"level_bonuses": [
			"残破法阵",
			"Lv.1：可前往第 1 层地下城",
			"Lv.2：解锁直通第 2 层（掉落倍率 1.35x）",
			"Lv.3：解锁直通第 3 层（掉落倍率 1.70x）",
		],
		"costs": {
			1: {"gold": 15, "stone": 5},
			2: {"gold": 35, "stone": 8, "soul_crystal": 1},
			3: {"gold": 70, "stone": 14, "soul_crystal": 3},
		},
	},
}

const SHRINE_TALENTS := [
	{"id": "keep_rate", "name": "魂火守护", "req_lv": 1, "cost": {"gold": 20, "soul_crystal": 1}, "desc": "阵亡资源保留率由 40% 提升至 65%"},
	{"id": "start_sp", "name": "灵能充盈", "req_lv": 2, "cost": {"gold": 30, "soul_crystal": 2}, "desc": "进入地牢起始精力 SP +2"},
	{"id": "lucky_chest", "name": "丰饶祝福", "req_lv": 3, "cost": {"gold": 45, "soul_crystal": 3}, "desc": "开启宝箱额外获得 +10 金币与 +1 魂晶"},
]

const BOUNTIES := [
	{"id": "kill_enemies", "title": "清理地牢魔物", "desc": "在地牢中累计击败 6 名敌人", "target": 6, "reward": {"gold": 35, "soul_crystal": 1}},
	{"id": "solve_puzzle", "title": "机关破解专家", "desc": "在地牢中解开 1 座符文谜题房", "target": 1, "reward": {"mithril": 2, "soul_crystal": 1}},
	{"id": "slay_boss", "title": "讨伐深渊领主", "desc": "击败任意层 Boss 并带回战利品", "target": 1, "reward": {"gold": 60, "mithril": 2, "soul_crystal": 2}},
]

const RESOURCE_LABELS := {
	"gold": "金币",
	"wood": "原木",
	"stone": "石砖",
	"mithril": "秘银",
	"soul_crystal": "魂晶",
}


static func format_cost(cost: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["gold", "wood", "stone", "mithril", "soul_crystal"]:
		var amt := int(cost.get(k, 0))
		if amt > 0:
			parts.append("%s %d" % [str(RESOURCE_LABELS.get(k, k)), amt])
	return " / ".join(parts) if not parts.is_empty() else "免费"
