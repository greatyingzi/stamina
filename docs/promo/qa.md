# Stamina promo — QA & delivery

**Deliverable:** Stamina-promo.mp4 · 18.00 s · 1920×1080 (16:9) · 30 fps · H.264 yuv420p (BT.709, tv range) + AAC stereo 48 kHz 192 kbps · 8.7 MB · +faststart.
**First frame:** poster.png / poster.jpg (also poster-90.png thumbnail). **Last frame:** brand landing with three module cards.
**No click recording:** all motion is designed in the edit as PPT-like transitions between product screens, as requested; the screens are the actual SwiftUI renders of the app (docs/app-preview-v3).

## What is in the cut

| Time | Beat | Transition in / out |
|---|---|---|
| 0.0–2.4 | Brand hook: S mark, Stamina, Keep your Mac going. | in: settle from slight tilt; out: 74° Y rotate + scale 0.64 |
| 2.1–5.7 | Awake: “Screen can sleep. Mac stays awake.” | incoming 72° Y plane; outgoing −86° Y with Z twist and shrink |
| 5.4–9.2 | Charging: “Stop at 85. Resume at 80.” | incoming +82°; outgoing −112° Y + −11° Z (the requested twist/shrink) |
| 9.0–12.8 | Fans: “Auto. Or exactly your RPM.” | incoming from 118°; outgoing +86° Y and Z twist |
| 12.5–16.4 | Settings window: “One app. Three jobs.”; Awake → Charging → Fans tab pages flip in 3D | popover turns out right; window turns in from left; pages flip Y ±72° |
| 16.4–18.0 | Landing: Stamina + three module cards; MIT · No telemetry | hold, slow drift, cards stagger in with soft overshoot |

## Technical checks

- ffprobe: **540 video frames**, **30/1 fps**, 1920×1080, h264, **yuv420p**, color_range tv, color_space bt709; 18.000000 s; AAC 48 kHz stereo, 845 audio frames; decode test clean; no blackdetect hits.
- Audio: synthesized stereo score at 48 kHz; measured integrated loudness **−14.68 LUFS**, true peak **−1.49 dBTP**, LRA 1.8 LU; no clipping; fade-in/out; whooshes and impacts aligned to the transitions.
- Silent-first: on-screen typography carries the story; captions also available as Stamina-promo.srt.
- 90px check: poster-90.png still reads the S mark + “Stamina”; the tagline is secondary at that size (expected).
- First frame is the cover; last frame is a complete end card (not black).
- No third-party images in the video: all screenshots are our own app renders, icon from assets/AppIcon-1024.png; the reference board uses external links only.

## 10-item gate (video + general)

| # | Item | Score | Evidence |
|---|---|---:|---|
| 1 | Reference & identity | 4 | Apple/Linear/Raycast motion references in reference-board.md; Volt & Ink forest stage, S mark, one lime accent; no Caffeine cues |
| 2 | 3s hook / 2s readability | 4 | poster frame is title + tagline; first UI beat arrives at 2.5 s; every beat has one claim left / one UI plane right |
| 3 | Craft / geometry | 4 | real app UI panels as 3D planes; perspective 2400 px; consistent typography and pill language; custom window chrome |
| 4 | Color / type / layout | 4 | only deep forest + off-white + volt; SF Pro / Rounded / mono stack; 8pt grid-derived spacing; AA text contrast inherited from UI |
| 5 | Light / space / depth | 4 | radial forest key, lime glow behind cards, orbit rings, particle field, vignette, contact shadows; background is not a flat gradient |
| 6 | Density / content / scale | 4 | real Awake 1h, Charging 90% holding 85/80, Fans 1200 rpm + 3000 target, settings tabs; real feature claims; no fake data |
| 7 | Motion / system | 4 | one active move per beat; cubic ease-in/out; Z overshoot; 40–100 ms stagger; backface hidden prevents mirrored text; pages flip and release |
| 8 | Finish / packaging | 4 | fixed HUD, end card, 5 stills, poster, contact sheet, SRT, waveform, source scripts; no placeholders/typos |
| 9 | Accessibility / performance | 4 | 1080p30 H.264/AAC web-safe; captions SRT; motion readable silent; 8.7 MB; no 9:16 version yet |
| 10 | Narrative / landing | 4 | hook → Awake → Charging → Fans → one window → Awake/Charged/Cool; clear MIT/no telemetry footer |

**Average 4.0 / 5.0; no item ≤2.** Verdict: publishable promo for v0.2.3. Not 5/5: gaps below.

## 50:50 / critique rounds

- **Reference vs result:** compared against Apple product-film pacing (single claim, dark stage), Linear (ink planes + type), Raycast (focal card/spotlight) and Arc (spatial transitions). We borrowed the large-claim-left / 3D-plane-right composition and slow drift; we avoided macro photography, hard cuts and random glitch. Our version is more literal PPT-like than Apple's camera language.
- **Round 1 (ugly list):** (a) back-facing screens showed mirrored type mid-rotation; (b) settings window showed a pale blank card on entry and a dark blank window on exit; (c) final title overlapped “One app. Three jobs.” during the handoff.
- **Fixes:** backface-visibility hidden on planes; window content dark until its page is live, pages timed to enter/exit within the window fade, Fans tab held through exit; staggered the final in after the window out; final mini cards start earlier with overshoot; charger/fans copy ghost overlap reduced by staggering in/out.
- **Round 2:** 90px poster holds; 1-second contact sheet reads as a single sequence; final handoff is clean; the brief ghost overlap at 5.5/9.0/12.5 s reads as a card-turn, not a layout break. Kept.
- **Known gaps (≤3 + 1):**
  1. Only 16:9, 30 fps; no 9:16 cut or 60 fps master.
  2. Score is synthesized (pad + whoosh/impact + chimes); no voiceover or third-party licensed music.
  3. Product screens are SwiftUI renders (exact states), not a live click capture; screen was locked. This matches the “PPT motion, not click recording” brief.
  4. Brief overlapping copy on transition frames is inherent to the requested rotating-screen style; can be reduced further with longer holds if preferred.

## Artifacts

- `Stamina-promo.mp4` — final cut
- `poster.png` / `poster.jpg` / `poster-90.png` — first frame and thumbnail
- `stills/` — 6 full-resolution keyframes: brand, awake, charging, fans, settings, final
- `contact-sheet.jpg` — 37 frames every 0.5 s
- `Stamina-promo.srt` — transcript
- `soundtrack.wav` + `waveform.png` — audio source and waveform
- `promo.html`, `render.mjs`, `make-audio.mjs` — reproducible source
- `reference-board.md`, `storyboard.md`, `directions.png` — R/S gates
- `frames/` and `preview/` are working directories (not committed)
