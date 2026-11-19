---
name: Serene Voice
colors:
  surface: '#fbf8ff'
  surface-dim: '#d5d7fd'
  surface-bright: '#fbf8ff'
  surface-container-lowest: '#ffffff'
  surface-container-low: '#f4f2ff'
  surface-container: '#edecff'
  surface-container-high: '#e6e6ff'
  surface-container-highest: '#dfe0ff'
  on-surface: '#151935'
  on-surface-variant: '#444654'
  inverse-surface: '#2a2e4b'
  inverse-on-surface: '#f0efff'
  outline: '#757686'
  outline-variant: '#c5c5d6'
  surface-tint: '#3a50d1'
  primary: '#213abd'
  on-primary: '#ffffff'
  primary-container: '#3f55d6'
  on-primary-container: '#dbddff'
  inverse-primary: '#bbc3ff'
  secondary: '#613ed3'
  on-secondary: '#ffffff'
  secondary-container: '#7a5aee'
  on-secondary-container: '#fffbff'
  tertiary: '#464a5c'
  on-tertiary: '#ffffff'
  tertiary-container: '#5e6274'
  on-tertiary-container: '#dbdef4'
  error: '#ba1a1a'
  on-error: '#ffffff'
  error-container: '#ffdad6'
  on-error-container: '#93000a'
  primary-fixed: '#dee0ff'
  primary-fixed-dim: '#bbc3ff'
  on-primary-fixed: '#000f5d'
  on-primary-fixed-variant: '#1b35b9'
  secondary-fixed: '#e7deff'
  secondary-fixed-dim: '#cbbeff'
  on-secondary-fixed: '#1e0061'
  on-secondary-fixed-variant: '#4b20be'
  tertiary-fixed: '#dee1f7'
  tertiary-fixed-dim: '#c2c5db'
  on-tertiary-fixed: '#171b2a'
  on-tertiary-fixed-variant: '#424657'
  background: '#fbf8ff'
  on-background: '#151935'
  surface-variant: '#dfe0ff'
typography:
  display:
    fontFamily: Nunito Sans
    fontSize: 40px
    fontWeight: '800'
    lineHeight: 48px
  display-mobile:
    fontFamily: Nunito Sans
    fontSize: 32px
    fontWeight: '800'
    lineHeight: 40px
  headline-lg:
    fontFamily: Nunito Sans
    fontSize: 28px
    fontWeight: '800'
    lineHeight: 36px
  headline-md:
    fontFamily: Nunito Sans
    fontSize: 20px
    fontWeight: '800'
    lineHeight: 28px
  title-md:
    fontFamily: Nunito Sans
    fontSize: 16px
    fontWeight: '600'
    lineHeight: 24px
  body-lg:
    fontFamily: Nunito Sans
    fontSize: 16px
    fontWeight: '400'
    lineHeight: 24px
  body-md:
    fontFamily: Nunito Sans
    fontSize: 14px
    fontWeight: '400'
    lineHeight: 20px
  label-lg:
    fontFamily: Nunito Sans
    fontSize: 14px
    fontWeight: '600'
    lineHeight: 20px
  label-sm:
    fontFamily: Nunito Sans
    fontSize: 12px
    fontWeight: '600'
    lineHeight: 16px
  caption:
    fontFamily: Nunito Sans
    fontSize: 12px
    fontWeight: '400'
    lineHeight: 16px
rounded:
  sm: 0.25rem
  DEFAULT: 0.5rem
  md: 0.75rem
  lg: 1rem
  xl: 1.5rem
  full: 9999px
spacing:
  gutter: 1rem
  gutter-sm: 0.5rem
  margin: 1.25rem
  margin-lg: 1.5rem
  space-xs: 0.5rem
  space-sm: 0.75rem
  space-md: 1rem
  space-lg: 1.5rem
  space-xl: 2rem
---

## Brand & Style

