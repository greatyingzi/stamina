# Stamina UI redesign — reference board

**Task card:** [App UI · macOS menu-bar utility] · main reference: Stats dials + Raycast ink/accent + Things airy light surfaces · 2-second read: “which module state am I in, and what is the one action here?” · SwiftUI/AppKit, 336×456 popover / 720×560 settings, no third-party assets · 2026-12-27

Reviewed with the visual-quality-bar skill (R → S → H → W → Q). Images are from official product/press pages and are kept locally only as design references.

| # | Reference | Saved image / source | Borrow | Do not borrow |
|---|---|---|---|---|
| 1 | Raycast press kit | [raycast-press.jpg](references/raycast-press.jpg) · https://www.raycast.com/press | deep ink field, one saturated accent, single strong focal card, crisp iconography | dramatic red glow, command-palette density |
| 2 | Stats popups | [stats-popups.png](references/stats-popups.png) · https://github.com/exelban/stats | meter/dial language, real numeric readouts, compact per-module cards, short module titles | rainbow metrics, every detail visible at once |
| 3 | Stats menu bar strip | [stats-menus.png](references/stats-menus.png) | compact monospaced/digit readouts at a glance | overloading the menu bar |
| 4 | AlDente overview | [aldente-overview.webp](references/aldente-overview.webp) · https://apphousekitchen.com/aldente-overview/ | dark slate sidebar grouping, selected pill clarity, status/band control pattern | blue pill overload, dense settings, default dark-gray surfaces |
| 5 | Things | [things.jpg](references/things.jpg) · https://culturedcode.com/things/ | light-mode calm, generous whitespace, single accent, clear type scale | oversized hero/emptiness for a compact utility |
| 6 | Apple Human Interface Guidelines — macOS | https://developer.apple.com/design/human-interface-guidelines/macos | native popover behavior, clear state labels, keyboard/focus accessibility, consistent controls | generic default skin without a point of view |
| 7 | Linear | https://linear.app | typographic discipline, tight hierarchy, neutral-dark contrast | enterprise dashboard density |

## Synthesis

- **Common language:** cool/neutral surface (60%) + a concentrated ink/focal surface (30%) + one accent (≤10%); data is shown as a dial or band, not as a wall of cards; tabs are short, equal-width and fixed.
- **Identity to add:** “instrument-grade calm” — radial dials for battery / fans / session, a custom **S** mark, ink-and-volt (lime) accent. No coffee cup, no caramel/cream, no coffee-shop warmth.
- **Specific failure to kill:** every tab gets its own padding and footer height, so switching tabs moves the footer and the card edges; use one fixed popover frame, one content lane, one footer anchor, and custom settings pages instead of Form's varying insets.
- **Caffeine is the anti-reference:** brown gradients, coffee cup, roasted-bean warmth, cream paper texture, and desktop-widget cosiness.

See [design-spec.md](design-spec.md) for the chosen direction and tokens.
