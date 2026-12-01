# Inputs for make_short.py (2026-12-01, family D, second-round Short for approval-workflow; remix of Hall of Fame S2).
# YouTube: https://youtube.com/shorts/sXYAONjBc9s (S41), scheduled 2026-12-01 13:00 America/Los_Angeles.
# Hook: heygen.py clip (Avatar V, digital twin), 4.92 s, $0.49. Narration: heygen.py tts --model heygen-voice-1-turbo (free Turbo quota used up).
# form_comp.png: title, amount and the "This will go to" chain preview cut from public/builds/approval-workflow/form.webp and stacked (chain line wrapped) so it reads on a phone.
# detail_src.mp4 / rules_src.mp4: detail.webp and rules.webp (1600x1075) as 12 s stills; untested.png: NOT TESTED card from content/blueprints/approval-workflow.md section 17.
# outro.mp4: first sentence of video/host/outro-generic-v2.mp4 (0-3.55 s, 0.25 s fade); endcard.png from capacity-planner-v1.
for n in form detail rules; do ffmpeg -v error -y -i $n.webp $n.png; done
ffmpeg -v error -y -loop 1 -i form_comp.png -t 12 -r 30 -c:v libx264 -pix_fmt yuv420p form_src.mp4
for n in detail rules; do ffmpeg -v error -y -loop 1 -i $n.png -t 12 -r 30 -c:v libx264 -pix_fmt yuv420p ${n}_src.mp4; done
ffmpeg -v error -y -loop 1 -i untested.png -t 12 -r 30 -c:v libx264 -pix_fmt yuv420p untested_src.mp4
ffmpeg -v error -y -t 3.55 -i outro-generic-v2.mp4 -vf "fade=t=out:st=3.3:d=0.25" -af "afade=t=out:st=3.35:d=0.2" -c:v libx264 -crf 18 -c:a aac outro.mp4
python3 make_short.py short.json
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 kissflow-short.mp4); ST=$(python3 -c "print($D-3.56)")
ffmpeg -v error -y -i kissflow-short.mp4 -loop 1 -i endcard.png -filter_complex "[0:v][1:v]overlay=0:0:enable='gte(t,$ST)':shortest=1[v]" -map "[v]" -map 0:a -c:v libx264 -crf 20 -c:a copy -movflags +faststart final.mp4
