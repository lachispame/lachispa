# Style Guide — LaChispa

LaChispa ships a **token-driven** design system with **four themes**, all
selectable from Settings → Theme (`ThemeProvider`, `AppTheme` enum):

| Theme     | Identity                                  | State        |
| --------- | ----------------------------------------- | ------------ |
| LaChispa  | Cypherpunk · electric blue · sparks       | Implemented (default) |
| Light     | Quiet trust · minimal fintech             | Implemented  |
| Dark      | Sovereign tool · terminal-elegant         | Implemented  |
| Pizza Day | Bitcoin Pizza Day celebration · tomato & cheese | Implemented  |

`accentSolid` (`#4C63F7`, the **Chispa blue**) is shared by LaChispa, Light and
Dark to preserve brand identity. Those themes vary in backgrounds, surfaces,
text, and the behavior of the Spark/glass system — never in the primary
accent. **Pizza Day is the one deliberate exception**: a celebration theme
whose accent is tomato (`#BB3E00`).

Tokens live in `lib/theme/app_tokens.dart` (the `AppTokens` extension) and are
applied to a theme through `lib/theme/themes.dart`. This document is the
human-readable spec; the code is the source of truth.

---

## Typography

**Font family:** `Manrope` (variable, bundled at `assets/fonts/Manrope-Variable.ttf`).
The same family is used across all three themes.

| Role          | Size | Weight        | Notes                                  |
| ------------- | ---- | ------------- | -------------------------------------- |
| Display title | 48px | Bold (700)    | Hero balances, splash                  |
| Screen header | 22px | Bold (700)    | `AppHeader`; single line (§ Text length) |
| Subtitle      | 18px | Medium (500)  | Sub-headers, list group titles         |
| Body          | 16px | Medium (500)  | Default copy                           |
| Body small    | 14px | Regular (400) | Secondary copy, captions               |
| Numeric       | —    | Medium (500)  | Balances; prefer tabular figures       |
| Button        | 16px | SemiBold (600)| All CTAs                               |

Numeric balances should use Manrope Medium with `FontFeature.tabularFigures()`
so digits don't wobble during animation. Bitcoin convention: leading zeros and
non-significant digits render at `textTertiary`; significant digits at
`textPrimary`.

---

## Token Reference

The 21 tokens defined in `AppTokens`. Use these names — never hard-code colors.

| Token                | LaChispa                     | Light                    | Dark                     | Pizza Day                |
| -------------------- | ---------------------------- | ------------------------ | ------------------------ | ------------------------ |
| `scaffoldBase`       | `#0F1419`                    | `#F7F7F5`                | `#0B0B0C`                | `#FFF0A0`                |
| `backgroundGradient` | `#0F1419 → #1A1D47 → #2D3FE7` (diagonal) | solid `#F7F7F5` | solid `#0B0B0C`     | solid `#FFF0A0`          |
| `surface`            | `#FFFFFF` @ 5% (glass)       | `#FFFFFF`                | `#141416`                | `#FFF1D7`                |
| `dialogBackground`   | `#1A1D47`                    | `#FFFFFF`                | `#1C1C1F`                | `#FFF1D7`                |
| `inputFill`          | `#FFFFFF` @ 5%               | `#EFEFEB`                | `#1C1C1F`                | `#F5DFB8`                |
| `outline`            | `#FFFFFF` @ 10%              | `#CECEC7`                | `#2A2A2E`                | `#D98A1C`                |
| `outlineStrong`      | `#FFFFFF` @ 18%              | `#A8A8A0`                | `#3A3A3E`                | `#BB3E00`                |
| `textPrimary`        | `#FFFFFF`                    | `#0D0D0D`                | `#F5F5F5`                | `#2A1500`                |
| `textSecondary`      | `#FFFFFF` @ 55%              | `#595959`                | `#9A9A9A`                | `#7A3500`                |
| `textTertiary`       | `#FFFFFF` @ 45%              | `#737373`                | `#6B6B6E`                | `#AA5500`                |
| `textAccent`         | `#6B7FFF`                    | `#3B4FE0`                | `#7E92FF`                | `#BB3E00`                |
| `accentSolid`        | `#4C63F7`                    | `#4C63F7`                | `#4C63F7`                | `#BB3E00`                |
| `accentBright`       | `#5B73FF`                    | `#6B7FFF`                | `#7E92FF`                | `#3F6A1E`                |
| `accentForeground`   | `#FFFFFF`                    | `#FFFFFF`                | `#FFFFFF`                | `#FFF1D7`                |
| `accentGradient`     | `#2D3FE7 → #4C63F7`          | solid `#4C63F7`          | `#2D3FE7 → #5B73FF`      | `#9A2F00 → #BB3E00`      |
| `statusHealthy`      | `#4ADE80`                    | `#10B981`                | `#3BD671`                | `#3F6A1E`                |
| `statusUnhealthy`    | `#EF4444`                    | `#DC2626`                | `#FF5C5C`                | `#8B0000`                |
| `statusWarning`      | `#FFA726`                    | `#D97706`                | `#FFB454`                | `#A84B07`                |
| `statusWarningSoft`  | `#FFCC80`                    | `#FED7AA`                | `#7A5A2E`                | `#FFDDA0`                |
| `statusChecking`     | `#FFFFFF` @ 25%              | `#0D0D0D` @ 20%          | `#FFFFFF` @ 20%          | `#D98A1C` @ 20%          |
| `ctaShadow`          | `#000000` @ 35%              | `#0D0D0D` @ 8%           | `#000000` @ 60%          | `#000000` @ 20%          |

