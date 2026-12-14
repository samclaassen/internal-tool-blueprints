# Inputs for make_short.py (2026-12-14, family D, remix of Hall of Fame S1). Screens from public/builds/document-requests.
# reqs/page/client: composites of test-requests, test-request-page, test-client-view (composites.py); verdict: card drawn by composites.py
python3 composites.py; for n in reqs page client verdict; do ffmpeg -v error -y -loop 1 -i $n.png -t 12 -r 30 -vf "pad=ceil(iw/2)*2:ceil(ih/2)*2" -c:v libx264 -pix_fmt yuv420p ${n}_src.mp4; done
ffmpeg -v error -y -t 3.55 -i outro-generic-v2.mp4 -vf "fade=t=out:st=3.3:d=0.25" -af "afade=t=out:st=3.35:d=0.2" -c:v libx264 -crf 18 -c:a aac outro.mp4
python3 make_short.py short.json
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 document-requests-short.mp4); ST=$(python3 -c "print($D-3.56)")
ffmpeg -v error -y -i document-requests-short.mp4 -loop 1 -i endcard.png -filter_complex "[0:v][1:v]overlay=0:0:enable='gte(t,$ST)':shortest=1[v]" -map "[v]" -map 0:a -c:v libx264 -crf 20 -c:a copy -movflags +faststart final.mp4
