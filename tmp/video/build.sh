#!/usr/bin/env bash
set -euo pipefail

FF='C:/Users/neshl/AppData/Local/Microsoft/WinGet/Packages/Gyan.FFmpeg_Microsoft.Winget.Source_8wekyb3d8bbwe/ffmpeg-8.1.1-full_build/bin/ffmpeg.exe'
SHOTS_DIR='C:/Users/projects/evermama-habit-builder/store-assets/android/screenshots'
FONT='C\:/Users/projects/evermama-habit-builder/assets/fonts/CormorantGaramond-Italic.ttf'
TMP='C:/Users/projects/evermama-site/tmp/video'
OUT='C:/Users/projects/evermama-site/assets/video/evermama-preview.mp4'

# Shot table: filename | duration_seconds | caption_y
# All shots 3.7s except the closer at 6.9s. Captions read from caption_N.txt.
# caption_y tuned per shot to clear app UI on the Android 1080x2340 canvas
# — Android shots fill the area iOS reserved for the home-indicator gutter,
# so a uniform y (the iOS approach) collides with begin buttons on 4 / 6
# and with bottom tab bars on 3 / 5 / 7 / 8.
SHOTS=(
  "01-welcome.png|3.7|1840"
  "02-onboarding-picker.png|3.7|1840"
  "03-home.png|3.7|1840"
  "04-habit-sheet-step.png|3.7|1570"
  "05-library.png|3.7|1840"
  "06-build.png|3.7|2012"
  "07-all-done.png|3.7|1867"
  "08-future-me.png|6.9|1840"
)

# Build per-shot clip with Ken Burns push-in + faded caption lozenge.
# Args: index (1-based), source_png, duration_s, caption_y
build_shot () {
  local idx="$1" src="$2" dur="$3" cap_y="$4"
  local frames; frames=$(awk -v d="$dur" 'BEGIN{print int(d*30)}')
  # zoom step per frame to reach 1.04x by the last frame
  local zstep; zstep=$(awk -v f="$frames" 'BEGIN{printf "%.6f", 0.04/f}')
  # caption fade-in 0.3-0.65s, fade-out (dur-0.65) to (dur-0.3)
  local fi1="0.3" fi2="0.65"
  local fo1; fo1=$(awk -v d="$dur" 'BEGIN{print d-0.65}')
  local fo2; fo2=$(awk -v d="$dur" 'BEGIN{print d-0.3}')
  local alpha="if(lt(t,${fi1}),0,if(lt(t,${fi2}),(t-${fi1})/0.35,if(lt(t,${fo1}),1,if(lt(t,${fo2}),1-(t-${fo1})/0.35,0))))"
  local capfile="C\\:/Users/projects/evermama-site/tmp/video/caption_${idx}.txt"

  # In ffmpeg filter syntax: option values wrapped in '...' are literal at level 1
  # (nothing inside is special), so Windows 'C:/...' paths just work when single-quoted.
  #
  # No Ken Burns: a slow push-in on a static iOS screenshot inside a phone frame
  # read as the phone itself moving, which felt wrong. Each shot is now a still
  # image; motion lives only in the xfade transitions between shots.
  local vf="drawtext=fontfile='${FONT}':textfile='${capfile}':fontsize=64:fontcolor=0x3d2e1f:x='(w-text_w)/2':y=${cap_y}:box=1:boxcolor=0xf5ede0@0.92:boxborderw=22:alpha='${alpha}',format=yuv420p"

  "$FF" -y -hide_banner -loglevel error \
    -loop 1 -t "${dur}" -framerate 30 -i "${SHOTS_DIR}/${src}" \
    -vf "$vf" \
    -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p \
    -an "${TMP}/shot_${idx}.mp4"
}

# Build all shots
i=1
for entry in "${SHOTS[@]}"; do
  IFS='|' read -r src dur cap_y <<< "$entry"
  echo "  building shot $i ($src, ${dur}s, caption y=${cap_y})…"
  build_shot "$i" "$src" "$dur" "$cap_y"
  i=$((i+1))
done

# Concatenate with xfade (0.4s cross-dissolve between every pair).
# xfade OVERLAPS clips by `duration`, so timeline_end = sum(clip_durations) - 7 * 0.4.
# Per-shot durations [3.7 × 7, 6.9] = 32.8s; minus 2.8s of overlap = 30.0s exactly.
# xfade offset = timeline end of accumulated stream BEFORE this transition - 0.4
echo "  concatenating with xfades…"
"$FF" -y -hide_banner -loglevel error \
  -i "${TMP}/shot_1.mp4" -i "${TMP}/shot_2.mp4" -i "${TMP}/shot_3.mp4" -i "${TMP}/shot_4.mp4" \
  -i "${TMP}/shot_5.mp4" -i "${TMP}/shot_6.mp4" -i "${TMP}/shot_7.mp4" -i "${TMP}/shot_8.mp4" \
  -f lavfi -t 30.0 -i "anullsrc=channel_layout=stereo:sample_rate=44100" \
  -filter_complex "\
[0:v][1:v]xfade=transition=fade:duration=0.4:offset=3.3[v01];\
[v01][2:v]xfade=transition=fade:duration=0.4:offset=6.6[v02];\
[v02][3:v]xfade=transition=fade:duration=0.4:offset=9.9[v03];\
[v03][4:v]xfade=transition=fade:duration=0.4:offset=13.2[v04];\
[v04][5:v]xfade=transition=fade:duration=0.4:offset=16.5[v05];\
[v05][6:v]xfade=transition=fade:duration=0.4:offset=19.8[v06];\
[v06][7:v]xfade=transition=fade:duration=0.4:offset=23.1[vmid];\
[vmid]fade=t=in:st=0:d=0.6:color=0xf5ede0,fade=t=out:st=29.2:d=0.8:color=0xf5ede0[vout]" \
  -map "[vout]" -map "8:a" \
  -c:v libx264 -preset medium -crf 18 -pix_fmt yuv420p \
  -c:a aac -b:a 96k -shortest \
  "$OUT"

echo "Done. Output: $OUT"
ls -lh "$OUT"
