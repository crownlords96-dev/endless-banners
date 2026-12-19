## Written by the Rig Editor's Pages window (tools/page_editor.gd). PageCfg reads it
## and the Daily rewards window, the level-up page and the level bar apply it.
## Edit it there, not by hand.
extends RefCounted

const E := {
	"daily": {
		"frame": "res://assets/art/pages/daily/frame.png",
		"frame_m": 64,
		"frame_tile": true,
		"frame_top": "res://assets/art/pages/daily/frame_crown.png",
		"frame_top_y": 8,
		"bg": "res://assets/art/pages/daily/bg.png",
		"bg_tile": "res://assets/art/pages/daily/bg_tile.png",
		"parts": {
			"header": {
				"pic": "res://assets/art/pages/daily/header_ribbon.png",
				"y": 24
			},
			"close": {
				"pic": "res://assets/art/pages/daily/close_pic.png"
			},
			"login_title": {
				"pic": "res://assets/art/pages/daily/login_title_pic.png",
				"h": 28
			},
			"quests_title": {
				"pic": "res://assets/art/pages/daily/quests_title_pic.png",
				"h": 28
			},
			"days": {
				"pic": "res://assets/art/pages/daily/tile_locked.png",
				"pic2": "res://assets/art/pages/daily/tile_today.png",
				"pic3": "res://assets/art/pages/daily/tile_claimed.png",
				"m": 10
			},
			"claim": {
				"pic": "res://assets/art/pages/daily/claim_pic.png",
				"m": 20
			},
			"quest_rows": {
				"pic2": "res://assets/art/pages/daily/quest_rows_pic2.png",
				"m": 10
			},
			"ad_row": {
				"pic": "res://assets/art/pages/daily/ad_row_pic.png",
				"m": 16
			},
			"watch": {
				"pic": "res://assets/art/pages/daily/watch_pic.png",
				"m": 20
			}
		}
	}
}
