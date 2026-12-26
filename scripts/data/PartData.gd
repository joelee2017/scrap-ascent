class_name PartData
extends RefCounted

## Static definitions for Demo B mech parts (3 slots x 2 variants each).
## Visual colors and combat stats are defined here so Hangar and Battle share one source of truth.

const ARMS := {
	"rifle": {
		"id": "rifle",
		"name_key": "part_arm_rifle",
		"desc_key": "desc_arm_rifle",
		"damage": 18,
		"pellets": 1,
		"spread_deg": 2.0,
		"fire_interval": 0.22,
		"projectile_speed": 740.0,
		"range": 620.0,
		"knockback": 45.0,
		"color_primary": Color("#64748b"),
		"color_accent": Color("#38bdf8"),
		"stats_preview": {"firepower": 65, "range": 90, "rate": 80}
	},
	"shotgun": {
		"id": "shotgun",
		"name_key": "part_arm_shotgun",
		"desc_key": "desc_arm_shotgun",
		"damage": 11,
		"pellets": 5,
		"spread_deg": 28.0,
		"fire_interval": 0.56,
		"projectile_speed": 610.0,
		"range": 300.0,
		"knockback": 130.0,
		"color_primary": Color("#b45309"),
		"color_accent": Color("#f59e0b"),
		"stats_preview": {"firepower": 95, "range": 40, "rate": 42}
	}
}

const LEGS := {
	"standard_jump": {
		"id": "standard_jump",
		"name_key": "part_leg_jump",
		"desc_key": "desc_leg_jump",
		"move_speed": 235.0,
		"jump_velocity": 365.0,
		"dash_speed": 460.0,
		"dash_duration": 0.16,
		"dash_cooldown": 0.85,
		"max_hp_bonus": 20,
		"color_primary": Color("#475569"),
		"color_accent": Color("#22c55e"),
		"stats_preview": {"speed": 65, "jump": 95, "dash": 50}
	},
	"slide_thruster": {
		"id": "slide_thruster",
		"name_key": "part_leg_slide",
		"desc_key": "desc_leg_slide",
		"move_speed": 280.0,
		"jump_velocity": 285.0,
		"dash_speed": 680.0,
		"dash_duration": 0.28,
		"dash_cooldown": 0.65,
		"max_hp_bonus": 0,
		"color_primary": Color("#334155"),
		"color_accent": Color("#f97316"),
		"stats_preview": {"speed": 90, "jump": 60, "dash": 95}
	}
}

const BACKPACKS := {
	"shield": {
		"id": "shield",
		"name_key": "part_pack_shield",
		"desc_key": "desc_pack_shield",
		"skill_type": "shield",
		"max_energy": 100.0,
		"energy_drain": 28.0,
		"energy_regen": 18.0,
		"max_hp_bonus": 30,
		"color_primary": Color("#1d4ed8"),
		"color_accent": Color("#60a5fa"),
		"stats_preview": {"defense": 95, "mobility": 45, "energy": 80}
	},
	"jet_hover": {
		"id": "jet_hover",
		"name_key": "part_pack_hover",
		"desc_key": "desc_pack_hover",
		"skill_type": "hover",
		"max_energy": 100.0,
		"energy_drain": 20.0,
		"energy_regen": 35.0,
		"hover_altitude": 72.0,
		"hover_speed_mult": 1.15,
		"max_hp_bonus": 0,
		"color_primary": Color("#991b1b"),
		"color_accent": Color("#fbbf24"),
		"stats_preview": {"defense": 40, "mobility": 95, "energy": 75}
	}
}

static func get_arm(id: String) -> Dictionary:
	return ARMS.get(id, ARMS["rifle"])

static func get_leg(id: String) -> Dictionary:
	return LEGS.get(id, LEGS["standard_jump"])

static func get_backpack(id: String) -> Dictionary:
	return BACKPACKS.get(id, BACKPACKS["jet_hover"])
