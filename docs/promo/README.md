# Stamina promo v2 — UI-first (16 s)

The ordinary app-launch promo: real UI screenshots on a soft light canvas, moved with the usual effects — slow push-ins, parallax, 3D card tilts, slide-in/scale-down exits, short captions, page flips inside the Settings window. No click recording. Replaces the first dark-stage 18 s cut after feedback (“音乐诡异 / 效果不是那种普通 APP/网站宣传片”).

## Deliverables

- **Stamina-promo.mp4** — 16.00 s · 1920×1080 · 30 fps · H.264 yuv420p BT.709 + AAC stereo 48 kHz · 6.9 MB
- **poster.png** — first frame / cover; **poster-90.png** — thumbnail check
- **stills/** — 00-brand, 01-awake, 02-charging, 03-fans, 04-settings, 05-final
- **contact-sheet.jpg** — every 0.5 s
- **Stamina-promo.srt** — on-screen copy transcript
- **soundtrack.wav** — clean C–G–Am–F–C / 96 BPM synth score; **waveform.png**
- **directions.png** — S-gate direction board (A UI-first Light Table chosen)
- **reference-board.md** — Linear / Notion / Apple / Things etc. (external links)
- **storyboard.md** — beat table, motion, sound script
- **qa.md** — checks, scores, gaps
- **promo.html** — deterministic timeline (window.setTime(t))
- **render.mjs** — headless Chrome + CDP frame renderer
- **make-audio.mjs** — Node synth
- **directions.html** — direction board source

## Reproduce

~~~sh
cd docs/promo
/opt/homebrew/bin/node make-audio.mjs
# preview / animatic frames at chosen times
/opt/homebrew/bin/node render.mjs --mode preview --outdir preview
# full sequence (480 frames at 30 fps for 16 s)
/opt/homebrew/bin/node render.mjs --mode full --fps 30 --duration 16 --outdir frames
ffmpeg -y -framerate 30 -i frames/frame_%05d.jpg -i soundtrack.wav \
  -vf "scale=in_range=full:out_range=limited,format=yuv420p" \
  -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -color_range tv \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart \
  -c:a aac -b:a 192k -ar 48000 -ac 2 -shortest -t 16 Stamina-promo.mp4
~~~

Requires macOS Chrome at /Applications/Google Chrome.app, Node with global WebSocket, ffmpeg/ffprobe; ImageMagick for stills/contact sheet. No npm install needed.

## Timeline

| Time | Beat |
|---|---|
| 0.0–1.9 | Brand open on light mist canvas |
| 1.8–5.35 | Awake — large popover card tilts in, slow push-in, shrinks out |
| 5.25–8.45 | Charging — card rotates in from back, slow zoom, twist/shrink out |
| 8.35–11.42 | Fans — card enters from back-left, slow push-in, slides out |
| 11.4–14.15 | Settings window — Awake → Charging → Fans tab pages flip inside |
| 14.15–16.0 | Landing — Stamina + three module cards |

All screens are our own v0.2.17 renders in ../app-preview-v3; icon is ../../assets/AppIcon-1024.png. Reference board uses external links.