Status colors should be tuned per theme so that contrast against `surface`
stays ≥ 4.5:1 for text and ≥ 3:1 for non-text UI. Hue stays semantically
constant (green=ok, red=fail, orange=warn). Since #193, text and status colors
in Light and Pizza Day meet 4.5:1 on their surfaces, but borders still fall
short of 3:1: Light `outline` 1.58:1 and `outlineStrong` 2.39:1 on white,
Pizza Day `outline` 2.47:1 on cream. Text fields are told apart mainly by
`inputFill` (`#EFEFEB` on white, `#F5DFB8` on cream). Pizza Day's
`statusWarning` (`#A84B07`) is also very close to its tomato accent.

---

## Themes

### LaChispa (Original) — “electric · cypherpunk · sovereign”

**Identity:** energy, underground, unmistakable. The visual fingerprint of
the brand. Glassmorphism over a deep gradient, ambient sparks, blue glow.

- Background is the 3-stop diagonal gradient `#0F1419 → #1A1D47 → #2D3FE7`.
- Surfaces are **glass**: `Colors.white.withValues(alpha: 0.08)` over the
  gradient, with a 1px white-@-10% border and a black-@-10% drop shadow.
- The **Spark particle system** is on (see § Spark System).
- CTAs use `accentGradient` with a Chispa-blue glow shadow.
- Border radius: **16px** everywhere (12px on small icon buttons).

### Light — “quiet trust”

**Identity:** clean, calm, unmistakably *not a bank*. Minimalism that doesn't
intimidate. White space does the heavy lifting.

- Background is **flat** `#F7F7F5` — no gradient.
- Surfaces are **opaque** `#FFFFFF` with a 1px `outline` border. No glass.
- Shadows: barely visible (`ctaShadow` @ 8%), only on elevated CTAs.
- Target: Spark system **disabled** in Light (white-on-white sparks are
  noise, not signal), reintroduced only as a brief one-shot during success
  states. Not implemented yet: see § Spark System → Per-theme behavior.
- CTAs are solid `accentSolid` with white text. No glow.
- Border radius: **16px** (consistent with LaChispa).

### Dark — “sovereign tool”

**Identity:** serious instrument, terminal-elegant. Not a generic dark mode —
a deliberate flat-layered system with high typographic contrast.

- Background is **flat** `#0B0B0C` — no gradient. Layering is achieved with
  surface elevation (`surface` < `dialogBackground` < CTA), not shadows.
- Surfaces are opaque (`#141416`, `#1C1C1F`) with a visible 1px `outline`
  (`#2A2A2E`).
