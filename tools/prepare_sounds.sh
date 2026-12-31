#!/bin/sh
# Game copies of the sounds in assets/: 22 kHz mono WAV. Needs ffmpeg.
set -e
cd "$(dirname "$0")/.."
conv() { ffmpeg -v error -y "$@"; }
out=audio/rescue
conv -i "assets/Dripping Water.wav" -ac 1 -ar 22050 $out/asset_drips.wav
conv -i "assets/wind woosh loop.ogg" -ac 1 -ar 22050 $out/wind.wav
conv -ss 20 -t 45 -i assets/dungeon002.ogg -ac 1 -ar 22050 -af "afade=in:d=2,afade=out:st=43:d=2" $out/asset_dungeon.wav
conv -t 30 -i assets/evil.ogg -ac 1 -ar 22050 -af "afade=in:d=1,afade=out:st=28:d=2" $out/asset_hunt.wav
conv -i assets/laugh-evil-1.ogg -ac 1 -ar 22050 $out/asset_laugh.wav
# Single steps out of the longer recording.
i=0
for at in $(ffmpeg -i assets/Footsteps.wav -af silencedetect=noise=-32dB:d=0.12 -f null - 2>&1 | sed -n 's/.*silence_end: \([0-9.]*\).*/\1/p' | head -2); do
	i=$((i + 1))
	conv -ss "$at" -t 0.3 -i assets/Footsteps.wav -ac 1 -ar 22050 -af "afade=out:st=0.22:d=0.08" $out/asset_step$i.wav
done
echo "steps cut: $i"
