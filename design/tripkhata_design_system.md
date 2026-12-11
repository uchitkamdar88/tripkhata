---
name: "TripKhata"
description: "Clean, modern fintech design system for TripKhata, a mobile-first group trip expense-sharing and settlement app in Indian Rupees (₹)."
---

## Overview

TripKhata is a free, calm, and transparent group trip expense-sharing and settlement app built for friends traveling together. The interface embodies a **Corporate / Modern** fintech aesthetic—combining the clarity of Google Pay with the structured ledger precision of Splitwise.

Generous whitespace, crisp `16px` rounded cards, subtle slate borders, and soft ambient shadows keep financial numbers effortless to scan on the go. Color is used purposefully: deep teal anchors primary actions, warm amber highlights key moments and trip badges, emerald green signals money owed back to you, and coral red signals money you owe.

## Colors

The palette pairs a **Deep Teal** (`#0F766E`) primary brand anchor with a **Warm Amber** (`#F59E0B`) accent and neutral slate surfaces. Semantic status colors are reserved strictly for financial balances and validation states—never decorative fills.

- **Primary (`#0F766E` / `#005C55`):** Anchors primary actions, active navigation states, and key interactive controls.
- **Accent (`#F59E0B`):** Highlights upcoming trip badges, category accents, and active day indicators.
- **Success (Green):** Strictly indicates "you get back" positive net balances, settled states, and valid split totals.
- **Error (Coral Red):** Strictly indicates "you owe" negative net balances, unassigned split remainders, and inline field validation errors.

```yaml
colors:
  brand-teal: "#0F766E"
  brand-amber: "#F59E0B"
  success: "#15803D"
  on-success: "#FFFFFF"
  success-container: "#DCFCE7"
  on-success-container: "#14532D"
  warning: "#B45309"
  on-warning: "#FFFFFF"
  warning-container: "#FEF3C7"
  on-warning-container: "#78350F"
  light:
    primary: "#005C55"
    on-primary: "#FFFFFF"
    primary-container: "#0F766E"
    on-primary-container: "#FFFFFF"
    secondary: "#855300"
    on-secondary: "#FFFFFF"
    secondary-container: "#FEF3C7"
    on-secondary-container: "#684000"
    tertiary: "#7F4025"
    on-tertiary: "#FFFFFF"
    tertiary-container: "#FFE5DB"
    on-tertiary-container: "#552007"
    error: "#BA1A1A"
    on-error: "#FFFFFF"
    error-container: "#FFDAD6"
    on-error-container: "#93000A"
    background: "#F8FAFC"
    on-background: "#0F172A"
    surface: "#F8FAFC"
    surface-dim: "#E2E8F0"
    surface-bright: "#FFFFFF"
    surface-container-lowest: "#FFFFFF"
    surface-container-low: "#F1F5F9"
    surface-container: "#E2E8F0"
    surface-container-high: "#CBD5E1"
    surface-container-highest: "#94A3B8"
    on-surface: "#0F172A"
    surface-variant: "#E2E8F0"
    on-surface-variant: "#475569"
    outline: "#64748B"
    outline-variant: "#CBD5E1"
    inverse-surface: "#1E293B"
    inverse-on-surface: "#F8FAFC"
    inverse-primary: "#5EEAD4"
  dark:
    primary: "#5EEAD4"
    on-primary: "#003733"
    primary-container: "#0F766E"
    on-primary-container: "#CCFBF1"
    secondary: "#FBBF24"
    on-secondary: "#451A03"
    secondary-container: "#78350F"
    on-secondary-container: "#FEF3C7"
    tertiary: "#FFB598"
    on-tertiary: "#552007"
    tertiary-container: "#7F4025"
    on-tertiary-container: "#FFE5DB"
    error: "#FFB4AB"
    on-error: "#690005"
    error-container: "#93000A"
    on-error-container: "#FFDAD6"
    background: "#0F172A"
    on-background: "#F1F5F9"
    surface: "#0F172A"
    surface-dim: "#0B1120"
    surface-bright: "#1E293B"
    surface-container-lowest: "#090D16"
    surface-container-low: "#1E293B"
    surface-container: "#273549"
    surface-container-high: "#334155"
    surface-container-highest: "#475569"
    on-surface: "#F1F5F9"
    surface-variant: "#334155"
    on-surface-variant: "#CBD5E1"
    outline: "#94A3B8"
    outline-variant: "#334155"
    inverse-surface: "#F1F5F9"
    inverse-on-surface: "#1E293B"
    inverse-primary: "#0F766E"
```

## Typography

**Plus Jakarta Sans** leads all display, headline, and title roles with crisp geometric clarity, paired with **Inter** for body copy, form inputs, and dense ledger rows. **Geist Mono** is available for reference IDs and timestamps. All monetary figures in `₹` and numerical columns must apply `tabular-nums` so amounts align cleanly down every list and report table.

