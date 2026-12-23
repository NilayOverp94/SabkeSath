# SabkeSath — Visual Design & Framer-Quality Motion System

> **Core creative directive:** *Zero AI slop.* No purple/violet palettes, no neon indigo gradients, no glowing orbs, no floating glassmorphism blur blobs, no generic "futuristic startup" cards.
>
> **Visual inspiration:** A crisp, tactile neighborhood convenience ledger meets Swiss editorial precision — **warm paper surfaces, deep charcoal ink, tight tabular typography, hairline borders, grounded forest-emerald accents, and fluid spring physics inspired by Framer Motion & iOS native sheets.**

---

## 1. Anti-Slop Design Principles

1. **Flat, tactile surfaces over shadows & gradients:** No linear background gradients on buttons, cards, or headers. Hierarchy comes from subtle surface tone steps (`canvas → surface → sunken`), crisp `1px` hairline borders, and generous spacing.
2. **Real-world color restraint:** One primary brand color (**Deep Pine / Forest Green** — evokes fresh groceries, money verified, calm trust), one warm urgency accent (**Saffron Amber** — cutoff countdown & pending UTR), and one honest destructive tone (**Terracotta Red** — reject/OOS). Everything else is warm paper & charcoal ink.
3. **Typography carries the UI:** Oversized crisp tabular numbers for the countdown clock (`09:42`), pool amount (`₹130 / ₹199`), exact payable amount (`₹40.00`), and room tags (`B-304`). Zero decorative icon clutter.
4. **Purposeful motion everywhere:** Every screen transition, tap, quantity increment, tab indicator, progress bar fill, drawer, checklist tick, and empty-to-loaded state uses **physics-based springs** (never robotic linear fades or bouncy gimmick animations).

---

## 2. Color Tokens (WCAG AA+ Contrast, Zero Purple/Violet)

### Light Mode (Default — Crisp Daytime & Classroom Readability)

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `canvas` | `#F6F5F1` | Warm off-white paper app background |
| `surface` | `#FFFFFF` | Cards, bottom sheets, top bars, catalog tiles |
| `surfaceSunken` | `#ECEAE3` | Input fills, segmented tracks, inactive pills, image wells |
| `border` | `#E2DFD7` | Crisp `1px` hairline dividers & card borders |
| `borderStrong` | `#CBC6BA` | Focused borders, active steppers, subtle outlines |
| `ink` | `#161614` | Primary text, headings, prices, icons |
| `inkSecondary` | `#57554E` | Pack weights, timestamps, supporting labels |
| `inkMuted` | `#858279` | Hints, placeholders, disabled copy |
| `brand` | `#0E5A3E` | Primary CTAs, verified pool bar, unlocked state |
| `brandPressed` | `#0A4630` | Active press state on primary actions |
| `brandSoft` | `#E7F2EC` | Verified pill fill, selected category highlight |
| `amber` | `#B45309` | Pending verification text, T-10 warning (<2 min) |
| `amberFill` | `#F59E0B` | Translucent pending bar segment on slot tracker |
| `amberSoft` | `#FEF3C7` | Pending pill fill, unmet-minimum admin banner |
| `danger` | `#B43422` | Reject button, OOS badge, destructive errors |
| `dangerSoft` | `#FBEAE7` | Error banners, rejected status pill |

### Dark Mode (Optional — Hostel Night / 12:00 AM Drop Friendly)

| Token | Hex | Usage |
| :--- | :--- | :--- |
| `canvas` | `#111110` | Deep matte warm charcoal (not pure OLED black harshness) |
| `surface` | `#191917` | Cards & sheets |
| `surfaceSunken` | `#232320` | Input fills, tracks |
| `border` | `#2C2C28` | Crisp hairline borders |
| `ink` | `#F2F0EA` | Primary text |
| `inkSecondary` | `#A4A198` | Secondary text |
| `brand` | `#229A6A` | Verified/primary accent tuned for dark contrast |
| `amber` | `#F0A23B` | Pending / countdown urgency |
| `danger` | `#E25B47` | Reject / OOS |

---

## 3. Typography & Spacing

