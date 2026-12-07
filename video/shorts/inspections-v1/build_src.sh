# Inputs for make_short.py (2026-12-07, family G, remix of Hall of Fame S6). Screens from public/builds/inspections.
# today/fix_src.mp4: composites of test-today.webp, verdict_src.mp4: composite of test-sites.webp (composites.py); gap_src.mp4: test-phone-inspection.webp
# outro.mp4: first sentence of video/host/outro-generic-v2.mp4 (0-3.55 s, 0.25 s fade); final.mp4: endcard.png over the last 3.56 s
for p in "phone-inspection gap"; do set -- $p; ffmpeg -v error -y -i test-$1.webp $2.png && ffmpeg -v error -y -loop 1 -i $2.png -t 12 -r 30 -c:v libx264 -pix_fmt yuv420p ${2}_src.mp4; done
python3 composites.py; for n in today fix verdict; do ffmpeg -v error -y -loop 1 -i $n.png -t 12 -r 30 -vf "pad=ceil(iw/2)*2:ceil(ih/2)*2" -c:v libx264 -pix_fmt yuv420p ${n}_src.mp4; done
ffmpeg -v error -y -t 3.55 -i outro-generic-v2.mp4 -vf "fade=t=out:st=3.3:d=0.25" -af "afade=t=out:st=3.35:d=0.2" -c:v libx264 -crf 18 -c:a aac outro.mp4
python3 make_short.py short.json
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 inspections-short.mp4); ST=$(python3 -c "print($D-3.56)")
ffmpeg -v error -y -i inspections-short.mp4 -loop 1 -i endcard.png -filter_complex "[0:v][1:v]overlay=0:0:enable='gte(t,$ST)':shortest=1[v]" -map "[v]" -map 0:a -c:v libx264 -crf 20 -c:a copy -movflags +faststart final.mp4