This design system delivers a calm, tactile, and quietly cute voice assistant experience. Built for mobile-first personal assistance, the interface balances minimal functional discipline with soft, approachable geometry.

### Personality & Emotional Response
- **Serenity & Presence:** Interactions feel unhurried, reassuring, and responsive without being frantic or visual sensory overload.
- **Quietly Cute:** Personality emerges through generous corner radii, plump pill indicators, and soft pastel state framing rather than skeuomorphic clutter or emoji gimmicks.
- **Total Clarity:** Zero decorative gradients, no neon halos, and zero ornamental noise. All color changes communicate conversational voice states clearly.

### Aesthetic Rules
- **Flat Softness:** Pure flat planes with soft tint contrast. Gradients are prohibited across all fills, strokes, and backgrounds.
- **Iconography & Symbolism:** Clean geometric line work with rounded stroke caps. Never use emoji for communication or visual decoration.
- **Voice & Tone:** Spanish copy throughout. Professional, concise, gentle, and direct.

## Colors

The palette establishes high readability and conversational grounding while providing dedicated functional hues for real-time voice orchestration.

### Core Canvas & Foundation
- **Background / Ground:** `#F6F7FF` — Cool, tranquil tinted surface that cushions white content cards.
- **Surface:** `#FFFFFF` — Pure white for card planes, sheets, and active dialogue bubbles.
- **Mist (Subtle Tint):** `#E6E9FF` — Pill containers, chip fills, inactive track bars, and hover/active states.
- **Ink / Text Primary:** `#1B1F3B` — High-contrast, deep midnight violet for maximum legibility.
- **Muted Text:** `#5A6088` — Secondary copy, timestamps, and metadata.
- **Subtle Border:** `#DDE1FA` — Single-pixel architectural boundary for floating cards and separated controls.

### Voice States
State colors define ambient conversation ring indicators, transcript tags, and status surfaces:
- **Espera (Idle / Standby):** `#8A93B8`
- **Escucha (Listening):** `#3B82F6`
- **Procesamiento (Thinking / Processing):** `#8B5CF6`
- **Ejecución (Executing Task):** `#4F46E5`
- **Respuesta (Speaking / Responding):** `#22A7D8`
- **Notificación (Notice / Alert):** `#F2994A`
- **Error (Failure / Disconnect):** `#EF5B7A`

Gradients are strictly prohibited; transitions between states must occur via opacity fading or flat color changes.

## Typography

The design system uses Nunito Sans exclusively across every level to guarantee friendly curves and soft clarity.

### Strict Hierarchy Rules
- **Weight 800 (ExtraBold):** Reserved strictly for primary screen titles, modal headers, and key state transitions (`display`, `headline-lg`, `headline-md`).
- **Weight 600 (SemiBold):** Utilized for interactive controls, buttons, chip text, voice command suggestions, and section subheadings (`title-md`, `label-lg`, `label-sm`).
- **Weight 400 (Regular):** Utilized for conversation transcripts, system responses, settings descriptions, and timestamps (`body-lg`, `body-md`, `caption`).

### Screen Adaptations
On viewport widths under 390px, header scale uses `display-mobile` (32px / 40px line height) to prevent undesirable hyphenation or line wraps in Spanish command strings.

## Layout & Spacing

Layout adheres strictly to an 8px base rhythm. All margins, paddings, list row gaps, and component sizes must map directly to increments of 8px (with 4px/12px reserved for tight label pairings).

### Screen Constraints & Grids
- **Mobile Foundation:** Fluid 4-column layout with a fixed horizontal screen margin of `20px` (`1.25rem`) and inner gutter of `16px` (`1rem`).
- **Touch Targets:** All clickable surfaces, icons, voice toggles, and dismiss buttons must maintain a minimum physical touch target of 48×48px (never below the accessible minimum of 44×44px), padded internally when visual bounds are smaller.
- **Vertical Rhythm:** Conversation threads flow vertically with `space-md` (16px) separation between user and assistant message blocks. Functional groups in settings and integrations use `space-xl` (32px) margins.

