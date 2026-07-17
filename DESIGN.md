# SpendLens Design System

## Direction

SpendLens should feel like reviewing a clear paper statement at a quiet desk in ordinary daylight: focused, private, and free of financial judgment. Apple Health anchors information clarity, Actual Budget anchors restraint, and Stripe anchors numerical precision.

The product uses a restrained color strategy. Color communicates action, category, and state; it is never decorative.

## Color

The source palette is expressed in OKLCH. Flutter theme colors are sRGB conversions because Flutter does not expose OKLCH color primitives.

### Light scheme

- Background: `oklch(1 0 0)`
- Surface: `oklch(0.975 0.003 28.3)`
- Surface container: `oklch(0.945 0.006 28.3)`
- Ink: `oklch(0.22 0.015 28.3)`
- Muted ink: `oklch(0.47 0.018 28.3)`
- Primary: `oklch(0.489 0.190 28.3)`
- Accent: `oklch(0.60 0.115 220)`
- Success: `oklch(0.54 0.13 155)`
- Warning: `oklch(0.72 0.14 78)`
- Error: `oklch(0.52 0.19 28)`

### Dark scheme

- Background: `oklch(0.09 0 0)`
- Surface: `oklch(0.145 0.006 28.3)`
- Surface container: `oklch(0.19 0.008 28.3)`
- Ink: `oklch(0.94 0.006 28.3)`
- Muted ink: `oklch(0.70 0.012 28.3)`
- Interactive primary: `oklch(0.70 0.155 28.3)`
- Filled action background: `oklch(0.489 0.190 28.3)`
- Accent: `oklch(0.76 0.10 220)`
- Success: `oklch(0.72 0.12 155)`
- Warning: `oklch(0.80 0.12 78)`
- Error: `oklch(0.70 0.16 28)`

Charts use a color-vision-safe categorical sequence and always pair color with labels, values, or shape. Debit and credit are never distinguished by color alone.

## Typography

Use each platform's system family through Flutter's Material and Cupertino text roles. The interface uses one family, four weights at most, scalable text, and tabular figures for money.

- Display: platform large-title/headline role, semibold
- Section title: title-large, semibold
- Body: body-large/body-medium, regular
- Labels: label-large/label-medium, medium
- Metadata: body-small, regular
- Currency and aligned figures: tabular numerals

No tracked all-caps section labels, decorative display faces, or fixed text scaling.

## Spacing and Shape

Use a 4-point spacing scale: 4, 8, 12, 16, 24, 32, 48, and 64.

- Screen horizontal inset: 16 on compact widths, 24 on medium widths, 32 on expanded widths
- Related controls: 8–12
- Content groups: 24–32
- Major sections: 40–48
- Cards and panels: 12–16 radius
- Buttons and chips: platform component shape

Cards are reserved for distinct summaries or actions. Lists use spacing and dividers rather than nested cards.

## Navigation

- Compact Android: Material navigation bar
- Expanded Android: navigation rail with a list/detail arrangement
- Compact iOS: Cupertino-style tab behavior within the Flutter adaptive shell
- Expanded iPad: sidebar or rail with split detail
- Import and category editing: platform-appropriate sheet
- System back, predictive back, safe areas, keyboard insets, and edge-swipe back remain intact

Top-level destinations are Overview, Transactions, Statements, and Settings. Import is the primary action, not a navigation destination.

## Components

### Privacy notice

A compact persistent statement that analysis happens on-device. It should be factual, not promotional.

### Import action

A platform-native primary button or FAB depending on context. Loading, password-required, unsupported/scanned PDF, partial parse, and success states are explicit.

### Reconciliation status

Show a plain-language status, the balance equation, and any mismatch. Never imply certainty when rows or totals do not reconcile.

### Summary

Prioritize total spent, total received, opening/closing balance, and date range. Money uses Indian digit grouping and aligned numerals.

### Charts

Charts include labels or accessible summaries, support large text, avoid tiny legends, and expose a table/list equivalent.

### Transactions

Searchable, filterable rows with date, payee, category, amount, and debit/credit wording. Category editing is available from every transaction detail.

## Motion

Use 150–250 ms platform transitions for state changes only. Parsing progress may crossfade between stages. Honor Reduce Motion / Remove Animations with instant changes or short fades.

## Content

Copy is calm and specific:

- Prefer “Needs review” over “Failed”
- Prefer “We could not match ₹320.00 to the balance sequence” over “Invalid data”
- Prefer “Stored only on this device” over vague security claims
- Avoid praise, shame, streaks, scores, and alarmist overspending language
