# Stamina promo — storyboard + animatic plan

**Concept:** “Three quiet jobs. One tiny app.” A dark instrument-grade stage where the Stamina popover acts like a physical instrument panel: cards turn in space, the window opens, and the final frame lands on the brand promise.

**Spec:** 18.0 s · 1920×1080 (16:9) · 30 fps · H.264 yuv420p + AAC stereo 48 kHz · 16:9 master only; first frame is the poster; end frame is a clean brand card.
**Audience:** Mac power users who already know the problem (“my Mac sleeps / charges to 100 / fans roar”); read the product in 2 s and the feature loop in 10 s.
**No click recording:** the product screens are static real app renders; all motion is designed in the edit as PPT-like transitions, not captured pointer input.

## 3 directions (S gate)

| Direction | Composition / motion | Why not chosen |
|---|---|---|
| **A · Orbital Deck** (chosen) | dark forest stage; one typographic claim at left, one UI screen as a 3D plane at right; each screen rotates/twists out and the next turns in; final three cards line up. | — |
| B · Light Table | bright mist canvas; sheets slide and stack like paper; smoother, calmer transitions. | Too calm for a 18s hook; UI contrast less punchy than Volt & Ink. |
| C · Kinetic Type | giant typography fills the frame; tiny UI screens fly around the words. | Type competes with the UI; feature readability drops; too much like a font specimen. |

## Beat table (24 beats collapsed to 6 beats)

| Time | Beat | Screen / subject | Copy (on screen) | Transition out | Emotion |
|---|---|---|---|---|---|
| 0.0–2.2 | Hook / brand | Stamina S icon + title on the forest stage | **Stamina** · *Keep your Mac going.* | full screen rotates left, scales 0.65 | 4 / 5 |
| 2.2–5.8 | Awake | Awake popover (active 1h) | **Screen can sleep. Mac stays awake.** · *Close the lid. The Mac keeps going.* · pills: Display may sleep / Lid closed · still awake | screen rotates −80° in Y, Z tilt, shrink; next enters from the opposite side | 5 |
| 5.2–9.2 | Charging | Charging popover (holding 90, limit 85/80) | **Stop at 85. Resume at 80.** · *A charge band that holds itself.* · pills: Firmware-managed / AC only | counter-rotating twist (Y + Z), scale down to 0.5; next enters at +110° and resolves | 5 |
| 8.8–12.8 | Fans | Fans popover (Auto, 3,000 target) | **Auto. Or exactly your RPM.** · *Live fan speed. One target for both fans.* · pills: System Auto / Manual 3,000 rpm | plane exits right while the settings window rotates in from the left | 4 |
| 12.5–16.4 | One window | Stamina Settings window; tab pages Awake → Charging → Fans flip like 3D pages | **One app. Three jobs.** · *Switch tabs. The frame stays.* · pills: Fixed sidebar / One shared helper | window rotates right/shrinks; the three cards reappear for the end card | 5 |
| 16.4–18.0 | Landing | Stamina S + three mini cards | **Stamina** · *Keep your Mac going.* · *Awake. Charged. Cool.* · footer: One tiny menu-bar app · MIT · No telemetry | hold, slow zoom, fade to final frame | 5 |

## Motion / physics

- Perspective 2400 px; transforms driven by JS per frame from a single time input, so every frame is deterministic and the edit is not tied to screen recording.
- Enter: cubic ease-out with a small Z overshoot (2–5°); exit: cubic ease-in with Y rotation (−80/−105°), Z twist and scale-down (0.5–0.65). 0.55–0.85 s per portal; the copy fades/slides 40–80 ms behind the card.
- Hold frames: slow 4–8 px camera drift + 1–2° card breathing; background glow and particle drift are slower than the UI.
- Settings tab flip: 0.28 s per page, incoming page +70° → 0°, outgoing −70°, with top-cropped window viewport.

## Sound script (synth, no voiceover)

- 0–18 s: D-minor → B-flat → F → G-minor → D-major pad progression, low sub drone, airy filtered noise.
- Whooshes at 1.62, 4.95, 8.25, 11.78, 15.62; impacts at 2.42, 5.92, 9.20, 12.73, 16.50; soft chimes at 13.78 and 14.66.
- Riser 15.25–16.45 into the final landing; final pad resolves at 16.3; fade 17.4–18.0.
- Stereo 48 kHz, target integrated loudness around −16 to −14 LUFS, true peak ≤ −1 dBFS; no clipping.

## Deliverables

- `Stamina-promo.mp4` (18.0 s, 1920×1080, 30 fps, H.264/AAC)
- `poster.png` (first frame / cover)
- `contact-sheet.png` (one frame per beat + transitions at 0.5 s)
- `Stamina-promo.srt` (accessibility transcript of on-screen copy)
- `soundtrack.wav` / final AAC in MP4
- `directions.png` (3-direction sketch), `qa.md`, `README.md`, `promo.html` + `render.mjs` + `make-audio.mjs`
