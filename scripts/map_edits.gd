## Written by the Rig Editor's World map page (tools/map_editor.gd). MapCfg reads it:
## the layered world maps (Gemini pictures), their stops, roads and anchor points.
## Edit it there, not by hand. Empty = the game keeps its old drawn road map.
extends RefCounted

const M := {
	"maps": {
		"map": {
			"n": "Andalusia ",
			"civ": "",
			"h": 768,
			"zoom": 1.0,
			"parts": [
				{
					"x": 0,
					"w": 1792,
					"layers": [
						{
							"name": "sea",
							"p": "res://assets/art/map/map/part1_sea.png",
							"depth": 1.0,
							"fx": "shimmer",
							"speed": 1.0,
							"a": 1.0,
							"key": 0
						},
						{
							"name": "land",
							"p": "res://assets/art/map/map/part1_land.png",
							"depth": 1.0,
							"fx": "none",
							"speed": 1.0,
							"a": 1.0,
							"key": 2
						},
						{
							"name": "relief",
							"p": "res://assets/art/map/map/part1_relief.png",
							"depth": 1.0,
							"fx": "none",
							"speed": 1.0,
							"a": 1.0,
							"key": 2
						},
						{
							"name": "landmarks",
							"p": "res://assets/art/map/map/part1_landmarks.png",
							"depth": 1.0,
							"fx": "none",
							"speed": 1.0,
							"a": 1.0,
							"key": 2
						},
						{
							"name": "clouds",
							"p": "res://assets/art/map/map/part1_clouds.png",
							"depth": 1.13,
							"fx": "drift",
							"speed": 1.0,
							"a": 0.85,
							"key": 2
						}
					]
				}
			],
			"points": [
				{
					"id": "p1",
					"x": 423,
					"y": 562,
					"kind": "castle",
					"n": "",
					"stage": 1
				},
				{
					"id": "p2",
					"x": 634,
					"y": 500,
					"kind": "town",
					"n": "",
					"stage": 0
				},
				{
					"id": "p3",
					"x": 747,
					"y": 519,
					"kind": "stage",
					"n": "",
					"stage": 3
				},
				{
					"id": "p4",
					"x": 898,
					"y": 494,
					"kind": "town",
					"n": "",
					"stage": 0
				},
				{
					"id": "p5",
					"x": 964,
					"y": 437,
					"kind": "castle",
					"n": "",
					"stage": 5
				},
				{
					"id": "p6",
					"x": 1191,
					"y": 343,
					"kind": "stage",
					"n": "",
					"stage": 6
				},
				{
					"id": "p7",
					"x": 1247,
					"y": 449,
					"kind": "stage",
					"n": "",
					"stage": 7
				},
				{
					"id": "p8",
					"x": 1515,
					"y": 394,
					"kind": "stage",
					"n": "",
					"stage": 8
				},
				{
					"id": "p9",
					"x": 1580,
					"y": 435,
					"kind": "town",
					"n": "",
					"stage": 0
				},
				{
					"id": "p10",
					"x": 1736,
					"y": 248,
					"kind": "stage",
					"n": "",
					"stage": 10
				},
				{
					"id": "p11",
					"x": 1437,
					"y": 177,
					"kind": "stage",
					"n": "",
					"stage": 11
				},
				{
					"id": "p12",
					"x": 1097,
					"y": 224,
					"kind": "castle",
					"n": "",
					"stage": 12
				},
				{
					"id": "p13",
					"x": 1072,
					"y": 31,
					"kind": "stage",
					"n": "",
					"stage": 13
				},
				{
					"id": "p14",
					"x": 823,
					"y": 166,
					"kind": "castle",
					"n": "",
					"stage": 14
				},
				{
					"id": "p15",
					"x": 958,
					"y": 341,
					"kind": "stage",
					"n": "",
					"stage": 15
				},
				{
					"id": "p16",
					"x": 759,
					"y": 379,
					"kind": "stage",
					"n": "",
					"stage": 16
				},
				{
					"id": "p17",
					"x": 550,
					"y": 328,
					"kind": "castle",
					"n": "",
					"stage": 17
				},
				{
					"id": "p18",
					"x": 569,
					"y": 160,
					"kind": "town",
					"n": "",
					"stage": 0
				},
				{
					"id": "p19",
					"x": 302,
					"y": 273,
					"kind": "stage",
					"n": "",
					"stage": 19
				},
				{
					"id": "p20",
					"x": 384,
					"y": 398,
					"kind": "stage",
					"n": "",
					"stage": 20
				},
				{
					"id": "p21",
					"x": 59,
					"y": 285,
					"kind": "stage",
					"n": "",
					"stage": 21
				},
				{
					"id": "p22",
					"x": 222,
					"y": 31,
					"kind": "stage",
					"n": "",
					"stage": 22
				}
			],
			"paths": [
				[
					"p1",
					"p2"
				],
				[
					"p2",
					"p3"
				],
				[
					"p3",
					"p4"
				],
				[
					"p4",
					"p5"
				],
				[
					"p5",
					"p6"
				],
				[
					"p6",
					"p7"
				],
				[
					"p7",
					"p8"
				],
				[
					"p8",
					"p9"
				],
				[
					"p9",
					"p10"
				],
				[
					"p10",
					"p11"
				],
				[
					"p11",
					"p12"
				],
				[
					"p12",
					"p13"
				],
				[
					"p13",
					"p14"
				],
				[
					"p14",
					"p15"
				],
				[
					"p15",
					"p16"
				],
				[
					"p16",
					"p17"
				],
				[
					"p17",
					"p18"
				],
				[
					"p18",
					"p19"
				],
				[
					"p19",
					"p20"
				],
				[
					"p20",
					"p21"
				],
				[
					"p21",
					"p22"
				]
			],
			"anchors": [],
			"ui": {
				"compass": "res://assets/art/map/map/ui_compass.png",
				"ribbon": "res://assets/art/map/map/ui_ribbon.png"
			}
		}
	},
	"active": "map"
}
