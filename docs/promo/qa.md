# Stamina promo v2 — QA & delivery

**Deliverable:** Stamina-promo.mp4 · 16.00 s · 480 frames · 30 fps · 1920×1080 (16:9) · H.264 yuv420p (BT.709, tv range) + AAC stereo 48 kHz 192 kbps · 6.9 MB · +faststart.
**First frame:** poster.png (brand open). **Last frame:** three-card brand end card.
**Brief:** the familiar app/website promo made from ordinary UI screenshots — gentle push-ins, parallax, 3D card tilt, slide/scale transitions, small captions — with a clean soundtrack. Not a click recording.

## What changed from v1 (after feedback)

- **“音乐挺诡异” → clean pop/tech score.** v1 was a minor-key pad with a detuned low drone and long sweeps. v2 is C–G–Am–F–C at 96 BPM: plucked 8th-note arpeggio, soft kick, light shaker, warm pad/bass, short whoosh/impact/chime accents. No drone, no mysterious minor pad.
- **“这个效果…” → UI-first Light Table.** v1 was a dark stage with giant display slogans, full-screen 80–112° plane rotations and long ghosting. v2 uses a mist-white canvas, the real app screenshot as the biggest/cleanest object, short captions on the left, and the standard promo motion kit: slow push-in, parallax, card tilt, slide-in/scale-down exit, page flips inside the Settings window.
- **v1 full-screen spin/mirror removed.** Screens do not rotate 80–112°; only the card tilts ±30–45° and scales on entry/exit. Backface hidden; transitions staggered so copy does not double-expose for long.
- **Settings page blank fixed:** first tab page starts 11.72 s while the window enters 11.40–12.05; window is never an empty white frame. Fans tab stays on screen through the window exit.

## Cut

| Time | Beat | Caption | Motion |
|---|---|---|---|
| 0.0–1.9 | Brand | Stamina · Keep your Mac going. | gentle rise / icon snap |
| 1.8–5.35 | Awake | Screen can sleep. Mac stays awake. | card tilts in from right, slow push-in, tilts/shrinks out left |
| 5.25–8.45 | Charging | Stop at 85. Resume at 80. | card enters from the back-right, slow zoom, twist/shrink out |
| 8.35–11.42 | Fans | Auto. Or exactly your RPM. | card enters from the back-left, slow push-in, slide out |
| 11.4–14.15 | Settings window | One app. Three jobs. + Switch tabs. The frame stays. | window rotates up and zooms in; Awake → Charging → Fans pages flip Y ±30° |
| 14.15–16.0 | Landing | Stamina · Awake. Charged. Cool. · MIT · No telemetry | cards fan in, hold |

## Technical checks

- ffprobe: **480 video frames**, **30/1 fps**, 1920×1080, h264, **yuv420p**, color_range tv, color_space bt709; 16.000000 s; AAC 48 kHz stereo, 751 frames; bitrate ~3.4 Mbps; decode clean.
- Audio: measured **−14.67 LUFS**, true peak **−1.52 dBTP**, LRA 1.2 LU; no clipping; clean fade-in/out.
- blackdetect: no hits > 0.1 s; first frame is the poster; last frame is a complete end card.
- 90px poster: S mark + “Stamina” readable; tagline/eyebrow are secondary at that size.
- All screenshots are our own v0.2.16 SwiftUI renders (docs/app-preview-v3); icon is assets/AppIcon-1024.png; no third-party images in the cut. Reference board uses external links.

## 10-item gate (video + general)

| # | Item | Score | Evidence |
|---|---|---:|---|
| 1 | Reference & identity | 4 | Linear/Notion/Apple/Things UI-first references; Volt & Ink on a light canvas; one lime accent; no coffee cues |
| 2 | 3s hook / 2s readability | 4 | brand frame instantly reads Stamina + tagline; first UI beat at 2.0 s; every feature beat = screenshot + one claim |
| 3 | Craft / geometry | 4 | real popover and Settings renders at 2×, custom light window chrome, round cards, soft shadows; consistent pills and type |
| 4 | Color / type / layout | 4 | mist white / forest ink / volt lime; SF Pro Display + Rounded + mono; 8pt spacing; captions max two lines |
| 5 | Light / space / depth | 4 | soft lime key, blur blobs, faint orbit rings, ghost S, particle drift, card contact shadows, vignette; not a flat gradient |
| 6 | Density / content / scale | 4 | real Awake 1h, Charging 90% holding 85/80, Fans 1200 rpm + 3000 target, Settings tabs; no lorem; UI is the hero |
| 7 | Motion / system | 4 | ease-out entry / ease-in exit, slight Z tilt, scale-down exit, 3–5% push-in, staggered copy/cards, page flip; no click recording |
| 8 | Finish / packaging | 4 | fixed HUD, clean end card, 6 stills, poster, contact sheet, SRT, waveform; no placeholders / typos / black frames |
| 9 | Accessibility / performance | 4 | 1080p30 H.264/AAC web-safe, 6.9 MB, captions SRT, readable silent; no 9:16 or 60 fps master |
| 10 | Narrative / landing | 4 | hook → Awake → Charging → Fans → one window → Awake. Charged. Cool.; clear MIT/no telemetry footer |

**Average 4.0 / 5.0; no item ≤2.** Verdict: publishable v2 for v0.2.16. Not 5/5: gaps below.

## 50:50 / critique rounds

- **Reference vs result:** Linear/Notion/Apple/Things family — soft canvas + large product screenshot + short captions + slow camera; ours is lighter and calmer than Arc/Raycast, less “stage” than Apple hardware films. Compared with v1, the screenshot is now the hero, text is secondary, and no giant display type.
- **Round 1 (v1 feedback):** ① soundtrack read as eerie (minor pad, detuned drone, long sweeps); ② dark stage + giant slogan + full-screen rotation read as a title sequence, not an ordinary app promo; ③ copy ghosting during full-screen transitions.
- **Round 2 (v2 fixes):** light UI-first stage; screenshot dominant; short captions; card-only tilt/slide/scale; shorter staggered transitions; clean major-key 96 BPM score; settings pages started inside the window so no blank frame.
- **Round 3:** full-resolution stills and contact sheet read as one normal app promo; no black frames; final handoff clean. Kept.
- **Known gaps (≤3 + 1):**
  1. Only 16:9, 30 fps; no 9:16 cut or 60 fps master.
  2. Score is synthesized (plucked arpeggio + kick/shaker + pad); no voiceover or licensed music.
  3. UI screens are exact SwiftUI renders, not a live click capture (screen was locked) — matches the “screenshot motion, not click recording” brief.
  4. One mid-flip frame in Settings (around 12.6 s) shows both tab pages; it is the 0.3 s horizontal flip, not a layout glitch.

## Artifacts

- Stamina-promo.mp4 — final cut
- poster.png / poster.jpg / poster-90.png — cover + thumb
- stills/ — 00-brand, 01-awake, 02-charging, 03-fans, 04-settings, 05-final
- contact-sheet.jpg — every 0.5 s
- Stamina-promo.srt — transcript
- soundtrack.wav + waveform.png — audio source/levels
- promo.html, render.mjs, make-audio.mjs — reproducible source
- reference-board.md, storyboard.md, directions.png — R/S gates
- frames/ and preview/ are working directories (not committed)
