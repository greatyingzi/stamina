# Stamina promo v2 — storyboard

**Concept:** “Stamina, up close.” The familiar app-launch video: real UI screenshots are the hero, laid on a soft light canvas and moved with the effects people expect — slow push-ins, parallax, 3D tilts, cards sliding in from the back and shrinking out, short captions, a clean upbeat track. No click recording; no giant title stage.

**Spec:** 16.0 s · 1920×1080 (16:9) · 30 fps · H.264 yuv420p BT.709 + AAC stereo 48 kHz · 6.5 MB · first frame is the poster; last frame is a complete three-card end card.
**Audience:** Mac users who know the problem. Read “one tiny app, three jobs” in 2 s; understand awake, charging, fans and one window by 12 s.

## 3 directions (S gate)

| Direction | Composition / motion | Decision |
|---|---|---|
| **A · UI-first Light Table** (chosen) | mist-white canvas; screenshot card is large and tilted slightly; captions left; slow push-in; cards slide/scale/tilt in and out; settings window is a real window with tab page flips. | Marches the ordinary app/website promo the user described. |
| B · Dark Orbital Deck | v1: dark forest stage, giant slogans, full-screen planes turning 80–112°, minor-key pad. | Rejected after feedback: too stagey / “PPT title sequence”; music felt eerie. Kept in git history. |
| C · Kinetic Type | giant “STAMINA” type; UI screenshots as small props. | Rejected: type competes with the UI; not the normal screenshot-led promo. |

## Beat table

| Time | Beat | Screen / subject | On-screen copy | Motion |
|---|---|---|---|---|
| 0.0–1.9 | Brand open | S icon + Stamina on mist canvas | **Stamina** · *Keep your Mac going.* | gentle rise, icon snap-in |
| 1.8–5.35 | Awake | Awake popover (active 1h) | **Screen can sleep. Mac stays awake.** · *Close the lid. The Mac keeps going.* · pills: Display may sleep / Lid closed · still awake | card enters from right at +34° Y, −5° Z, 0.85 scale; slow push-in on hold; exits left with −42° Y, +6° Z, 0.80 scale |
| 5.25–8.45 | Charging | Charging popover (holding 90, limit 85/80) | **Stop at 85. Resume at 80.** · *A charge band that holds itself.* · pills: Firmware-managed / AC only | card enters +45° Y, −7° Z; slow zoom; exits −52° Y, +8° Z, 0.77 scale |
| 8.35–11.42 | Fans | Fans popover (Auto, 3000 target) | **Auto. Or exactly your RPM.** · *Live fan speed. One target for both fans.* · pills: System Auto / Manual 3,000 rpm | enters +38° Y, +5° Z; slow push-in; exits −37° Y, −5° Z, 0.80 scale |
| 11.4–14.15 | One window | Stamina Settings window; Awake → Charging → Fans tab pages flip | **One app. Three jobs.** · *Switch tabs. The frame stays.* · pills: Fixed sidebar / One shared helper | window rotates from −22° Y, +6° X, 0.90 scale, rises 70 px; slow zoom; exits +28° Y with shrink; pages flip Y ±30° |
| 14.15–16.0 | Landing | Stamina + three module cards | **Stamina** · *Keep your Mac going.* · kicker AWAKE · CHARGED · COOL · footer one tiny menu-bar app · MIT · No telemetry | title rises, cards fan in staggered with soft overshoot, hold |

## Motion system

- Stage perspective 2200 px; screen opacity handles beat fade; copy slides 32 px in / 16 px out; the card has its own 3D transform so the UI screenshot is the moving object.
- Enter: 0.65–0.78 s ease-out with 2–6° Z tilt and a slight Y rotation; exit: 0.45–0.56 s ease-in with Y rotation, Z tilt and scale-down to 0.77–0.80. Card lands, then slow 3–5% push-in during the hold.
- Background: light mist gradients, a faint S ghost, ink dots drifting, huge low-contrast orbit rings; camera drifts 6–9 px; never competes with the card.
- Settings pages: 0.3 s horizontal 3D flip inside the window; Awake 11.72–12.80, Charging 12.80–13.38, Fans 13.38–14.15; active tab word highlighted under the window.
- End card: three mini popovers (300×407) tilt in from below, staggered 80 ms; final hold.

## Sound script — clean pop / tech

- 96 BPM · C major → G major → A minor → F major → C major (resolve).
- 8th-note plucked arpeggio with ping-pong stereo echo; soft kick on beats; shaker on offbeats; warm triangle/sine pad; soft bass on beats.
- No low detuned drone, no mysterious minor pad. Short whooshes at 1.52, 4.92, 8.02, 10.88, 13.61; soft impacts at 2.05, 5.35, 8.43, 11.43, 14.20; chimes at 12.06, 12.82, 13.40; soft riser 13.45–14.12.
- 48 kHz stereo; measured −14.67 LUFS, true peak −1.52 dBTP; fade 15.35–16.0.

## Deliverables

Stamina-promo.mp4 · poster.png / poster.jpg / poster-90.png · stills/00–05 · contact-sheet.jpg (every 0.5 s) · Stamina-promo.srt · soundtrack.wav / waveform.png · directions.png · reference-board.md · qa.md · promo.html · render.mjs · make-audio.mjs
