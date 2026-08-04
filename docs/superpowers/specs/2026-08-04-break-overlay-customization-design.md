# Break Overlay Customization Design Specification

**Date:** August 4, 2026  
**Author:** Design Session  
**Status:** Approved

---

## 1. Overview

This specification describes the design for customizable, personalizable break overlay screens in W8ASec. The feature transforms the current full-screen black overlay into a flexible, visually pleasing experience where users can:

- Customize the background appearance (blur intensity, color, or solid fill)
- Personalize the countdown timer text, font, size, and color
- Reposition and resize the timer on screen
- Configure progress indicator style and appearance
- Inherit system accent color by default

**Philosophy:** The break overlay should feel less like a punishment and more like a well-being focus, while remaining simple by default but fully customizable for power users.

---

## 2. Architecture

### 2.1 Two-Component System

**Component A: Customization UI**
- Location: Settings app → "Break Customization" option
- Type: Full-screen preview with floating control panel
- Purpose: Allow users to design their break overlay
- Interaction: Non-intrusive (happens in settings, not during breaks)

**Component B: Break Overlay**
- Location: Triggered when break timer activates
- Type: Full-screen, read-only display
- Purpose: Show the customized break experience during actual breaks
- Interaction: Spacebar to skip (existing behavior retained)

### 2.2 Data Persistence

All customization settings stored in `@AppStorage`:

```
breakOverlay_backgroundStyle: String  // "blur", "solid", "glass"
breakOverlay_blurIntensity: Double    // 0.0 to 1.0
breakOverlay_backgroundColor: Color   // User's chosen color
breakOverlay_countdownFont: String    // Font name
breakOverlay_countdownSize: Double    // Font size
breakOverlay_countdownColor: Color    // Text color
breakOverlay_countdownPosition: CGPoint // X, Y on screen
breakOverlay_customMessage: String    // "Time to take a break" or custom
breakOverlay_messageFont: String      // Font for message
breakOverlay_messageColor: Color      // Text color for message
breakOverlay_progressBarStyle: String // "bar", "dualBar", "circular"
breakOverlay_progressBarThickness: Double // 1.0 to 3.0
breakOverlay_progressBarColor: Color  // Color or inherit countdown
```

---

## 3. Customization UI (Settings Screen)

### 3.1 Floating Control Panel

**Visual Design:**
- **Dimensions:** ~280px wide × ~440px tall
- **Position:** Floats in corner, user can reposition
- **Background:** Liquid Glass effect (`.glassBackgroundEffect`)
- **Visual language:** Icon-driven, no text labels (except "Done")

**Panel Layout:**

#### Header
```
┌──────────────────────────┐
│  ⊕        Customize       │
└──────────────────────────┘
```
- Minimize/close toggle (⊕)
- Title text "Customize"

#### Background Style Selector
```
Background Style
[░ glyph] [□] [◇]
```
- **Three options:** Blur | Solid | Glass
- **Visual indicators:**
  - Blur: gradient glyph (fading lines)
  - Solid: solid square
  - Glass: crystal/faceted glyph
- **Interaction:** Toggle between styles (single choice)

#### Blur Intensity Slider
```
Blur Intensity Slider
▓▓▓▓▒▒▒▒░░░░░░░░
(faint blur ← → intense)
```
- **Range:** 0.0 (subtle) to 1.0 (heavy blur)
- **Visual:** Gradient background (dark → light) communicates intensity
- **Active only when:** Background style = "blur"
- **Behavior:** Live preview updates as user drags

#### Color Palette Grid
```
Color Palette
⬤ ⚪ ◯ ◎ ◆ ◆
◆ ◇ ● ◐ ◑ ●

[+] More Colors
```
- **Grid:** 6 curated system colors + system accent color as default
- **Color selection:** Tap color circle to select
- **"More Colors" button:** Expands to full system color picker + custom color picker
- **Default:** System Mac accent color (inherited from System Preferences)
- **Applies to:** Background when style = "solid" or "glass"

#### Progress Bar Style Selector
```
Progress Bar Style
[─────] [━━━━] [◯◯◯]
  Bar    DualBar  Circular
```
- **Three options:** Horizontal bar | Dual bar | Circular
- **Visual icons:** Show each style visually
- **Interaction:** Single choice toggle

#### Progress Bar Thickness Slider
```
Thickness
[─] [──] [───]
```
- **Visual:** Three shape examples (thin | medium | thick)
- **Range:** 1.0 to 3.0 pt
- **Applies to:** All progress bar styles

#### Done Button
```
┌──────────────────┐
│   ✓ Done        │
└──────────────────┘
```
- **Style:** Prominent button with text "Done"
- **Action:** Saves all customization settings, closes customization UI
- **Behavior:** Returns to Settings screen
- **Keyboard:** Enter key as default action

