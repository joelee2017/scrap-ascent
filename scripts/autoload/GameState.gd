extends Node

## Global state for Demo B: equipped parts, localization string table structure, and touch toggle.

signal loadout_changed

var locale: String = "zh"
var force_touch_ui: bool = false

var equipped := {
	"arm": "rifle",
	"leg": "standard_jump",
	"backpack": "jet_hover"
}

const STRINGS := {
	"zh": {
		"game_title": "SCRAP ASCENT // 機庫整備",
		"hangar_subtitle": "Demo B：暗黑式斜俯視角・換裝與跳躍飛行驗證",
		"slot_arm": "手臂（主武器）",
		"slot_leg": "腳部（機動）",
		"slot_backpack": "背包（特殊技能）",
		"part_arm_rifle": "廢鐵連發步槍",
		"desc_arm_rifle": "中遠距離精準射擊，適合邊退邊打（風箏）與高台壓制。",
		"part_arm_shotgun": "破片重型霰彈",
		"desc_arm_shotgun": "近距離 5 連散射＋高擊退，貼臉爆發力強。",
		"part_leg_jump": "標準跳躍足",
		"desc_leg_jump": "高跳躍初速、容易跳上貨櫃高台與閃避地面衝擊波。",
		"part_leg_slide": "滑行推進足",
		"desc_leg_slide": "高基礎移速＋長距離高速滑行（Shift），適合地面游擊。",
		"part_pack_shield": "電磁護盾背包",
		"desc_pack_shield": "按 RB（鍵鼠 E／右鍵）開啟全身護盾吸收傷害，額外 +30 裝甲。",
		"part_pack_hover": "噴射懸停背包",
		"desc_pack_hover": "按 LB（鍵鼠 E／右鍵）限時空中懸停移動，可同時 RT 射擊，落地充能。",
		"btn_sortie": "出擊：廢鐵地面戰區",
		"btn_rotate": "旋轉機體方向",
		"btn_hangar": "返回機庫",
		"btn_retry": "重新出擊",
		"hud_ground": "高度：地面 (L0)",
		"hud_platform": "高度：高台 (L1)",
		"hud_air": "高度：空中",
		"controls_hint": "WASD移動 | 滑鼠瞄準/左鍵射擊(軟鎖定) | Space跳躍 | Shift衝刺 | E/右鍵噴射與技能",
		"controls_hint_kbm": "WASD移動 | 滑鼠瞄準/左鍵射擊(軟鎖定) | Space跳躍 | Shift衝刺 | E/右鍵噴射與技能",
		"controls_hint_gamepad": "左搖桿移動 | 右搖桿瞄準/RT射擊(軟鎖定) | A跳躍 | B衝刺 | LB噴射懸停 | RB背包技能",
		"controls_hint_touch": "左搖桿移動 | 自動鎖定最近敵人 | 右側四鈕：射擊/跳躍/衝刺/噴射",
		"wave_clear": "區域掃蕩完成！",
		"mech_down": "機體受損過重！",
		"boss_name": "重型掠奪者機甲 [小 BOSS]"
	},
	"en": {
		"game_title": "SCRAP ASCENT // HANGAR",
		"hangar_subtitle": "Demo B: Oblique Top-Down Loadout & Jump/Hover Test",
		"slot_arm": "ARM (Weapon)",
		"slot_leg": "LEG (Mobility)",
		"slot_backpack": "BACKPACK (Skill)",
		"part_arm_rifle": "Scrap Auto Rifle",
		"desc_arm_rifle": "Steady mid-long range rifle. Great for kiting and high-ground fire.",
		"part_arm_shotgun": "Shrapnel Shotgun",
		"desc_arm_shotgun": "5-pellet spread with heavy knockback for close-quarters burst.",
		"part_leg_jump": "Standard Jump Legs",
		"desc_leg_jump": "High jump impulse for scaling containers and clearing shockwaves.",
		"part_leg_slide": "Slide Thruster Legs",
		"desc_leg_slide": "Fast base speed and long ground slide dash (Shift).",
		"part_pack_shield": "Aegis Shield Pack",
		"desc_pack_shield": "Hold E / Right-Click for energy barrier +30 Max HP.",
		"part_pack_hover": "Jet Hover Pack",
		"desc_pack_hover": "Hold E / Right-Click for timed aerial hover. Recharges on ground.",
		"btn_sortie": "SORTIE: SCRAPYARD",
		"btn_rotate": "Rotate Preview",
		"btn_hangar": "Return to Hangar",
		"btn_retry": "Retry Sortie",
		"hud_ground": "ALT: GROUND (L0)",
		"hud_platform": "ALT: PLATFORM (L1)",
		"hud_air": "ALT: AIRBORNE",
		"controls_hint": "WASD Move | Mouse Aim/LMB Shoot (Soft Lock) | Space Jump | Shift Slide | E/RMB Skill",
		"controls_hint_kbm": "WASD Move | Mouse Aim/LMB Shoot (Soft Lock) | Space Jump | Shift Slide | E/RMB Skill",
		"controls_hint_gamepad": "L-Stick Move | R-Stick Aim/RT Shoot (Soft Lock) | A Jump | B Dash | LB Hover | RB Skill",
		"controls_hint_touch": "L-Stick Move | Auto-Lock Nearest Enemy | Right Buttons: Fire/Jump/Dash/Jet",
		"wave_clear": "SECTOR CLEARED!",
		"mech_down": "MECH CRITICAL!",
		"boss_name": "HEAVY RAIDER MECH [MINI-BOSS]"
	}
}

func tr_key(key: String) -> String:
	var table: Dictionary = STRINGS.get(locale, STRINGS["zh"])
	return table.get(key, key)

func set_part(slot: String, part_id: String) -> void:
	if equipped.has(slot) and equipped[slot] != part_id:
		equipped[slot] = part_id
		loadout_changed.emit()

func get_arm_data() -> Dictionary:
	return PartData.get_arm(equipped["arm"])

func get_leg_data() -> Dictionary:
	return PartData.get_leg(equipped["leg"])

func get_backpack_data() -> Dictionary:
	return PartData.get_backpack(equipped["backpack"])

func get_max_hp() -> int:
	return 100 + int(get_leg_data().get("max_hp_bonus", 0)) + int(get_backpack_data().get("max_hp_bonus", 0))