- **Display & UI Font:** `Plus Jakarta Sans` (or `Inter` via bundled assets — never rely on runtime Google Fonts fetch failing offline in the hostel lift).
- **Monospace / Tabular Numerals:** `JetBrains Mono` (or `fontFeatures: [FontFeature.tabularFigures()]`) for:
  - Countdown timers (`09:42` never jitters horizontally as seconds tick!)
  - Money (`₹130 / ₹199`, `₹40.00`)
  - 12-digit UTRs (`1234 5678 9012`)
  - Order codes (`SS-2212-8PM-001`) & room tags (`B-304`)
- **Type Scale:**
  - Hero Timer / Amount: `32px / 700 / -0.03em`
  - Screen Title: `22px / 700 / -0.02em`
  - Card Title / Section: `16px / 600 / -0.01em`
  - Body: `14px / 500`
  - Meta / Chip: `12px / 600 / +0.02em`
  - Micro Eyebrow: `11px / 700 / +0.06em` (uppercase)
- **Corner Radii:** Sharp-yet-friendly industrial geometry:
  - Chips / Tags: `8px`
  - Inputs / Steppers / Buttons: `12px`
  - Cards: `16px`
  - Bottom Sheets: `24px` (top corners only)
- **Touch Targets:** Minimum `48 × 48dp` everywhere — especially critical in the Admin 10-min window (`Approve` / `Reject` buttons at `52dp` height).

---

## 4. Signature Framer-Style Motion System (Flutter Implementation Spec)

All animations share one centralized physics module (`lib/core/motion/app_motion.dart`) with **automatic `MediaQuery.disableAnimations` (reduced-motion) respect**.

### Core Spring & Curve Presets

| Preset | Flutter Spec | Feeling | Used For |
| :--- | :--- | :--- | :--- |
| `springSnappy` | `SpringDescription(mass: 1, stiffness: 520, damping: 32)` | Crisp, zero-slop Framer snap | Button press scale, chip selector pill, `+`/`−` stepper, tab indicator |
| `springFluid` | `SpringDescription(mass: 1, stiffness: 280, damping: 28)` | Weighted & confident | Progress bar fill, cart bar rise, bottom sheets, page container morphs |
| `springGentle` | `SpringDescription(mass: 1, stiffness: 170, damping: 22)` | Calm & settled | Hero slot card entrance, staggered catalog rows, order stepper |
| `easeOutExpo` | `Cubic(0.16, 1.0, 0.3, 1.0)` | Apple/Linear deceleration | Opacity + slight `12px` upward settle transitions |
| `microTap` | Scale `0.97` over `90ms`, release via `springSnappy` | Tactile mechanical key | Every tappable card, CTA, SKU tile, and Admin action button |

### Screen-by-Screen Motion Choreography (Thought Through End-to-End)

