# Khozna Design System & Airbnb-Inspired UI/UX Standards

This document defines the visual design language, micro-interaction standards, and UI guidelines for the Khozna platform. All UI components (Flutter Mobile/Web & React Admin Dashboard) must adhere to these principles.

---

## 1. Design Philosophy: Airbnb-Inspired Elegance

Khozna's visual identity is modeled after modern, world-class real estate platforms like **Airbnb**:

- **Subtle & Tactile**: No loud, flashy, or aggressive animations/hover effects. Every interaction should feel smooth, subtle, and natural.
- **Elevation & Depth**: Use soft, diffuse drop shadows with low opacity (e.g. `Black12` with blur radius 10–16 and spread radius 0–2) rather than heavy dark shadows.
- **Spatial Whitespace**: Clean padding (16px / 24px grid) giving content breathing room.
- **Pill & Curved Shapes**:
  - Buttons & Inputs: Pill-shaped (`BorderRadius.circular(50)`).
  - Cards & Containers: Rounded corners (`BorderRadius.circular(16)`).

---

## 2. Button & Micro-Interaction Rules

### 🚫 DO NOT DO:
- Over-the-top flashy hover effects (aggressive color shifting, giant scale-ups, or neon glow effects).
- Dark, harsh drop shadows under buttons or cards.
- Heavy border strokes on default states.

### ✅ DO (Airbnb Style):
- **Subtle Tactile Feedback**: Micro-scale effect on press (`scale: 0.98`) or slight elevation increase on hover (`elevation: 2` to `elevation: 4`).
- **Smooth Transitions**: Fast, subtle transition duration (150ms – 200ms with `Curves.easeInOut`).
- **Clean Contrast**: Primary action buttons use solid brand color with crisp white text. Secondary action buttons use subtle outline or soft neutral background (`#F7F7F7`).

---

## 3. Typography & Color Palette

- **Primary Brand Color**: Refined Deep Slate / Khozna Blue
- **Background Neutral**: Pure White (`#FFFFFF`) & Soft Warm Grey (`#F7F7F7`)
- **Text Hierarchy**:
  - Headings: Plus Jakarta Sans / Zen Antique (`Bold` or `SemiBold`)
  - Body & Prices: Inter / Mukta (`Regular` or `Medium`)
  - Price Vector: Custom Nepalese Rupee SVG vector (`assets/icons/vector of ruppes.svg`)

---

## 4. UI Checklist for AI & Developers

Before shipping any new screen or component, verify:
- [ ] Is the shadow soft and natural (low opacity, wide blur)?
- [ ] Is the button press animation subtle (150ms, micro-scale)?
- [ ] Are prices formatted with the custom Rupee SVG icon?
- [ ] Does the page layout feel spacious, clean, and Airbnb-like?
