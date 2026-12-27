# Stamina promo (18 s)

A 16:9 motion-graphics promo for Stamina v0.2.3: **Awake → Charging → Fans → one Settings window → brand landing**. The transitions are designed like PPT slides in 3D (planes rotate/twist/scale out, the next plane resolves in), not a screen recording of pointer clicks.

## Deliverables

- **Stamina-promo.mp4** — 18.00 s · 1920×1080 · 30 fps · H.264 yuv420p BT.709 + AAC stereo 48 kHz · 8.7 MB
- **poster.png** — first frame / cover; **poster-90.png** — thumbnail check
- **stills/** — 00-brand, 01-awake, 02-charging, 03-fans, 04-settings, 05-final
- **contact-sheet.jpg** — frame every 0.5 s
- **Stamina-promo.srt** — on-screen copy transcript
- **soundtrack.wav** — synthesized stereo score (48 kHz); **waveform.png**
- **directions.png** — S-gate 3-direction board (A Orbital Deck chosen)
- **reference-board.md** — external-link reference board
- **storyboard.md** — beat table and transition design
- **qa.md** — technical checks, 10-item scores, gaps
- **promo.html** — timeline/HTML source (deterministic `window.setTime(t)`)
- **render.mjs** — headless Chrome + CDP frame renderer
- **make-audio.mjs** — Node synth for the soundtrack
- **directions.html** — source for the direction board

## Reproduce

~~~sh
cd docs/promo
/opt/homebrew/bin/node make-audio.mjs                 # writes soundtrack.wav
# preview / animatic frames at chosen times
/opt/homebrew/bin/node render.mjs --mode preview --outdir preview
# full frame sequence (540 frames)
/opt/homebrew/bin/node render.mjs --mode full --fps 30 --duration 18 --outdir frames
ffmpeg -y -framerate 30 -i frames/frame_%05d.jpg -i soundtrack.wav \
  -vf "scale=in_range=full:out_range=limited,format=yuv420p" \
  -c:v libx264 -preset slow -crf 17 -pix_fmt yuv420p -color_range tv \
  -colorspace bt709 -color_primaries bt709 -color_trc bt709 -movflags +faststart \
  -c:a aac -b:a 192k -ar 48000 -ac 2 -shortest -t 18 Stamina-promo.mp4
~~~

Requires: macOS Chrome at /Applications/Google Chrome.app, Node with global WebSocket (v22+), and ffmpeg/ffprobe. ImageMagick is only used for the contact sheet/stills. No npm install is needed.

## Timeline (top level)

| Time | Beat |
|---|---|
| 0.0–2.4 | Brand hook |
| 2.1–5.7 | Awake (plane turns in from right) |
| 5.4–9.2 | Charging (counter-rotating twist/shrink) |
| 9.0–12.8 | Fans (twist out; next plane enters from left) |
| 12.5–16.4 | Settings window; Awake → Charging → Fans pages flip in 3D |
| 16.4–18.0 | Landing: Stamina + three module cards |

All screens are our own renders in ../app-preview-v3 (version 0.2.3); the app icon is ../../assets/AppIcon-1024.png. The reference board uses external links only.