## Elevation & Depth

To maintain a serene and clean atmosphere, visual elevation relies on flat surface separation paired with a singular ambient shadow.

### Layering Philosophy
- **Base Canvas:** Flat `#F6F7FF`.
- **Card Planes:** Flat `#FFFFFF` outlined with a crisp `1px solid #DDE1FA` stroke.
- **Ambient Shadow:** `0 8px 24px rgba(63, 85, 214, 0.08)`. This soft, cool blue-tinted drop shadow lifts floating action controls, dialog bubbles, and bottom sheets without muddying the canvas.
- **No Heavy Blur or Glassmorphism:** Surfaces do not use backdrop filters, noise, or dual neomorphic bevels. Stacking order and subtle tone differentiation define depth.

## Shapes

The interface embraces a friendly geometry with deliberate radius stratification:

### Geometric Rules
- **Cards & Surfaces:** Exactly `24px` border radius (`rounded-xl` equivalent). This applies to query cards, dialog modules, transcription sheets, and floating overlays.
- **Controls & Form Elements:** Exactly `16px` border radius (`rounded-lg` equivalent). Applied to primary/secondary buttons, input bars, and selectable list row containers.
- **Chips, Pills, & Voice Indicators:** Fully rounded pill-shapes (`border-radius: 9999px`). Applied to active voice state badges, quick-reply tags, and status lozenges.
- **Dividers & Outlines:** Structural borders are fixed at `1px solid #DDE1FA`.

## Components

### Botones (Buttons)
- **Primary:** Background `#3F55D6`, text `#FFFFFF`, radius `16px`, height 52px, padding `0 24px`. Typography `label-lg` (Nunito 600). No gradient; active state darkens flat to `#3244B0`.
- **Secondary / Subtle:** Background `#E6E9FF`, text `#3F55D6`, radius `16px`, height 52px, no shadow. Active state shifts to `#D8DCFE`.
- **Voice Action Button (FAB):** Central floating trigger, diameter 68×68px, background `#3F55D6`, icon `#FFFFFF`, radius 9999px. Box shadow: `0 8px 24px rgba(63, 85, 214, 0.24)`.

### Chips & Badges de Estado (Chips & Status Badges)
- **State Badges:** Height 32px, radius 9999px (pill), horizontal padding 14px. Background is a 12% tint of the active state color, text matches the solid state color at 600 weight.
- **Suggestion Chips:** Height 36px, radius 9999px, background `#FFFFFF`, border `1px solid #DDE1FA`, text `#1B1F3B`. Touch target 44px minimum via invisible padding.

### Tarjetas (Cards)
- **Conversation & Utility Cards:** Background `#FFFFFF`, border `1px solid #DDE1FA`, radius `24px`, shadow `0 8px 24px rgba(63, 85, 214, 0.08)`. Internal padding `20px` or `24px`.

### Campos de Entrada (Input Fields)
- **Voice / Text Entry Bar:** Height 56px, background `#FFFFFF`, border `1px solid #DDE1FA`, radius `16px`, text `#1B1F3B`. Placeholder in `#5A6088`. Focus state introduces a flat `2px solid #3F55D6` with no glow.

### Controles de Selección (Checkboxes & Radios)
- **Radio / Check:** 24×24px container (with 44×44px touch envelope). Inactive border `2px solid #DDE1FA`, background `#FFFFFF`. Active state uses solid fill (`#3F55D6`) with a centered `#FFFFFF` check or dot. Radius for checkboxes is `8px`; radios are full circle (`9999px`).

### Listas (Lists)
- **Settings & History Items:** Inset rows on white cards. Items separated by `1px solid #F6F7FF`. Height 56px minimum. Label text in `#1B1F3B` (Nunito 600), auxiliary meta text in `#5A6088` (Nunito 400).