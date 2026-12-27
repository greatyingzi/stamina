# Stamina promo — reference board

**Task card:** 18s · 1920×1080 · 30fps · silent-first promo motion piece · main reference: Apple product film pacing + 3D UI planes · 2-second read: Stamina is one tiny menu-bar app for awake, charging and fans · tools: HTML/CSS 3D + Chrome frame render + ffmpeg + synthesized soundtrack.

Reviewed with the visual-quality-bar skill: Full lane, video reference+animatic → hero beats → full render → QA.

| # | Reference (external link) | Borrow | Do not borrow |
|---|---|---|---|
| 1 | Apple MacBook Pro product film — https://www.apple.com/macbook-pro/ | one big claim per beat, slow camera, dark stage, product as hero, clean end card | long feature lists, generic stock music, hard cuts |
| 2 | Apple AirPods Pro film — https://www.apple.com/airpods-pro/ | macro-to-UI rhythm, confidence, simple transitions between close-up and UI | white-on-white emptiness, overlong product reveal |
| 3 | Linear product film — https://linear.app/ | ink surface + one accent, typographic confidence, UI panels as architectural planes | feature-grid density, dark-on-dark illegibility |
| 4 | Raycast — https://www.raycast.com/ | spotlight energy, one focal card, strong start/end, button-like transitions | red glow, command-palette clutter |
| 5 | Arc browser — https://arc.net/ | playful spatial transitions and planes in 3D, strong color identity | random glitch/whip, overload of motion at once |
| 6 | Things 3 — https://culturedcode.com/things/ | calm light UI, clear type ladder, whitespace as a design material | slow empty openings, generic floating cards |
| 7 | Arc launch breakdown — https://launchscene.app/brands/browser-company/arc | transition causality: one plane becomes the next thing | copying their actual graphics |
| 8 | Stats menu bar telemetry — https://github.com/exelban/stats | dials + real numbers + compact utility material | rainbow metrics, screen full of equal cards |

## Synthesis

- **Main visual code:** Volt & Ink stage — deep forest, off-white typography, one volt-lime accent; product UI (our own renders) is the brightest, most saturated thing on screen.
- **Motion code:** each beat has one active move: a card turns out of the plane while the next one turns in; copy slides/fades with 40–80 ms stagger. A slow camera drift keeps hold frames alive; no constant float.
- **PPT-like transitions (explicitly requested):** outgoing screen rotates around Y with a scale-down and slight Z twist; incoming screen starts on the opposite side and resolves with a soft overshoot. Settings adds 3D page flips between Awake/Charging/Fans tabs.
- **Avoid:** coffee imagery, caramel palette, generic neon sky, random glitch, floating cards without weight, full-screen transitions with unreadable text, logo-only cold open, dead black end.
