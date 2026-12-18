class_name MailNews
extends RefCounted
## Letters that ship inside the game (Mail page, Updates tab). Each one reaches every
## player once. Add a letter with every new version of the game ("ver" = the version in
## project.godot that brings it); a letter without "ver" arrives at once.
##
## Fields: id (unique, never reuse), cat ("update" or "reward"), title, from, body
## (\n = new line), t ("YYYY-MM-DD HH:MM:SS" UTC, optional), rw (optional reward:
## {"gold": n, "gems": n, "items": {item_id: n}, "keys": {"wood"|"silver"|"gold"|"legend": n}}),
## del_days (optional: the letter deletes itself that many days after it arrived).
##
## Letters written on the server (Firebase) reach players without a new version:
## see MAIL_GUIDE.md.

const LETTERS := [
	{"id": "welcome_1", "cat": "update", "title": "Welcome, Commander!", "from": "Crown 96 Team", "t": "2026-12-18 08:00:00",
		"body": "Welcome to Crown 96!\n\nThis is your Mail. Here you will find:\n- Reports of your Arena duels\n- News about game updates and what is coming soon\n- Rewards from the Crown 96 Team. Press Claim to take them.\n\nA small gift to start your journey is attached. Good luck in battle!",
		"rw": {"gold": 500}},
	{"id": "update_0_1_0", "ver": "0.1.0", "cat": "update", "title": "Update 0.1.0: Mail has arrived", "from": "Crown 96 Team", "t": "2026-12-18 08:00:00",
		"body": "What is new:\n- Mail: Arena reports, update news and rewards in one place.\n- Read & Claim All takes every reward at once.\n\nComing soon:\n- More civilizations and their stories on the World Map.\n- New commanders in the Crown Treasury."},
]
