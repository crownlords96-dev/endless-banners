## Written by the Rig Editor's Skill effects page (tools/skill_fx_editor.gd). SkillFx
## reads it: picture effects of each character's moves. Edit it there, not by hand.
extends RefCounted

const F := {
	"foe_cassian_scipio": {
		"crescent_tide": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_slash.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"rising_fang": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"riptide_spin": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"static_edge": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_slash.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"maelstrom_blade": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"heaven_splitter": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_cassian_scipio/golden_rings.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		}
	},
	"foe_osman": {
		"crescent_tide": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_osman/crescent_tide_cast.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/crescent_tide_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"rising_fang": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_osman/rising_fang_cast.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/rising_fang_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"riptide_spin": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/riptide_spin_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_osman/riptide_spin_aura.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"static_edge": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_osman/static_edge_cast.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/static_edge_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"maelstrom_blade": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/maelstrom_blade_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_osman/maelstrom_blade_aura.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"heaven_splitter": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/heaven_splitter_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_osman/heaven_splitter_aura.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"azure_wrath": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_osman/azure_wrath_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			}
		}
	},
	"foe_saladin": {
		"storm_lance": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_saladin/storm_lance_cast.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_saladin/storm_lance_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_saladin/storm_lance_aura.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		}
	},
	"foe_zaid_ibn_tariq": {
		"ground_slam": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_zaid_ibn_tariq/ground_slam_cast.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_zaid_ibn_tariq/ground_slam_hit.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_zaid_ibn_tariq/ground_slam_aura.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 6.0
			}
		}
	},
	"foe_antarah_ibn_shaddad": {
		"shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 30.0,
				"x": 4.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 34.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"piercing_arrow": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 52.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 56.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		},
		"eagle_shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 52.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_antarah_ibn_shaddad/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 56.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		}
	},
	"foe_yi_seong_gye": {
		"shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 30.0,
				"x": 4.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 34.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"piercing_arrow": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 52.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 56.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/aura_ring.png",
				"n": 8,
				"fps": 14,
				"size": 26.0,
				"x": 0.0,
				"y": 4.0
			},
			"rep": false
		},
		"eagle_shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_cast.png",
				"n": 8,
				"fps": 18,
				"size": 52.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 56.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_yi_seong_gye/aura_ring.png",
				"n": 8,
				"fps": 14,
				"size": 26.0,
				"x": 0.0,
				"y": 4.0
			},
			"rep": false
		}
	},
	"foe_pelias": {
		"strike": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_trail.png",
				"n": 8,
				"fps": 22,
				"size": 30.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 20,
				"size": 34.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"sunbolt_sweep": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_trail.png",
				"n": 8,
				"fps": 18,
				"size": 44.0,
				"x": 12.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		},
		"cyclone_twirl": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_ring.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 13.0
			},
			"rep": false
		},
		"thunder_pike": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_trail.png",
				"n": 8,
				"fps": 18,
				"size": 44.0,
				"x": 12.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		},
		"charging_thrust": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_trail.png",
				"n": 8,
				"fps": 18,
				"size": 44.0,
				"x": 12.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		},
		"heavens_spear": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_ring.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 13.0
			},
			"rep": false
		},
		"sky_plunge": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_burst.png",
				"n": 8,
				"fps": 18,
				"size": 54.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_pelias/solar_ring.png",
				"n": 8,
				"fps": 16,
				"size": 40.0,
				"x": 0.0,
				"y": 13.0
			},
			"rep": false
		}
	},
	"foe_master_wenwu": {
		"crescent_tide": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_slash.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_mist.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 0.0,
				"y": 12.0
			}
		},
		"rising_fang": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_slash.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_mist.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 0.0,
				"y": 12.0
			}
		},
		"heaven_splitter": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_slash.png",
				"n": 8,
				"fps": 16,
				"size": 60.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_burst.png",
				"n": 8,
				"fps": 16,
				"size": 52.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_master_wenwu/ink_mist.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 0.0,
				"y": 12.0
			}
		}
	},
	"foe_kazenori": {
		"strike": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 20.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 14.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"heavy": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 28.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 20.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"storm_lance": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 42.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 36.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 16,
				"size": 31.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		},
		"crescent_ride": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 45.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 35.0,
				"x": 0.0,
				"y": 0.0
			}
		},
		"thunder_fan": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 39.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 31.0,
				"x": 0.0,
				"y": 0.0
			},
			"rep": false
		},
		"tidal_trample": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 16,
				"size": 42.0,
				"x": 0.0,
				"y": -12.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 16,
				"size": 31.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"skyfall_charge": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_slash.png",
				"n": 8,
				"fps": 18,
				"size": 46.0,
				"x": 10.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_burst.png",
				"n": 8,
				"fps": 18,
				"size": 42.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 16,
				"size": 34.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		},
		"maelstrom_gallop": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 16,
				"size": 45.0,
				"x": 0.0,
				"y": -12.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_kazenori/gale_twister.png",
				"n": 8,
				"fps": 14,
				"size": 39.0,
				"x": 0.0,
				"y": 6.0
			}
		}
	},
	"foe_philip_ii": {
		"sunbolt_sweep": {
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			}
		},
		"cyclone_twirl": {
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			}
		},
		"charging_thrust": {
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			}
		},
		"sky_plunge": {
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			}
		},
		"thunder_pike": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/thrust_cast.png",
				"n": 8,
				"fps": 18,
				"size": 26.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/burst_hit.png",
				"n": 8,
				"fps": 18,
				"size": 28.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			},
			"rep": false
		},
		"heavens_spear": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/thrust_cast.png",
				"n": 8,
				"fps": 18,
				"size": 26.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/burst_hit.png",
				"n": 8,
				"fps": 18,
				"size": 28.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_philip_ii/ground_aura.png",
				"n": 8,
				"fps": 14,
				"size": 22.0,
				"x": 0.0,
				"y": 8.0
			},
			"rep": false
		}
	},
	"foe_arslan": {
		"storm_lance": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		},
		"crescent_ride": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"thunder_fan": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			}
		},
		"tidal_trample": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		},
		"skyfall_charge": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		},
		"maelstrom_gallop": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_cast.png",
				"n": 8,
				"fps": 16,
				"size": 36.0,
				"x": 6.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_hit.png",
				"n": 8,
				"fps": 16,
				"size": 32.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_arslan/solar_aura.png",
				"n": 8,
				"fps": 16,
				"size": 20.0,
				"x": 0.0,
				"y": 6.0
			},
			"rep": false
		}
	},
	"foe_tarkhan_attila": {
		"shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_cast.png",
				"n": 5,
				"fps": 20,
				"size": 18.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 34.0,
				"x": 0.0,
				"y": 0.0
			},
			"trail": {
				"c": "#ff4a14",
				"c2": "#ffd27a",
				"ash": "#4a4040"
			}
		},
		"piercing_arrow": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_cast.png",
				"n": 5,
				"fps": 20,
				"size": 30.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 56.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/aura.png",
				"n": 8,
				"fps": 16,
				"size": 22.0,
				"x": 0.0,
				"y": 4.0
			},
			"rep": false
		},
		"eagle_shot": {
			"cast": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_cast.png",
				"n": 5,
				"fps": 20,
				"size": 34.0,
				"x": 8.0,
				"y": 0.0
			},
			"hit": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 64.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/aura.png",
				"n": 8,
				"fps": 16,
				"size": 26.0,
				"x": 0.0,
				"y": 4.0
			},
			"rep": false
		},
		"fire_rain": {
			"hit": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/shot_hit.png",
				"n": 8,
				"fps": 18,
				"size": 48.0,
				"x": 0.0,
				"y": 0.0
			},
			"aura": {
				"p": "res://assets/art/fx/chars/foe_tarkhan_attila/aura.png",
				"n": 8,
				"fps": 16,
				"size": 24.0,
				"x": 0.0,
				"y": 4.0
			},
			"rep": false
		}
	}
}
