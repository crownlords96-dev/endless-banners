#!/bin/bash
# Yahya's season film (MP4, 16:9) -> the .ogv the game plays (Godot itself only knows Theora).
# bash tools/pass_film.sh film.mp4 <season id>
set -e
out="assets/art/pass/film_$2.ogv"
ffmpeg -y -v error -i "$1" -vf "scale=1280:720:force_original_aspect_ratio=increase,crop=1280:720,fps=24" \
	-c:v libtheora -q:v 6 -g 48 -c:a libvorbis -q:a 4 -ac 2 "$out"
ls -la "$out"