### 3.2 Preview Area

**Full-screen break overlay preview displayed behind floating panel:**

#### Visual Composition
- **Background:** Blurred desktop (using selected blur intensity + color)
- **Countdown timer:** Displays selected font, size, color; positioned where user dragged it
- **Message text:** "Time to take a break" (or custom text) above countdown
- **Progress indicator:** Shows below countdown in selected style

#### Interactivity

**Countdown Timer Element:**
- **Click action:** Opens inline editor to customize:
  - Font selection (6 curated + "More Fonts" button)
  - Font size (slider or stepper, 12pt–72pt)
  - Text color (color picker, inherits background color by default)
- **Drag action:** Reposition timer on screen (saves position)
- **Resize action:** Corner drag handles to resize text

**Message Text Element:**
- **Click action:** Opens text editor to customize:
  - Custom message (text input, default: "Time to take a break")
  - Font selection
  - Text color
- **Inherits:** Position fixed above countdown, alignment centered

**Progress Indicator:**
- **Position:** Below countdown timer, centered
- **Not interactive:** Style/color configured only in floating panel

#### Live Preview Feedback
- All changes to floating panel controls update preview immediately
- Countdown timer shows as draggable/resizable when preview is active
- Hover states show drag handles and edit affordances

---

## 4. Font Customization

### 4.1 Font Selection Strategy

**Default fonts (curated set of 6):**
1. San Francisco (system default)
2. Helvetica Neue
3. Courier New
4. Georgia
5. Menlo
6. Optima

**"More Fonts" option:**
- Expands to show all system fonts
- Searchable list
- Shows font preview
- Selects from any installed font (including user-installed fonts)

### 4.2 Font Application

- **Countdown timer:** Customizable font independently
- **Message text:** Customizable font independently
- **Progress bar:** Uses system font (not customizable)

---

## 5. Color System

### 5.1 Default Color Behavior

**Without customization:**
- Countdown text color: Inherits system Mac accent color
- Message text color: Inherits system Mac accent color
- Progress bar color: Inherits countdown text color
- Background: If "solid" or "glass" selected, uses system accent color

**Rationale:** Respects user's system appearance settings, feels native to macOS.

### 5.2 Custom Color Selection

- **Color grid:** Quick access to 6 curated colors
- **More Colors button:** Full system color picker + custom color picker
- **Apply granularly:** Each text element can have independent color

---

## 6. Break Overlay Display (During Breaks)

### 6.1 Non-Interactive Display

When a break is triggered, the overlay shows:

- **Blurred background** (using customized blur intensity and color)
- **Countdown timer** (using customized font, size, color, position)
- **"Time to take a break" message** (or custom text, using customized font, color)
- **Progress indicator** (using customized style and thickness)
- **"Force Break Mode" status** (if enabled, grouped with countdown timer)

### 6.2 Behavior

- **Read-only:** No editing during breaks
- **Spacebar to skip:** Existing behavior retained (hold 2 seconds)
- **Auto-dismiss:** When timer reaches zero
- **Non-interactive elements:** Background, text, progress bar are display-only

---

## 7. Apple Design Guidelines Integration

### 7.1 Visual Language

