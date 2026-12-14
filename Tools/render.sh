#!/bin/bash
set -euo pipefail
mkdir -p build Resources
g++ -O3 -ffast-math -march=native Tools/cinema.cpp -o build/cinema
for scene in DayTakeoff DayLanding Takeoff Landing; do
  index=0
  if [[ $scene == *Landing ]]; then index=1; fi
  if [[ $scene == Day* ]]; then index=$((index+2)); fi
  build/cinema "$index" | ffmpeg -hide_banner -loglevel error -stats -y -f rawvideo -s 2160x3840 -pix_fmt rgb24 -r 120 -i - -c:v libx264 -preset veryfast -threads 3 -crf 20 -pix_fmt yuv420p -movflags +faststart "Resources/$scene.mp4"
  ffmpeg -loglevel error -y -threads 2 -i "Resources/$scene.mp4" -vf 'fps=60,scale=1080:1920' -c:v libx264 -preset veryfast -crf 20 -movflags +faststart "Resources/$scene-HD.mp4"
done