- Target: Spark system **muted** (half the spawn rate of LaChispa, 50%
  opacity, `accentBright`), off by default and opt-in via settings. Not
  implemented yet: see § Spark System → Per-theme behavior.
- CTAs use `accentGradient` (`#2D3FE7 → #5B73FF`) like every
  `AppPrimaryButton`.
- Border radius: **16px**.

### Pizza Day — “tomato · cheese · celebration”

**Identity:** a playful celebration theme for Bitcoin Pizza Day (Laszlo's
10,000 BTC pizzas). It is the only theme that replaces the Chispa blue.

- Background is **flat** cheese yellow `#FFF0A0`; surfaces and dialogs are
  opaque cream `#FFF1D7`, inputs toasted cream `#F5DFB8`, with a deep
  cheese-gold `outline` (`#D98A1C`).
- Accent is tomato: `accentSolid` `#BB3E00`, CTAs use the
  `#9A2F00 → #BB3E00` gradient with a cream label (`#FFF1D7`).
- Success green is a dark basil (`#3F6A1E`), so `AppSnackBar.showSuccess`
  switches to white text here; every other theme keeps dark text on its light
  green.
- Payment celebrations use **pizza particles instead of sparks**
  (`isPizzaDayTheme` in `lib/widgets/payment_celebration.dart`, used by
  `payment_received_screen.dart` and `payment_result_screen.dart`, and the
  deposit effect in `lib/screens/6home_screen.dart`).
- Home also branches on Pizza Day for decoration: the balance uses
  `accentSolid` instead of `textPrimary`, and a dough painter plus pizza
  emoji background sit behind the content (`lib/screens/6home_screen.dart`).
- These are the **current exceptions** to “read tokens, never branch on the
  theme name”. New widget code must not add more: express the difference as a
  token, or extend `isPizzaDayTheme` only for celebration effects.

---

## Components

All components use the **same structure** across themes. Only token values
change. Never branch on theme name in new widget code — read tokens. (Existing
Pizza Day exceptions are listed in § Themes → Pizza Day.)

### Buttons

Use the shared components in `lib/widgets/app_buttons.dart`; they already apply
the tokens, haptics, focus, semantics and loading state:

- **`AppPrimaryButton`** — the main action. `accentGradient` fill,
  `accentForeground` label (16px SemiBold), glow per theme. Pass
  `destructive: true` for irreversible actions (disable a security feature,
  delete): `statusUnhealthy` fill with a white label. `isLoading` swaps the
  label for a spinner and blocks taps.
- **`AppSecondaryButton`** — secondary actions and Cancel. `surface` fill with
  an `outlineStrong` border when enabled (`outline` when disabled), same
  height and radius as the primary.
- Do not build actions from bare `TextButton`, `FilledButton` or
  `OutlinedButton` in screens or dialogs. A plain `TextButton` is only for an
  inline link inside content (e.g. “Use a recovery code”).

Layout:

| Case                         | Layout                                                                 |
| ---------------------------- | ---------------------------------------------------------------------- |
| One action                   | Full width.                                                            |
| Cancel + confirm pair        | One row, equal widths (`Expanded`), 12px gap: secondary (Cancel) left, primary right. |
| A label does not fit in half | Stack both at full width, primary on top, 8px gap. **Never truncate a button label.** |
| Two peer actions (Send / Receive) | One row, equal widths, 16px gap (see § Send / Receive).           |

Heights: 56px for the main screen CTAs (Home Send / Receive), 52px by default,
48px inside dialogs.

Reference implementations: Home Send / Receive
(`lib/screens/6home_screen.dart`) and the 2FA settings dialogs
(`_DialogButtons` in `lib/screens/19two_factor_settings_screen.dart`).

Not yet compliant, do not copy: the Lightning Address create form
(`lib/screens/7ln_address_screen.dart`) has the right equal-width Cancel /
Connect row, but builds it from local `ElevatedButton` / `OutlinedButton`
helpers and never stacks long labels.

### Balance widget

- Display: numeric Manrope Medium, 48px (mobile) / 64px (tablet+).
- Color: `textPrimary` for significant digits, `textTertiary` for leading
  zeros and the unit suffix (`sats` / `BTC`).