- **Liquid Glass background:** Uses `.glassBackgroundEffect` (regular variant for text legibility)
- **System colors:** Respects Dark Mode and Always-On display
- **Accent color:** Inherits from System Preferences → Appearance
- **Compact design:** Icons and visual shapes communicate without text labels (Apple's pattern from lock screen, avatar customization)

### 7.2 Customization Patterns

- **Visual-first controls:** Color grids, gradient sliders, icon toggles communicate meaning
- **Progressive disclosure:** "More Fonts" and "More Colors" buttons hide advanced options
- **Direct manipulation:** Click-to-edit and drag-to-reposition follow macOS conventions
- **Live preview:** Immediate visual feedback during customization

### 7.3 Accessibility

- **Text labels:** "Done" button has clear text
- **Font sizes:** Customizable up to 72pt (respects Dynamic Type principles)
- **Color contrast:** Preview updates ensure readability
- **Drag handles:** Visual affordances show what's interactive

---

## 8. Interaction Flow

### 8.1 User Journey: First-Time Customization

1. Open Settings app
2. Navigate to "Break Customization" section
3. Full-screen preview + floating panel appear
4. User adjusts background style and blur (floating panel)
5. User clicks countdown timer to customize text/font/color
6. User drags timer to reposition
7. User clicks message text to customize
8. User adjusts progress bar style (floating panel)
9. User clicks "Done"
10. Customization saved, settings close
11. Next break uses customized overlay

### 8.2 Subsequent Customizations

1. Settings → "Break Customization"
2. Loads previous customization state
3. User makes adjustments
4. Clicks "Done" to save

### 8.3 Reset to Defaults

- **Option (future):** Settings → "Reset Break Overlay" button
- **Behavior:** Resets to black background, white system-font timer, circular progress

---

## 9. Technical Considerations

### 9.1 SwiftUI Implementation

- **Floating panel:** `NSPanel` (AppKit) or `FloatingPanel` pattern in SwiftUI
- **Dragging:** `DragGesture` with coordinate space tracking
- **Resizing:** `MagnifyGesture` or corner-handle drag detection
- **Live preview:** State binding between panel controls and preview view
- **Glass effect:** `.glassBackgroundEffect(displayMode: .always)`
- **Color picker:** `ColorPicker` SwiftUI control

### 9.2 Settings Persistence

- All customization stored in `@AppStorage`
- Changes apply immediately to next break
- No network sync required

### 9.3 Accessibility

- VoiceOver support for all controls
- Keyboard navigation (Tab, Enter)
- High contrast mode support (System Preferences → Accessibility)
- Always-On display optimization (if applicable to overlay)

---

## 10. Edge Cases & Constraints

### 10.1 Edge Cases

**Q: What if user drags timer outside visible area?**  
A: Clamp position to screen bounds; prevent off-screen placement.

**Q: What if selected font is not installed?**  
A: Fall back to system default (San Francisco); show notification.

**Q: What if custom message is very long?**  
A: Text wraps or reduces size; preview updates to show actual appearance.

**Q: What if blur intensity is 0 and background is solid?**  
A: No blur applied; solid color displays (user sees selected color clearly).

### 10.2 Constraints

- **Customization UI:** Only accessible from Settings (not during breaks)
- **Break overlay:** Always full-screen, always covers other content
- **Font selection:** Limited to system-installed fonts
- **Progress bar:** Cannot be hidden (always displays, only style changes)
- **Color:** Cannot be fully transparent (requires contrast for readability)

---

## 11. Success Criteria

✅ Users can customize background appearance (blur, color, style)  
✅ Users can personalize countdown timer text, font, color, size, position  
✅ Users can customize message text above countdown  
✅ Users can adjust progress indicator style and thickness  
✅ System accent color is respected by default  
✅ Customization is discoverable in Settings  
✅ Live preview updates immediately as changes are made  
✅ All settings persist across app restarts  
✅ Break overlay displays customization during actual breaks  
✅ Spacebar skip behavior is retained  
✅ Design feels less punitive, more well-being focused  

---

## 12. Future Enhancements (Out of Scope)

- Custom background images (Apple Intelligence integration)
- Animated progress bars
- Sound customization for break reminders
- Customizable dismiss shortcut
- Per-break-time customization profiles
- Export/import customization presets
- Accessibility: High contrast mode variants

---

## Appendix: Visual Reference

### A.1 Floating Panel Layout (ASCII)

```
┌──────────────────────────┐
│  ⊕        Customize       │  Header
├──────────────────────────┤
│                          │
│  [░] [□] [◇]            │  Background style toggle
│                          │
│  Blur Intensity          │  Slider (active if blur selected)
│  ▓▓▓▓▒▒▒▒░░░░░░░░      │
│                          │
│  ⬤ ⚪ ◯ ◎ ◆ ◆          │  Color grid (6 + accent)
│  ◆ ◇ ● ◐ ◑ ●          │
│                          │
│  [+] More Colors        │  Expansion button
│                          │
│  [─────] [━━━━] [◯◯◯]  │  Progress bar style
│                          │
│  [─] [──] [───]         │  Thickness slider
│                          │
│      [ ✓ Done ]         │  Primary action
└──────────────────────────┘
```

### A.2 Preview Layout (During Customization)

```
╔══════════════════════════════════════╗
║                                      ║
║       (Blurred Desktop Background)   ║
║                                      ║
║        Time to take a break          ║
║              5:00                    ║  ← Draggable
║                                      ║
║          [====▮════]                 ║  ← Progress indicator
║                                      ║
║  ┌──────────────────────────┐       ║
║  │  ⊕        Customize       │       ║
║  │  [░] [□] [◇]            │       ║  ← Floating panel
║  │  ▓▓▓▓▒▒▒▒░░░░░░░░      │       ║     (right side)
║  │  ...                     │       ║
║  │      [ ✓ Done ]         │       ║
║  └──────────────────────────┘       ║
║                                      ║
╚══════════════════════════════════════╝
```

---

## Document History

| Date | Author | Status | Notes |
|------|--------|--------|-------|
| 2026-08-04 | Design Session | Approved | Initial specification |

