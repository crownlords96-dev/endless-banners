## Written by the Rig Editor's Pages window (tools/page_editor.gd). PageCfg reads it
## and the Daily rewards window, the level-up page and the level bar apply it.
## Edit it there, not by hand.
extends RefCounted

const E := {
	"daily": {
		"frame": "res://assets/art/pages/daily/frame.png",
		"bg": "res://assets/art/pages/daily/bg.png",
		"parts": {
			"header": {
				"pic": "res://assets/art/pages/daily/header_pic.png"
			},
			"close": {
				"pic": "res://assets/art/pages/daily/close_pic.png"
			},
			"login_title": {
				"pic": "res://assets/art/pages/daily/login_title_pic.png"
			},
			"quests_title": {
				"pic": "res://assets/art/pages/daily/quests_title_pic.png"
			}
		}
	}
}