1. **App Shell & Bottom Navigation**
   - Sliding hairline/pill active indicator morphs smoothly across tabs (`AnimatedPositioned` with `springSnappy` — just like Framer's `layoutId`).
   - Subtle haptic tick (`HapticFeedback.selectionClick()`) on tab switches.
   - Page switches use a directional fade + gentle `8px` horizontal/vertical slide (`easeOutExpo`, `220ms`) — **no sluggish default Material zoom transitions**.

2. **Home — Live Slot Board**
   - **Mount choreography:** Staggered cascade (`0ms` header → `60ms` active slot hero card → `120ms` upcoming slot strip → `180ms` category tiles), each moving `14px → 0px` with `easeOutExpo`.
   - **Live countdown clock:** Flip-digit vertical slide (`AnimatedSwitcher` with clipped vertical translate + fade on individual seconds/minutes digits) using tabular numerals so nothing shifts width. Under `2:00`, a subtle breathing pulse dot transitions from pine green to saffron amber (no jarring flashing card!).
   - **Realtime dual-segment progress bar:** Whenever Supabase Realtime pushes a new `verified_total_paise` or `pending_total_paise`, both segments glide smoothly with `springFluid`, and the ₹ counter rolls numerically (`TweenAnimationBuilder<int>`). When crossing the minimum target, a crisp single-shot checkmark draw animation + subtle haptic success celebrates `Free Drop Unlocked` (no confetti spam!).

3. **Catalog & Cart**
   - **Category pills:** Sliding `layoutId`-style capsule highlight glides between the 6 categories (`springSnappy`).
   - **Product grid:** Subtle staggered fade-up on category change (`30ms` step, capped at 8 visible cards so scrolling never feels delayed).
   - **Add / Stepper button:** Morphs fluidly from `+ Add` pill into `[ −  1  + ]` stepper (`AnimatedSize` + `AnimatedSwitcher`), with each quantity increment popping the digit vertically (`+` slides up, `−` slides down) + light haptic impact.
   - **Sticky Floating Cart Bar:** Springs up from below the bottom nav (`springFluid`) the instant cart goes `0 → 1`, rolls total price live, and gracefully tucks away when empty.
   - **Custom Item Request:** Tactile spring bottom sheet with dimmed scrim (no blur slop), keyboard-aware slide, inline field validation shake on invalid budget/URL.

4. **Checkout & Direct UPI QR**
   - **Step progress:** Clean 2-stage flow (`Review & OOS Pref` → `Pay & Submit UTR`) with horizontal shared-axis morph.
   - **QR Code Reveal:** Crisp frame-draw + scale `0.94 → 1.0` settle once `create_checkout_intent` returns the locked `order_code` and exact amount.
   - **Copy buttons (`UPI ID`, `Exact Amount`, `order_code`):** Label morphs `Copy → Copied` with animated SVG/CustomPaint checkmark draw (`220ms`), holding `1.6s` before morphing back.
   - **OOS Preference selector:** Tactile two-option segmented control with sliding white pill (`springSnappy`).
   - **Order Submitted state:** Full clean receipt sheet with animated path-drawn pine-green check mark, rolling confirmation code, and 1-tap `Track Order`.

5. **Student Orders & Live Tracking**
   - **Status timeline:** Animated vertical progress line grows smoothly down to the current step as Realtime pushes updates (`verified_queued → slot_locked → ordered_on_platform → out_for_delivery → delivered`), with a calm pulsing ring strictly on the active dot.
   - **Order card → Detail view:** Shared `Hero` transition on order code pill & slot badge for seamless spatial continuity.

6. **Admin 10-Min Command Center (Speed + Delight)**
   - **Verify Tab:** Approving or rejecting smoothly swipes the card away (`AnimatedSize` collapse + horizontal exit) with remaining queue cards gliding up via `springFluid` — zero jarring layout jumps while verifying fast! Screenshot thumbnail expands smoothly via `Hero` into a pinch-to-zoom lightbox.
   - **Buy List Tab:** Tapping an item plays an instant strikethrough sweep + animated checkmark draw + dim opacity settle, persisting immediately in the background to `admin_buy_checklist`. Category completion counter ticks down live (`7 left → 6 left`).
   - **Lift Drop Tab:** Sticky floor headers (`FLOOR 1`, `FLOOR 2`, ...) transition cleanly on scroll. Marking a room `Delivered` collapses its card smoothly with a soft pine-green confirmation flash and moves the progress counter up in the sticky top bar (`4 / 12 rooms delivered`).
   - **Manage Tab:** Instant spring toggle switches for `In Stock / Out of Stock`, clean modal drawer for SKU editing, animated CSV import validation preview table, and crisp progress feedback for Excel/CSV export download/share.

7. **Web / PWA Specific Polish**
   - Smooth hover border darkening (`140ms`) and subtle cursor feedback on desktop/laptop browsers — while feeling 100% native touch-first on iPhone Safari PWA & Android APK.
   - Responsive max-width centering (`maxWidth: 480px` mobile app frame on desktop Web for Student view, wider `1040px` split-pane layout for Admin Manage/Export view on desktop!) so every viewport feels intentionally designed.
   - Custom skeleton shimmer using gentle neutral warm-paper pulse (`#ECEAE3 ↔ #E2DFD7`, zero grey/blue AI shimmer).

---

## 5. Planned Flutter Motion Primitives (`lib/core/motion/`)

When Flutter SDK is installed in Phase 2, we'll implement a tiny, zero-dependency, rock-solid motion toolkit:
- `AppMotion`: shared curves, durations, spring constants, and reduced-motion guard.
- `PressScale`: mechanical `0.97` spring press wrapper with optional haptics.
- `SlidingSegment<T>`: Framer `layoutId`-style animated segmented pill bar.
- `RollingNumber`: tabular animated integer/currency counter (`₹130 → ₹150`).
- `FlipDigits`: crisp vertical sliding countdown timer.
- `StaggerReveal`: capped, scroll-safe entrance reveal for initial screen paint.
- `AnimatedCheckPath`: crisp `CustomPainter` stroke-draw checkmark for copies, receipts, and buy-list ticks.
- `AppPageTransition`: clean directional slide+fade `CustomTransitionPage` for `go_router`.