- Surface: glass card on LaChispa; opaque card on Light/Dark.
- Animation: digit changes use a 220ms cross-fade (no slot-machine roll —
  too noisy for monetary data).

### Send / Receive

- Primary action: 56px `AppPrimaryButton` using `accentGradient` in every
  theme (in Light the gradient is solid `#4C63F7`). 16px radius. Shadow per
  theme.
- Secondary action: 56px `AppSecondaryButton` (`surface` fill,
  `outlineStrong` border). Same height, same radius, lighter weight.
- QR display: always rendered with a **white frame** for scanner reliability.
  In LaChispa and Dark, the frame includes a 12px white inset around the QR.
  In Light, the frame is the surface itself.

### Transaction history

- Row: 64px tall, `surface` background, 1px `outline` divider between rows.
- Status indicator (left edge, 4px wide):
  - confirmed → `statusHealthy`
  - pending   → `statusChecking` with a subtle pulse
  - failed    → `statusUnhealthy`
- Amount: right-aligned, `textPrimary` for incoming (with `+` prefix in
  `statusHealthy`) and `textPrimary` for outgoing (no special color).
- Timestamp: `textTertiary`, body small.

### Text fields

- Background: `inputFill`.
- Border: 1px `outline`, becomes `accentSolid` on focus.
- Border radius: 16px.
- Padding: 24px horizontal, 22px vertical.
- Icons: `textTertiary`, 20px.
- Placeholder: `textTertiary`.

### Dialogs

- Background: `dialogBackground`.
- Border radius: 16px.
- 1px `outline` border in Dark and Light; no border in LaChispa (the surface
  contrast is sufficient).
