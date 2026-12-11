# TripKhata Design Rules

> Single source of truth for UI implementation, derived from `design/tripkhata_design_system.md` and the 6 Stitch reference screens.

## 1. Core Architectural Rule
- **No hardcoded colors or ad-hoc `TextStyle`s in screens or feature widgets.**
- Every screen and feature widget must consume:
  - `Theme.of(context).colorScheme` and `Theme.of(context).textTheme`
  - `context.tkTheme` (`TripKhataColors` / `TripKhataTokens` `ThemeExtension`)
  - Shared primitives in `lib/core/widgets/`
- Theme mode supports **Light**, **Dark**, and **System** (`ThemeMode.system` default, configurable in Settings).
- All fonts are bundled locally in `assets/fonts/`. Never use runtime font downloads (`google_fonts` runtime fetching is disallowed).

## 2. Color Tokens
### Brand & Semantic Tokens (`TripKhataColors` ThemeExtension)
| Token | Light | Dark | Usage |
| :--- | :--- | :--- | :--- |
| `brandTeal` | `#0F766E` | `#0F766E` | Primary brand mark, primary containers |
| `brandAmber` | `#F59E0B` | `#FBBF24` | Active day dot, upcoming badges, accents |
| `success` | `#15803D` | `#4ADE80` | "You get back" (+ net), settled state, balanced split |
| `onSuccess` | `#FFFFFF` | `#052E16` | Foreground on solid `success` |
| `successContainer` | `#DCFCE7` | `#14532D` | Settled pill / balanced bar background |
| `onSuccessContainer` | `#14532D` | `#DCFCE7` | Foreground on `successContainer` |
| `warning` | `#B45309` | `#FBBF24` | Unsettled warnings, upcoming status |
| `onWarning` | `#FFFFFF` | `#451A03` | Foreground on `warning` |
| `warningContainer` | `#FEF3C7` | `#78350F` | Upcoming badge / reminder banner background |
| `onWarningContainer` | `#78350F` | `#FEF3C7` | Foreground on `warningContainer` |

### Material 3 `ColorScheme` Mapping
- **Light**: `primary: #005C55`, `onPrimary: #FFFFFF`, `primaryContainer: #0F766E`, `onPrimaryContainer: #FFFFFF`, `secondary: #855300`, `secondaryContainer: #FEF3C7`, `onSecondaryContainer: #684000`, `tertiary: #7F4025`, `tertiaryContainer: #FFE5DB`, `onTertiaryContainer: #552007`, `error: #BA1A1A`, `errorContainer: #FFDAD6`, `onErrorContainer: #93000A`, `surface: #F8FAFC`, `onSurface: #0F172A`, `surfaceContainerLowest: #FFFFFF`, `surfaceContainerLow: #F1F5F9`, `surfaceContainer: #E2E8F0`, `surfaceContainerHigh: #CBD5E1`, `surfaceContainerHighest: #94A3B8`, `onSurfaceVariant: #475569`, `outline: #64748B`, `outlineVariant: #CBD5E1`, `inverseSurface: #1E293B`, `onInverseSurface: #F8FAFC`, `inversePrimary: #5EEAD4`.
- **Dark**: `primary: #5EEAD4`, `onPrimary: #003733`, `primaryContainer: #0F766E`, `onPrimaryContainer: #CCFBF1`, `secondary: #FBBF24`, `onSecondary: #451A03`, `secondaryContainer: #78350F`, `onSecondaryContainer: #FEF3C7`, `tertiary: #FFB598`, `onTertiary: #552007`, `tertiaryContainer: #7F4025`, `onTertiaryContainer: #FFE5DB`, `error: #FFB4AB`, `onError: #690005`, `errorContainer: #93000A`, `onErrorContainer: #FFDAD6`, `surface: #0F172A`, `onSurface: #F1F5F9`, `surfaceContainerLowest: #090D16`, `surfaceContainerLow: #1E293B`, `surfaceContainer: #273549`, `surfaceContainerHigh: #334155`, `surfaceContainerHighest: #475569`, `onSurfaceVariant: #CBD5E1`, `outline: #94A3B8`, `outlineVariant: #334155`, `inverseSurface: #F1F5F9`, `onInverseSurface: #1E293B`, `inversePrimary: #0F766E`.

> Semantic balance rule: `success` is strictly for positive balances ("You get back"), settled transfers, and balanced splits. `error` (coral red) is strictly for negative balances ("You owe"), unassigned split remainders, and inline validation errors. Never use deprecated `Color.withOpacity`; always use `Color.withValues(alpha: ...)`.

## 3. Typography & Numeric Formatting
- **Headings / Display (`Plus Jakarta Sans`)**:
  - `displayLarge`: 36px (28px on compact phones), Bold (700), -0.5px tracking
  - `headlineLarge`: 28px, Bold (700), -0.25px
  - `headlineMedium`: 22px, SemiBold (600), -0.15px
  - `headlineSmall`: 18px, SemiBold (600)
  - `titleLarge`: 16px, SemiBold (600)
