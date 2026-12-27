#!/bin/sh
# Yahya's Gemini win videos for the Lucky Wheel (Dec 27) -> the game's video format.
#   sh tools/wheel_win_video.sh SRC_DIR            (SRC_DIR holds win_<key>.mp4)
# Writes assets/art/wheel/win/win_<key>.ogv (960x540 Theora + Vorbis, about 1.7 MB).
# Keys: grand gold_s gold_l key_s key_g book shards shooter gems effect.
set -e
out="$(dirname "$0")/../assets/art/wheel/win"
mkdir -p "$out"
for f in "$1"/win_*.mp4; do
	k="$(basename "$f" .mp4)"
	ffmpeg -v error -y -i "$f" -vf scale=960:540 -c:v libtheora -q:v 5 -c:a libvorbis -q:a 2 -ac 2 "$out/$k.ogv"
	echo "$k.ogv"
done