- **Actions follow § Buttons**, not Material's defaults. Material's
  `AlertDialog` lays `actions` out as compact buttons aligned to the right,
  with Cancel as plain text; that is not part of this system.
  - A single acknowledgement (“I've saved them”) is one full-width
    `AppPrimaryButton`.
  - A confirmation is Cancel (`AppSecondaryButton`) + confirm
    (`AppPrimaryButton`, `destructive` when irreversible) at equal width,
    stacking when a label does not fit.
  - Implementation note: `AlertDialog.actions` is an `OverflowBar` with
    loosened constraints, so wrap the buttons in
    `SizedBox(width: double.infinity)` to take the dialog's full width.
    `AlertDialog` sizes itself with `IntrinsicWidth`, which rules out
    `LayoutBuilder`; estimate the available width from the screen instead
    (see `_DialogButtons`).

---

## UI States

| State    | Effect                                                                  |
| -------- | ----------------------------------------------------------------------- |
| Default  | Token defaults                                                          |
| Hover    | Surface +5% lightness; outline → `outlineStrong`                        |
| Pressed  | Surface −8% lightness (Light) / +8% lightness (LaChispa, Dark)          |
| Focus    | Outline → `accentSolid`, 1.5px                                          |
| Disabled | Opacity 0.4, no shadow, no glow                                         |
| Loading  | `statusChecking` indeterminate progress; CTA label hidden               |
| Error    | `statusUnhealthy` 1px outline + helper text in `statusUnhealthy`        |
| Success  | `statusHealthy` outline pulse 220ms, then return to default             |

Hover applies on web/desktop only. On mobile, ripple uses
`accentSolid` @ 12% on Light and `accentBright` @ 14% on LaChispa/Dark.

---

## Spark System

The Spark particle system is part of LaChispa's identity. Specs:

- **Cycle:** every 3 seconds. 2–4 sparks per cycle. 10–30 particles per spark.
- **Position:** uniform random across the screen.
- **Lifespan:** 100 frames, with `Curves.easeOutQuart` opacity decay.
- **Particle:** 1–4px radius, organic radial dispersion (intensity 2–6),
  deceleration 0.99/frame.
- **Layers:** outer glow (2× radius, blur 2.0) + inner glow (1.5×, blur 2.0)
  + solid core (1×).
- **Colors (LaChispa):** outer `#5B73FF` @ 40%, inner `#4C63F7` @ 80%,
  core `#5B73FF` @ 90%.
- **Implementation:** `AnimationController` at 16ms (60fps), 3s spawn timer,
  `SparkPainter` with auto-removal of dead particles.

### Per-theme behavior

**Current state:** LaChispa, Light and Dark render the same sparks (Home
deposit sparks, payment celebrations); Pizza Day replaces them with pizza
particles. The table below is the **target**, not yet implemented.

| Theme    | Default state | Spawn rate | Opacity |
| -------- | ------------- | ---------- | ------- |
| LaChispa | On            | 100%       | 100%    |
| Dark     | Off (opt-in)  | 50%        | 50%     |
| Light    | Off           | n/a        | n/a     |

In Light, sparks are reserved for **discrete success moments** (e.g., a payment
confirmation): a single one-shot burst near the action point, ~400ms total,
using `accentSolid` instead of `accentBright`.

---

## Animations

### Entrance (staggered)

- Total duration: **1600–2000ms**.
- Curve: `Curves.easeOutCubic`.
- Stagger:
  - Header: `0.0–0.4` (immediate)
  - Content: `0.3–0.7` (overlapping)
  - Footer: `0.6–1.0` (final)
- Offset: 30–50px from bottom.
- Opacity: 0 → 1.

### Glow (LaChispa, Dark)

- Duration: 2000ms, ping-pong (`reverse: true`).
- Curve: `Curves.easeInOut`.
- Range: 0.3 → 1.0.
- Application: title shadows, primary CTA glow on press.

### Microinteractions

| Action               | LaChispa                          | Dark                          | Light                       |
| -------------------- | --------------------------------- | ----------------------------- | --------------------------- |
| Receive sats         | Spark burst (orange-tinted) + balance pulse | Soft glow pulse on balance card | Single spark burst at amount |
| Send confirmed       | Quick fade-out → checkmark        | Same as LaChispa              | Checkmark + 220ms scale-in  |
| Balance changes      | Cross-fade 220ms                  | Cross-fade 220ms              | Cross-fade 220ms            |
| QR appears           | Scan-line sweep 600ms             | Scan-line sweep 600ms         | Fade-in 300ms               |
| Copy address         | Inline “Copied” snackbar 1.5s     | Same                          | Same                        |
| Tap CTA              | Glow flash 180ms                  | Glow flash 180ms              | Subtle scale 0.98 → 1.0     |

Respect `MediaQuery.disableAnimations`. When animations are disabled, all
microinteractions become instantaneous state changes — never silent failures.

---

## Spacing & Layout

- Horizontal padding: **24px**.
- Element spacing: 16–24px.
- Section spacing: 32–48px.
- Bottom safe-area padding: ≥ 32px.
- Grid: 8px multiples for all spacing.

### Responsive

- Mobile (`< 600px`): vertical column, full-width CTAs.
- Tablet/desktop (`≥ 600px`): horizontal row for paired CTAs; balance card
  centered with `Spacer(flex: 2)` above and below.

---

## Accessibility

- **Contrast:** body text ≥ 4.5:1 against its surface; large text and UI
  elements ≥ 3:1. Run a contrast check whenever a token value changes.
- **Tap targets:** ≥ 44×44 logical pixels.
- **Motion:** all animations have an instantaneous fallback under
  `MediaQuery.disableAnimations`. Spark system is fully suppressed.
- **Color is never the only signal:** transaction status uses both color and
  iconography; errors use color, icon, and helper text.
- **Localization:** the app ships 7 locales (`es`, `en`, `de`, `fr`, `it`,
  `pt`, `ru`). Strings grow well beyond English: German, Russian, French and
  Portuguese are usually the longest, not Spanish. CTAs and labels must reflow
  without truncation; see § Text length and copy.

---

## Text length and copy

### Length

- **Check every new screen and string in ES and at least one long locale
  (DE or RU)** before opening a pull request. Truncation found in review of
  PR #190 only showed up in DE, RU, FR and PT.
- **Single-line elements** truncate with an ellipsis, so their strings must
  fit:
  - `AppHeader` titles (22px Bold, `maxLines: 1`) and `AppBar` titles: about
    **25 characters** at most on a phone ~390 logical px wide with a back
    button. “Verificación en dos pasos” fits; “Configura la verificación en dos
    pasos” does not.
  - Button labels: keep them short (“Disable”, not “Disable two-step
    verification”, inside a confirmation dialog); the dialog layout stacks
    when needed, but a label must never be cut.
- **Multi-line elements** must be allowed to wrap: set `helperMaxLines` /
  `errorMaxLines` on `InputDecoration` (2 is usually enough) instead of
  relying on the single-line default.
- When a string does not fit, **shorten it in every locale** rather than
  truncating or shrinking the font. Keep the locale's established term
  (FR “Vérification en 2 étapes” keeps “étapes”; PT “Verificação em 2 passos”
  keeps “passos”).

### Copy

- A message describes **what the user is doing now**. If nothing is being
  changed, do not say “to complete this change”: a rejected status card says
  “Confirm your identity to see your two-step verification status”.
- When a card or dialog offers one specific way forward (e.g. a “Confirm
  identity” button), its message must lead to that action; do not show a raw
  API error that contradicts it (“Session expired, sign in again”).
- **One term per concept per locale.** Do not mix “two-step verification”
  and “two-factor authentication” in English, or their equivalents in other
  locales; titles, buttons and messages use the same term.
- `app_es.arb` is the template; every new key goes into all 7 ARB files and
  the generated files are committed (see `INTERNATIONALIZATION.md`).

---

## Implementation Notes

### Reading tokens

```dart
final tokens = context.tokens;          // AppTokensContext extension
final color  = tokens.accentSolid;
```

Never read raw `Color` constants in widget code — go through `context.tokens`.

### Defining a new theme

1. Add an `AppTokens` constant in `lib/theme/themes.dart` (e.g.
   `lightTokens`, `darkTokens`).
2. Add a `ThemeData` builder that wires the token set to a
   `ColorScheme` (`Brightness.light` for Light, `Brightness.dark` for Dark
   and LaChispa).
3. Register both via `extensions: [<tokens>]` on the `ThemeData`.
4. Switch them at the `MaterialApp` level via a `ThemeProvider`
   (`ChangeNotifier` + `SharedPreferences`), following the same pattern as
   `LanguageProvider`.

### Compatibility

- Flutter 3.x: use `withValues(alpha: x)`, not `withOpacity(x)`.
- 60fps target: `AnimationController(duration: Duration(milliseconds: 16))`
  for particle ticks.
- Particle cleanup is mandatory — leaks compound on long sessions.

### Hardcoded color audit

Literal colors that remain on purpose:

- Particle painters (`SparkPainter` in `lib/screens/6home_screen.dart` and the
  painter in `lib/screens/3server_settings_screen.dart`): the spark colors are
  intrinsic to the effect and painted without a `BuildContext`.
- Pizza Day particles in `lib/screens/6home_screen.dart` (cheese / tomato).
- The paper receipt in `lib/screens/payment_result_screen.dart` and the
  snackbar foreground in `lib/widgets/app_snackbar.dart`, which are designed
  to look the same in every theme.
- The amber star that marks the default Lightning Address
  (`lib/screens/7ln_address_screen.dart`).

Still to migrate to tokens:

- `lib/screens/voucher_scan_screen.dart`: two focused borders hard-code the
  Chispa blue (`Color(0xFF4C63F7)`) instead of `t.accentSolid`, so Pizza Day
  shows blue there.
- `lib/screens/16currency_settings_screen.dart`: the two information boxes use
  `Colors.blue` for text, icon, border and background; the result snackbars
  use `Colors.green` / `Colors.red`; the error box uses `Colors.red`. They
  should read `textAccent` / `accentSolid`, `statusHealthy` and
  `statusUnhealthy` (or go through `AppSnackBar`).

---

## Rollout Strategy

When introducing a new theme or a token change, apply it to **one screen
first** (home / balance is the canonical pilot), validate visually against this
spec in all four themes, then propagate. Don't ship a half-themed app — every
screen reads tokens, so the only thing gating a clean switch is the remaining
hard-coded colors listed above.
