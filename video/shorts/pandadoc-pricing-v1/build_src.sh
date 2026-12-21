# Short S49 (2026-12-21, family P, pricing explainer P1 cut to a Short; no new HeyGen spend: hook and narration reused from the P1 render).
# render.mp4 = P1 render (Type file file_01m5z81tz8ebcb4xtgd187mvc9). Plans/team scenes left out: Starter rose from $19 to $25 (lib/pricing.ts).
ffmpeg -v error -y -i hook-norm.mp4 -t 3.75 -c:v libx264 -crf 18 -c:a aac hook1.mp4
ffmpeg -v error -y -ss 3.75 -i hook-norm.mp4 -t 4.35 -c:v libx264 -crf 18 -c:a aac -af "afade=t=out:st=4.15:d=0.2" hook2.mp4
# stts/s1..s4 = cuts of audio/pandadoc-pricing-v1/{build 9.0+3.6, build 1.9+7.05, limits 0+7.85, verdict 7.5-end}.mp3; words shifted from its words.json
ffmpeg -v error -y -ss 80.5 -i render.mp4 -frames:v 1 editor.png; ffmpeg -v error -y -loop 1 -i editor.png -t 6 -r 30 -c:v libx264 -pix_fmt yuv420p editor_src.mp4
ffmpeg -v error -y -t 3.55 -i ../../host/outro-generic-v2.mp4 -vf "fade=t=out:st=3.3:d=0.25" -af "afade=t=out:st=3.35:d=0.2" -c:v libx264 -crf 18 -c:a aac outro.mp4
python3 make_short.py short.json
D=$(ffprobe -v error -show_entries format=duration -of csv=p=0 pandadoc-short.mp4); ST=$(python3 -c "print($D-3.56)")
ffmpeg -v error -y -i pandadoc-short.mp4 -loop 1 -i endcard.png -filter_complex "[0:v][1:v]overlay=0:0:enable='gte(t,$ST)':shortest=1[v]" -map "[v]" -map 0:a -c:v libx264 -crf 20 -c:a copy -movflags +faststart final.mp4
