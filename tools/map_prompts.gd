extends RefCounted
## Gemini prompts for the World map page (tools/map_editor.gd). {PLACE} is replaced by the
## country or civilization typed on the page. The same prompts, with steps in Arabic for
## Yahya, are in the project files: crown96-world-map/MAP_PROMPTS.md.

const ORDER := ["master", "next", "sea", "land", "relief", "landmarks", "clouds", "fx_ship", "fx_smoke", "fx_flag", "fx_birds", "fx_waves", "compass", "ribbon"]

const STYLE := "Style: 16-bit pixel art like a classic SNES-era JRPG overworld map, crisp square pixels, no anti-aliasing, no blur, no dithering dots (flat colour bands), clean dark outlines, rich but limited warm palette, seen straight from above with tiny 3/4-view buildings."

const P := {
	"master": {"t": "1. Whole map (first part)", "how": "New Gemini chat, nothing attached. Save the picture: it is the base for every layer.",
		"p": "Create a top-down fantasy world map of {PLACE} for a 2D pixel-art strategy game. {STYLE} The land follows the real geography of {PLACE} (coasts, rivers, mountains, deserts, forests, islands where they really are) but simplified and stylized. Place 8 to 12 landmarks typical of {PLACE}'s civilization in its golden age: the capital city, castles and fortresses, a harbour, temples or mosques or pagodas or cathedrals (whatever fits {PLACE}), villages, and one famous natural wonder. Leave clear open ground between the landmarks so a road can be drawn over the map later. Sea around the land in deep teal, lighter shallow water along the coasts. Do NOT draw: roads, paths, dotted lines, text, letters, names, labels, numbers, icons, UI, frames, borders, a compass, a legend, flags, banners, smoke, fire, birds, ships or anything else that should move. The whole picture is the map, edge to edge, no margins. Landscape picture, aspect ratio 21:9."},
	"next": {"t": "2. Next part (to the right)", "how": "New chat. Attach the LAST part's whole picture. Write the new region's name instead of {PLACE} if you want another land.",
		"p": "The attached picture is the left part of a pixel-art world map of {PLACE}. Draw the NEXT part that continues it to the right, in exactly the same style, palette, pixel size, scale and lighting. The left edge of your picture must continue the right edge of the attached picture exactly: the same coastline, sea, rivers, mountains and forests carry on without a seam. Add 6 to 10 new landmarks typical of {PLACE} (cities, castles, a harbour, temples, villages, a natural wonder), with open ground between them. {STYLE} Do NOT draw roads, paths, text, names, labels, icons, UI, frames, a compass, flags, banners, smoke, fire, birds or ships. Edge to edge, no margins. Landscape picture, aspect ratio 21:9."},
	"sea": {"t": "Layer: sea", "how": "New chat. Attach the part's whole picture. On the page pick key \"None\" for this layer.",
		"p": "Edit the attached pixel-art map. Remove ALL land, islands, mountains, forests and buildings, and fill where they were with the same sea, keeping the lighter shallow water near where the coasts were. Keep exactly the same picture size, framing and pixel style. The result is only water, edge to edge. No text."},
	"land": {"t": "Layer: land (ground)", "how": "New chat. Attach the part's whole picture. Key: Magenta.",
		"p": "Edit the attached pixel-art map. Keep ONLY the ground of the land: grass, sand, desert, snow, soil, rivers, lakes and the coast edge, exactly where they are. Remove all mountains, hills, forests, trees and buildings, and fill those spots with the matching ground around them. Replace all the sea with flat pure magenta #FF00FF (one flat colour, no texture, no shading). Keep exactly the same picture size and positions. No text."},
	"relief": {"t": "Layer: mountains and forests", "how": "New chat. Attach the part's whole picture. Key: Magenta.",
		"p": "Edit the attached pixel-art map. Keep ONLY the mountains, hills, volcanoes, cliffs, forests and trees, exactly where they are and exactly as drawn. Everything else (sea, ground, rivers, buildings) becomes flat pure magenta #FF00FF, one flat colour with no texture, shadow or glow. Do not add smoke or fire. Same picture size and positions. No text."},
	"landmarks": {"t": "Layer: cities and landmarks", "how": "New chat. Attach the part's whole picture. Key: Magenta.",
		"p": "Edit the attached pixel-art map. Keep ONLY the buildings and landmarks: cities, castles, fortresses, towers, harbours, temples, villages, bridges, ruins and monuments, exactly where they are and exactly as drawn. Everything else (sea, ground, mountains, forests) becomes flat pure magenta #FF00FF, one flat colour with no texture, shadow or glow. No flags, smoke or fire. Same picture size and positions. No text."},
	"clouds": {"t": "Layer: clouds", "how": "New chat. Attach the part's whole picture (only as a size guide). Key: Magenta. Effect: drift.",
		"p": "Using the attached map only as a guide for size and pixel style, draw 5 to 7 small soft pixel-art clouds scattered over the picture, white with light blue-grey shading, slightly transparent-looking. The background is flat pure magenta #FF00FF everywhere else: one flat colour, nothing else, no map. Same picture size."},
	"fx_ship": {"t": "Moving: ship (strip)", "how": "New chat. Attach the part's picture (style guide). Add it on an Fx anchor at sea, 6 frames, motion: drift.",
		"p": "Draw a horizontal sprite strip of 6 animation frames, side by side, equal width, evenly spaced: a small wooden sailing ship with a white sail, bobbing on small waves, seen from the side. Same pixel-art style and pixel size as the attached map. Flat pure magenta #FF00FF background, nothing else, no text. Wide picture, 6:1."},
	"fx_smoke": {"t": "Moving: smoke (strip)", "how": "New chat. Attach the part's picture. Fx anchor over a chimney or volcano, 6 frames.",
		"p": "Draw a horizontal sprite strip of 6 animation frames, side by side, equal width, evenly spaced: a thin column of grey smoke rising and curling from a chimney top, looping. Same pixel-art style and pixel size as the attached map. Flat pure magenta #FF00FF background, nothing else, no text. Wide picture, 6:1."},
	"fx_flag": {"t": "Moving: flag (strip)", "how": "New chat. Attach the part's picture. Fx anchor on a castle tower, 4 frames.",
		"p": "Draw a horizontal sprite strip of 4 animation frames, side by side, equal width, evenly spaced: a small flag of {PLACE} on a pole, waving in the wind, looping. Same pixel-art style and pixel size as the attached map. Flat pure magenta #FF00FF background, nothing else, no text. Wide picture, 4:1."},
	"fx_birds": {"t": "Moving: birds (strip)", "how": "New chat. Attach the part's picture. Fx anchor in the sky, 6 frames, motion: drift.",
		"p": "Draw a horizontal sprite strip of 6 animation frames, side by side, equal width, evenly spaced: a small flock of 3 white seabirds flapping their wings, seen from above, looping. Same pixel-art style and pixel size as the attached map. Flat pure magenta #FF00FF background, nothing else, no text. Wide picture, 6:1."},
	"fx_waves": {"t": "Moving: sea foam (strip)", "how": "New chat. Attach the part's picture. Fx anchors along a coast, 4 frames.",
		"p": "Draw a horizontal sprite strip of 4 animation frames, side by side, equal width, evenly spaced: a short line of white sea foam lapping on a shore, looping. Same pixel-art style and pixel size as the attached map. Flat pure magenta #FF00FF background, nothing else, no text. Wide picture, 4:1."},
	"compass": {"t": "Frame: compass", "how": "New chat. Attach the part's picture. Put it on the page under Game frame pictures.",
		"p": "Draw a pixel-art compass rose: a gold and bronze eight-point star with a small round centre, and the letters N, E, S, W in bold cream pixel letters with a dark outline, in the same pixel style as the attached map. Alone in the middle of a flat pure magenta #FF00FF background, nothing else. Square picture."},
	"ribbon": {"t": "Frame: region ribbon", "how": "New chat. Attach the part's picture. Put it on the page under Game frame pictures.",
		"p": "Draw an empty pixel-art banner ribbon: a long cream parchment strip with a brown outline and folded, notched ends, NO text on it, in the same pixel style as the attached map. Alone on a flat pure magenta #FF00FF background, nothing else. Wide picture, 6:1."},
}

static func text(k: String, place: String) -> String:
	var pl := place.strip_edges()
	if pl == "":
		pl = "a medieval kingdom"
	return String(P[k]["p"]).replace("{STYLE}", STYLE).replace("{PLACE}", pl)