- **Body / UI (`Inter`)**:
  - `titleMedium`: 15px, SemiBold (600)
  - `bodyLarge`: 16px, Regular (400)
  - `bodyMedium`: 14px, Regular (400)
  - `bodySmall`: 12px, Regular (400)
  - `labelLarge`: 14px, SemiBold (600)
  - `labelMedium`: 12px, SemiBold (600)
  - `labelSmall`: 11px, Medium (500)
- **Monospace (`Geist Mono`)**:
  - `monoMd`: 13px, Medium (500) — report timestamps, reference IDs, backup metadata.
- **Money Rule**:
  - All monetary values are stored as integer paise (`int`) and displayed using `AmountText` with `FontFeature.tabularFigures()` and Indian numbering format (`₹1,23,456` for whole rupees, `₹1,23,456.75` when paise % 100 != 0).

## 4. Spacing, Radii, Elevation & Motion
- **Radii**:
  - `4px` (`sm`): small inner tags
  - `8px` (`default`): active tab segment, small category badge
  - `12px` (`md`): form inputs, day pills, inner metric boxes, list icon tiles
  - `16px` (`lg`): primary cards (`AppCard`), bottom sheet content cards
  - `24px` (`xl`): mobile bottom sheet top corners
  - `9999px` (`full`): pill buttons, status chips, avatars
- **Spacing**:
  - `4px` (`xs`), `8px` (`sm`), `16px` (`md` / page margin), `24px` (`lg`), `32px` (`xl`).
  - Minimum interactive tap target: `44dp × 44dp` (`minHeight: 44`, `minWidth: 44`).
- **Elevation**:
  - Primary cards use `surfaceContainerLowest` + `1px` `outlineVariant` border + subtle shadow (`blurRadius: 8`, `offset: Offset(0, 2)`, low alpha). Never stack thick borders with heavy shadows.
- **Motion**:
  - State transitions: `120ms` `Curves.easeOut`
  - Sheet/modal enter: `240ms` `Cubic(0.2, 0.0, 0.0, 1.0)`
  - Sheet/modal exit: `160ms` `Cubic(0.3, 0.0, 1.0, 1.0)`

## 5. Responsive Rules & Accessibility
- Support **320dp** narrow phones up to **tablets** and **landscape** orientation.
- Constrain centered content to `maxWidth: 1024` (`672` for focused forms like Create Trip).
- Support `TextScaler` up to `1.3x` without text clipping or `RenderFlex` overflow: wrap multi-item rows in `Flexible`/`Expanded` or `Wrap`, and allow scrollable form bodies (`SingleChildScrollView` + `SafeArea`).
- Preserve form state across orientation/navigation changes.
- Use `PopScope` (never `WillPopScope`), `WidgetStateProperty` (never `MaterialStateProperty`), `CardThemeData`/`DialogThemeData`/`TabBarThemeData`.

## 6. Shared Widget Inventory (`lib/core/widgets/`)
- `AppButton`: Primary (`FilledButton`), Secondary (`OutlinedButton`), Tonal, Destructive, Text (`TextButton`), Icon (`IconButton`) with >= 44dp hit target and loading indicator.
- `AppCard`: Elevated/interactive/tonal card with 16px radius, 1px `outlineVariant` hairline border.
- `AppTextField`: 12px radius, label, optional badge, error state, character counter, prefix/suffix support.
- `AmountText`: Tabular-numeral Indian Rupee formatter from `int paise` with optional `+`/`-` sign and semantic coloring.
- `MemberAvatar`: Deterministic theme-token avatar badge with initial (Unicode-safe for Gujarati/Hindi/emoji) and optional Admin/Guest indicator.
- `StatusChip`: Pill badge for trip status (`Ongoing`, `Upcoming`, `Completed`, `Ended`) and settlement status (`Settled`, `Pending`).
- `EmptyState`: Centered illustration/icon, title, descriptive copy, and optional CTA button.
- `LoadingState`: Shimmer-free pulse/skeleton cards matching `MyTrips` and `TripDashboard` layouts.
- `ErrorState`: Calm inline or full-view error card with retry/dismiss action.
- `AppDialog` / `AppBottomSheet`: Standardized 24px top-radius mobile sheet / 16px centered tablet modal with drag handle and keyboard-safe `viewInsets`.

## 7. Copy & Terminology
- Use **Trip**, **Expense**, **Member**, **Split**, and **Settle up**.
- Never use *Itinerary*, *Personal expense*, or *Budget*.
- Sentence case for buttons, headings, and labels (`Create trip`, `Mark as paid`, `Add expense`).
- Dates formatted concisely (`12 Dec – 16 Dec 2026`, `12 Dec`).