```yaml
typography:
  display-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 36px
    fontWeight: 700
    lineHeight: 44px
    letterSpacing: -0.5px
  display-lg-mobile:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.25px
  headline-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 28px
    fontWeight: 700
    lineHeight: 36px
    letterSpacing: -0.25px
  headline-md:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 22px
    fontWeight: 600
    lineHeight: 28px
    letterSpacing: -0.15px
  headline-sm:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 18px
    fontWeight: 600
    lineHeight: 24px
    letterSpacing: 0px
  title-lg:
    fontFamily: "Plus Jakarta Sans"
    fontSize: 16px
    fontWeight: 600
    lineHeight: 22px
    letterSpacing: 0px
  title-md:
    fontFamily: "Inter"
    fontSize: 15px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0px
  body-lg:
    fontFamily: "Inter"
    fontSize: 16px
    fontWeight: 400
    lineHeight: 24px
    letterSpacing: 0px
  body-md:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 400
    lineHeight: 20px
    letterSpacing: 0px
  body-sm:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 400
    lineHeight: 16px
    letterSpacing: 0.1px
  label-lg:
    fontFamily: "Inter"
    fontSize: 14px
    fontWeight: 600
    lineHeight: 20px
    letterSpacing: 0.1px
  label-md:
    fontFamily: "Inter"
    fontSize: 12px
    fontWeight: 600
    lineHeight: 16px
    letterSpacing: 0.2px
  label-sm:
    fontFamily: "Inter"
    fontSize: 11px
    fontWeight: 500
    lineHeight: 14px
    letterSpacing: 0.2px
  mono-md:
    fontFamily: "Geist Mono"
    fontSize: 13px
    fontWeight: 500
    lineHeight: 18px
    letterSpacing: 0px
```

## Layout & Spacing

TripKhata is **mobile-first** (`390px` viewport) with a single-column fluid grid (`16px` page margins, `12px`–`16px` card gaps) and a fixed bottom navigation bar (`Trips`, `Expenses`, `Settle`, `Report`) plus a floating action button. On desktop (`md:` / `lg:` up to `1024px` max content width), the bottom navigation adapts to a clean top or side rail, forms open as centered modals instead of bottom sheets, and summary cards expand into balanced 2- or 3-column grids.

All interactive targets—buttons, chips, checkboxes, day pills, and list rows—must maintain a minimum `44px` tap height/width and visible focus rings (`focus-visible:ring-2`).

```yaml
spacing:
  gutter-xs: 4px
  gutter-sm: 8px
  gutter-md: 16px
  gutter-lg: 24px
  gutter-xl: 32px
  section: 40px
  page-margin: 16px
  tap-min: 44px
```

## Elevation & Depth

Hierarchy relies on **tonal surface contrast** paired with **crisp 1px slate hairline borders** (`outline-variant`) and **soft ambient shadows** (`shadow-sm` / `shadow-md`) for elevated cards, floating action buttons, and bottom sheets. Never stack heavy drop shadows with thick borders.

## Shapes

Friendly yet structured geometry: primary cards and bottom sheets use `16px` (`rounded-lg`) corners, inputs and inner list tiles use `12px` (`rounded-md`), small badges use `8px` (`rounded`), and status chips, avatar chips, and primary pill actions use `9999px` (`rounded-full`).

```yaml
rounded:
  sm: 4px
  DEFAULT: 8px
  md: 12px
  lg: 16px
  xl: 24px
  full: 9999px
```

## Motion & Micro-interaction

Motion is crisp and functional. Button presses and tab switches respond in `120ms`, while bottom sheets and modals decelerate smoothly into place over `240ms`. Respect `prefers-reduced-motion` and animate only `transform`, `opacity`, and color.

```yaml
motion:
  state-change:
    duration: 120ms
    delay: 0ms
    timingFunction: ease-out
  surface-enter:
    duration: 240ms
    delay: 0ms
    timingFunction: cubic-bezier(0.2, 0, 0, 1)
  surface-exit:
    duration: 160ms
    delay: 0ms
    timingFunction: cubic-bezier(0.3, 0, 1, 1)
```

## Voice & Content Strategy

- **Tone:** Warm, clear, and trustworthy. Financial clarity without banking jargon ("You get back ₹1,450", "No shared expenses on this day").
- **Capitalisation:** Sentence case for headings, buttons, and labels ("Create trip", "Mark as paid", "Add expense").
- **Terminology:** Always use *Trip*, *Expense*, *Member*, *Split*, and *Settle up*. Never use *Itinerary*, *Personal expense*, or *Budget*.
- **Currency & Dates:** Format all amounts in Indian Rupees (`₹`) with Indian comma grouping where applicable (`₹8,400`, `₹1,250`) and `tabular-nums`. Dates use concise `DD MMM` format (`12 Dec – 16 Dec 2026`).
- **Empty & Error States:** Empty states are calm and actionable ("No shared expenses on this day" + "Add expense"). Errors state what went wrong and how to fix it ("Sign-in failed, try again").

## Components

Component implementations live as individual HTML sticker sheet files in
`components/`. Each file contains the canonical, styled HTML components with
`<!-- COMPONENT: name -->` comment markers. Read each file before use.

- **Button** → `@components/button.html` — `button-primary`, `button-icon`, `button-with-icon`
- **Card** → `@components/card.html` — `card-elevated`, `card-action`, `card-interactive`, `card-interactive-2`
- **Chip** → `@components/chip.html` — `chip-action`, `chip-input`, `chip-with-icon`
- **Input Field** → `@components/input-field.html` — `input-field-text`, `input-field-icon`
- **Tabs** → `@components/tabs.html` — `tabs-horizontal`, `tabs-with-icon`
