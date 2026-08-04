# Break Overlay Customization Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build a customizable break overlay experience where users can personalize background appearance, countdown timer, and progress indicator through a Settings screen with floating panel UI and live preview.

**Architecture:** Two-phase approach: (1) Data model + Settings entry point, (2) Floating panel with visual-first controls (icons, no labels), (3) Interactive preview with draggable timer, (4) Integration into BreakOverlayView. Settings stored in `@AppStorage` for persistence. Live preview updates in real-time as user adjusts controls.

**Tech Stack:** SwiftUI, AppKit (NSPanel for floating panel), @AppStorage for persistence, macOS 14+ (Liquid Glass support).

## Global Constraints

- macOS 14+ (Liquid Glass effects required)
- All settings use `@AppStorage` keys prefixed with `breakOverlay_`
- Floating panel dimensions: ~280px wide × ~440px tall
- Font selection: 6 curated system fonts + "More Fonts" for system fonts
- Color grid: 6 curated colors + system accent color as default
- Progress bar always visible (not optional to hide)
- Position bounds: Clamp timer to screen edges (no off-screen placement)
- Break overlay remains read-only during breaks (no editing)
- Spacebar skip behavior unchanged (existing 2-second hold)

---

## Phase 1: Data Model & Persistence

### Task 1: Create BreakOverlayCustomizationSettings data model

**Files:**
- Create: `W8ASec/BreakOverlay/BreakOverlayCustomizationSettings.swift`

**Interfaces:**
- Produces: `BreakOverlayCustomizationSettings` struct with all @AppStorage properties

**Steps:**

- [ ] **Step 1: Write struct definition with @AppStorage properties**

Create the file with this content:

```swift
import SwiftUI

struct BreakOverlayCustomizationSettings {
    @AppStorage("breakOverlay_backgroundStyle") var backgroundStyle: String = "blur"
    @AppStorage("breakOverlay_blurIntensity") var blurIntensity: Double = 0.7
    @AppStorage("breakOverlay_backgroundColor") var backgroundColor: Color = .accentColor
    
    @AppStorage("breakOverlay_countdownFont") var countdownFont: String = "San Francisco"
    @AppStorage("breakOverlay_countdownSize") var countdownSize: Double = 60
    @AppStorage("breakOverlay_countdownColor") var countdownColor: Color = .accentColor
    @AppStorage("breakOverlay_countdownPositionX") var countdownPositionX: Double = 0.5
    @AppStorage("breakOverlay_countdownPositionY") var countdownPositionY: Double = 0.5
    
    @AppStorage("breakOverlay_customMessage") var customMessage: String = "Time to take a break"
    @AppStorage("breakOverlay_messageFont") var messageFont: String = "San Francisco"
    @AppStorage("breakOverlay_messageColor") var messageColor: Color = .accentColor
    
    @AppStorage("breakOverlay_progressBarStyle") var progressBarStyle: String = "bar"
    @AppStorage("breakOverlay_progressBarThickness") var progressBarThickness: Double = 2.0
    @AppStorage("breakOverlay_progressBarColor") var progressBarColor: Color = .accentColor
    
    // MARK: - Helper Methods
    
    var countdownPosition: CGPoint {
        get { CGPoint(x: countdownPositionX, y: countdownPositionY) }
        set {
            countdownPositionX = newValue.x
            countdownPositionY = newValue.y
        }
    }
    
    var backgroundStyleEnum: BackgroundStyle {
        BackgroundStyle(rawValue: backgroundStyle) ?? .blur
    }
    
    var progressBarStyleEnum: ProgressBarStyle {
        ProgressBarStyle(rawValue: progressBarStyle) ?? .bar
    }
    
    enum BackgroundStyle: String, CaseIterable {
        case blur = "blur"
        case solid = "solid"
        case glass = "glass"
    }
    
    enum ProgressBarStyle: String, CaseIterable {
        case bar = "bar"
        case dualBar = "dualBar"
        case circular = "circular"
    }
}
```

- [ ] **Step 2: Compile to verify no syntax errors**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | head -20`
Expected: No errors related to BreakOverlayCustomizationSettings

- [ ] **Step 3: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationSettings.swift
git commit -m "feat: add BreakOverlayCustomizationSettings data model with @AppStorage"
```

---

## Phase 2: Settings Integration

### Task 2: Add "Break Customization" entry point to Settings

**Files:**
- Modify: `W8ASec/Settings/SettingsView.swift`
- Create: `W8ASec/Settings/BreakCustomizationSettingsView.swift`

**Interfaces:**
- Consumes: `BreakOverlayCustomizationSettings`
- Produces: `BreakCustomizationSettingsView` (navigation target)

**Steps:**

- [ ] **Step 1: Create BreakCustomizationSettingsView stub**

Create file `W8ASec/Settings/BreakCustomizationSettingsView.swift`:

```swift
import SwiftUI

struct BreakCustomizationSettingsView: View {
    @State private var settings = BreakOverlayCustomizationSettings()
    
    var body: some View {
        ZStack {
            Color.gray.opacity(0.1).ignoresSafeArea()
            
            VStack {
                Text("Break Customization")
                    .font(.title2)
                    .padding()
                
                Text("(Customization UI will go here)")
                    .foregroundColor(.gray)
                
                Spacer()
            }
            .padding()
        }
    }
}

#Preview {
    BreakCustomizationSettingsView()
}
```

- [ ] **Step 2: Add navigation to SettingsView**

Open `W8ASec/Settings/SettingsView.swift` and find the section where break settings are displayed. Add this before the existing "Force Break Mode" toggle:

```swift
Section("Break Appearance") {
    NavigationLink(destination: BreakCustomizationSettingsView()) {
        Label("Customize Break Overlay", systemImage: "paintbrush")
    }
}
```

- [ ] **Step 3: Verify navigation compiles**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -10`
Expected: No errors

- [ ] **Step 4: Commit**

```bash
git add W8ASec/Settings/BreakCustomizationSettingsView.swift W8ASec/Settings/SettingsView.swift
git commit -m "feat: add Break Customization navigation entry in Settings"
```

---

## Phase 3: Floating Panel Foundation

### Task 3: Create BreakOverlayCustomizationPanel floating panel view

**Files:**
- Create: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`

**Interfaces:**
- Consumes: `Binding<BreakOverlayCustomizationSettings>`
- Produces: `BreakOverlayCustomizationPanel` view

**Steps:**

- [ ] **Step 1: Write floating panel view structure**

Create file `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`:

```swift
import SwiftUI

struct BreakOverlayCustomizationPanel: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @State private var isExpanded = true
    
    var body: some View {
        VStack(spacing: 16) {
            // Header
            HStack {
                Button(action: { isExpanded.toggle() }) {
                    Image(systemName: isExpanded ? "minus.circle" : "plus.circle")
                        .font(.system(size: 14))
                }
                .buttonStyle(.plain)
                
                Text("Customize")
                    .font(.system(size: 13, weight: .semibold))
                
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            
            if isExpanded {
                // Background Style Selector (placeholder)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Background")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)
                    
                    HStack(spacing: 8) {
                        Text("[Background controls will go here]")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)
                
                // Progress Bar Controls (placeholder)
                VStack(alignment: .leading, spacing: 8) {
                    Text("Progress Bar")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundColor(.gray)
                    
                    HStack(spacing: 8) {
                        Text("[Progress bar controls will go here]")
                            .font(.system(size: 10))
                            .foregroundColor(.gray)
                    }
                }
                .padding(12)
                .background(Color(.controlBackgroundColor))
                .cornerRadius(6)
                
                // Done Button
                Button(action: {}) {
                    HStack {
                        Image(systemName: "checkmark.circle.fill")
                        Text("Done")
                    }
                    .font(.system(size: 13, weight: .semibold))
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .foregroundColor(.white)
                    .background(Color.accentColor)
                    .cornerRadius(6)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(12)
        .background(Color(.controlBackgroundColor))
        .cornerRadius(8)
        .frame(width: 280)
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayCustomizationPanel(settings: $settings)
}
```

- [ ] **Step 2: Verify view compiles and previews**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 3: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: create BreakOverlayCustomizationPanel floating panel scaffold"
```

---

## Phase 4: Preview Area Foundation

### Task 4: Create BreakOverlayPreviewView with blurred background

**Files:**
- Create: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: `Binding<BreakOverlayCustomizationSettings>`
- Produces: `BreakOverlayPreviewView` view

**Steps:**

- [ ] **Step 1: Write preview view with background rendering**

Create file `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`:

```swift
import SwiftUI

struct BreakOverlayPreviewView: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    
    var body: some View {
        ZStack {
            // Background layer
            backgroundView()
            
            VStack {
                Text("Preview")
                    .font(.headline)
                    .foregroundColor(.white)
                    .padding()
                
                Spacer()
                
                // Message text (placeholder)
                Text(settings.customMessage)
                    .font(.system(size: 18))
                    .foregroundColor(settings.messageColor)
                
                // Countdown timer (placeholder)
                Text("5:00")
                    .font(.system(size: 60, weight: .bold, design: .monospaced))
                    .foregroundColor(settings.countdownColor)
                
                // Progress bar (placeholder)
                ProgressView(value: 0.5)
                    .tint(settings.progressBarColor)
                    .padding(40)
                
                Spacer()
            }
        }
        .ignoresSafeArea()
    }
    
    @ViewBuilder
    private func backgroundView() -> some View {
        switch settings.backgroundStyleEnum {
        case .blur:
            BlurredBackgroundView(intensity: settings.blurIntensity, color: settings.backgroundColor)
        case .solid:
            settings.backgroundColor
                .ignoresSafeArea()
        case .glass:
            settings.backgroundColor
                .opacity(0.3)
                .ignoresSafeArea()
        }
    }
}

struct BlurredBackgroundView: View {
    let intensity: Double
    let color: Color
    
    var body: some View {
        ZStack {
            Image(.systemBackground)
                .resizable()
                .scaledToFill()
                .blur(radius: CGFloat(intensity * 20))
            
            color
                .opacity(intensity * 0.3)
                .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayPreviewView(settings: $settings)
}
```

- [ ] **Step 2: Fix image reference (use actual system background or solid color)**

Replace `Image(.systemBackground)` with `Color(.windowBackgroundColor)` since we're showing a preview:

```swift
struct BlurredBackgroundView: View {
    let intensity: Double
    let color: Color
    
    var body: some View {
        ZStack {
            Color(.windowBackgroundColor)
                .blur(radius: CGFloat(intensity * 20))
            
            color
                .opacity(intensity * 0.3)
                .ignoresSafeArea()
        }
        .ignoresSafeArea()
    }
}
```

- [ ] **Step 3: Verify view compiles**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: create BreakOverlayPreviewView with background rendering"
```

---

## Phase 5: Floating Panel - Background Controls

### Task 5: Implement background style toggle (Blur/Solid/Glass)

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`
- Create: `W8ASec/BreakOverlay/Components/BreakOverlayBackgroundStylePicker.swift`

**Interfaces:**
- Consumes: `Binding<String>` (backgroundStyle)
- Produces: `BreakOverlayBackgroundStylePicker` view component

**Steps:**

- [ ] **Step 1: Create background style picker component**

Create file `W8ASec/BreakOverlay/Components/BreakOverlayBackgroundStylePicker.swift`:

```swift
import SwiftUI

struct BreakOverlayBackgroundStylePicker: View {
    @Binding var selectedStyle: String
    
    let styles = BreakOverlayCustomizationSettings.BackgroundStyle.allCases
    
    var body: some View {
        HStack(spacing: 12) {
            ForEach(styles, id: \.rawValue) { style in
                Button(action: { selectedStyle = style.rawValue }) {
                    styleIcon(for: style)
                        .font(.system(size: 20))
                        .frame(width: 40, height: 40)
                        .background(selectedStyle == style.rawValue ? Color.accentColor.opacity(0.2) : Color.clear)
                        .border(selectedStyle == style.rawValue ? Color.accentColor : Color.clear, width: 2)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help(style.rawValue.capitalized)
            }
            Spacer()
        }
    }
    
    @ViewBuilder
    private func styleIcon(for style: BreakOverlayCustomizationSettings.BackgroundStyle) -> some View {
        switch style {
        case .blur:
            Image(systemName: "drop.circle.fill")
                .foregroundColor(.blue)
        case .solid:
            Image(systemName: "square.fill")
                .foregroundColor(.gray)
        case .glass:
            Image(systemName: "hexagon.fill")
                .foregroundColor(.cyan)
        }
    }
}

#Preview {
    @State var style = "blur"
    return BreakOverlayBackgroundStylePicker(selectedStyle: $style)
        .padding()
}
```

- [ ] **Step 2: Update BreakOverlayCustomizationPanel to use style picker**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift` and replace the "Background controls will go here" section:

```swift
// Background Style Selector
VStack(alignment: .leading, spacing: 8) {
    Text("Background")
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.gray)
    
    BreakOverlayBackgroundStylePicker(selectedStyle: $settings.backgroundStyle)
}
.padding(12)
.background(Color(.controlBackgroundColor))
.cornerRadius(6)
```

- [ ] **Step 3: Verify both files compile**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/Components/BreakOverlayBackgroundStylePicker.swift W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: implement background style toggle (Blur/Solid/Glass)"
```

---

### Task 6: Implement blur intensity slider

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`

**Interfaces:**
- Consumes: `Binding<Double>` (blurIntensity), `Binding<String>` (backgroundStyle)
- Produces: Updated panel with blur slider

**Steps:**

- [ ] **Step 1: Add blur intensity slider to panel**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`. After the background style picker section, add:

```swift
if settings.backgroundStyle == "blur" {
    VStack(alignment: .leading, spacing: 8) {
        HStack {
            Text("Blur")
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(.gray)
            
            Spacer()
            
            Text(String(format: "%.0f%%", settings.blurIntensity * 100))
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.gray)
        }
        
        Slider(value: $settings.blurIntensity, in: 0.0...1.0)
            .tint(.accentColor)
    }
    .padding(12)
    .background(
        LinearGradient(
            gradient: Gradient(colors: [
                Color.black.opacity(0.3),
                Color.clear
            ]),
            startPoint: .leading,
            endPoint: .trailing
        )
    )
    .cornerRadius(6)
}
```

- [ ] **Step 2: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 3: Test preview shows/hides slider based on blur selection**

Run preview and toggle between blur and solid - slider should appear/disappear

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: add blur intensity slider (visible when blur style selected)"
```

---

### Task 7: Implement color palette grid

**Files:**
- Create: `W8ASec/BreakOverlay/Components/BreakOverlayColorPalette.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`

**Interfaces:**
- Consumes: `Binding<Color>` (backgroundColor)
- Produces: `BreakOverlayColorPalette` component

**Steps:**

- [ ] **Step 1: Create color palette component**

Create file `W8ASec/BreakOverlay/Components/BreakOverlayColorPalette.swift`:

```swift
import SwiftUI

struct BreakOverlayColorPalette: View {
    @Binding var selectedColor: Color
    @State private var showMoreColors = false
    
    let curatedColors: [Color] = [
        .red,
        .orange,
        .yellow,
        .green,
        .blue,
        .purple
    ]
    
    var body: some View {
        VStack(spacing: 12) {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8), GridItem(.flexible(), spacing: 8)], spacing: 8) {
                ForEach(curatedColors, id: \.self) { color in
                    Button(action: { selectedColor = color }) {
                        Circle()
                            .fill(color)
                            .frame(height: 36)
                            .overlay(
                                Circle()
                                    .stroke(Color.white, lineWidth: isSelected(color) ? 3 : 0)
                            )
                    }
                    .buttonStyle(.plain)
                }
            }
            
            Button(action: { showMoreColors.toggle() }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("More Colors")
                }
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.accentColor)
            }
            .buttonStyle(.plain)
            
            if showMoreColors {
                ColorPicker("Custom Color", selection: $selectedColor)
                    .font(.system(size: 12))
            }
        }
    }
    
    private func isSelected(_ color: Color) -> Bool {
        // Simple comparison - in production might need more sophisticated logic
        selectedColor == color
    }
}

#Preview {
    @State var color = Color.red
    return BreakOverlayColorPalette(selectedColor: $color)
        .padding()
}
```

- [ ] **Step 2: Add color palette to panel**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift` and add this section after the blur slider:

```swift
// Color Palette
VStack(alignment: .leading, spacing: 8) {
    Text("Color")
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.gray)
    
    BreakOverlayColorPalette(selectedColor: $settings.backgroundColor)
}
.padding(12)
.background(Color(.controlBackgroundColor))
.cornerRadius(6)
```

- [ ] **Step 3: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/Components/BreakOverlayColorPalette.swift W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: add color palette grid with 6 curated colors and More Colors picker"
```

---

## Phase 6: Floating Panel - Progress Bar Controls

### Task 8: Implement progress bar style selector

**Files:**
- Create: `W8ASec/BreakOverlay/Components/BreakOverlayProgressBarStylePicker.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`

**Interfaces:**
- Consumes: `Binding<String>` (progressBarStyle)
- Produces: `BreakOverlayProgressBarStylePicker` component

**Steps:**

- [ ] **Step 1: Create progress bar style picker**

Create file `W8ASec/BreakOverlay/Components/BreakOverlayProgressBarStylePicker.swift`:

```swift
import SwiftUI

struct BreakOverlayProgressBarStylePicker: View {
    @Binding var selectedStyle: String
    
    let styles = BreakOverlayCustomizationSettings.ProgressBarStyle.allCases
    
    var body: some View {
        HStack(spacing: 12) {
            ForEach(styles, id: \.rawValue) { style in
                Button(action: { selectedStyle = style.rawValue }) {
                    progressBarPreview(for: style)
                        .frame(maxWidth: .infinity)
                        .frame(height: 40)
                        .background(selectedStyle == style.rawValue ? Color.accentColor.opacity(0.2) : Color.clear)
                        .border(selectedStyle == style.rawValue ? Color.accentColor : Color.clear, width: 2)
                        .cornerRadius(6)
                }
                .buttonStyle(.plain)
                .help(style.rawValue.capitalized)
            }
        }
    }
    
    @ViewBuilder
    private func progressBarPreview(for style: BreakOverlayCustomizationSettings.ProgressBarStyle) -> some View {
        VStack(alignment: .center, spacing: 4) {
            switch style {
            case .bar:
                RoundedRectangle(cornerRadius: 2)
                    .fill(Color.accentColor)
                    .frame(height: 4)
                    .padding(.horizontal, 8)
                
            case .dualBar:
                HStack(spacing: 4) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(height: 4)
                    
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.accentColor)
                        .frame(height: 4)
                }
                .padding(.horizontal, 8)
                
            case .circular:
                ZStack {
                    Circle()
                        .stroke(Color.gray.opacity(0.3), lineWidth: 2)
                    
                    Circle()
                        .trim(from: 0, to: 0.6)
                        .stroke(Color.accentColor, lineWidth: 2)
                        .rotationEffect(.degrees(-90))
                }
                .frame(width: 24, height: 24)
            }
            
            Text(style.rawValue.capitalized)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(.gray)
        }
    }
}

#Preview {
    @State var style = "bar"
    return BreakOverlayProgressBarStylePicker(selectedStyle: $style)
        .padding()
}
```

- [ ] **Step 2: Add progress bar style picker to panel**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`. Replace the "Progress bar controls will go here" section:

```swift
// Progress Bar Style Selector
VStack(alignment: .leading, spacing: 8) {
    Text("Progress Bar Style")
        .font(.system(size: 11, weight: .semibold))
        .foregroundColor(.gray)
    
    BreakOverlayProgressBarStylePicker(selectedStyle: $settings.progressBarStyle)
}
.padding(12)
.background(Color(.controlBackgroundColor))
.cornerRadius(6)
```

- [ ] **Step 3: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/Components/BreakOverlayProgressBarStylePicker.swift W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: add progress bar style selector (Bar/DualBar/Circular)"
```

---

### Task 9: Implement progress bar thickness slider

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`

**Interfaces:**
- Consumes: `Binding<Double>` (progressBarThickness)
- Produces: Updated panel with thickness slider

**Steps:**

- [ ] **Step 1: Add thickness slider after progress bar style picker**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift` and add after the style picker section:

```swift
// Progress Bar Thickness
VStack(alignment: .leading, spacing: 8) {
    HStack {
        Text("Thickness")
            .font(.system(size: 11, weight: .semibold))
            .foregroundColor(.gray)
        
        Spacer()
        
        HStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 0.5)
                .fill(Color.gray)
                .frame(width: 8, height: CGFloat(settings.progressBarThickness * 2))
        }
        .frame(width: 20)
    }
    
    Slider(value: $settings.progressBarThickness, in: 1.0...3.0)
        .tint(.accentColor)
}
.padding(12)
.background(Color(.controlBackgroundColor))
.cornerRadius(6)
```

- [ ] **Step 2: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 3: Test slider updates visual preview**

Run preview and drag thickness slider - should see visual bar thickness change

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: add progress bar thickness slider (1.0 to 3.0 pt)"
```

---

## Phase 7: Preview Area - Interactivity

### Task 10: Implement countdown timer dragging

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: `Binding<BreakOverlayCustomizationSettings>`
- Produces: Draggable countdown timer element

**Steps:**

- [ ] **Step 1: Add drag gesture to countdown timer**

Open `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`. Replace the countdown timer section in the body:

```swift
// Countdown timer (draggable)
Text("5:00")
    .font(.system(size: 60, weight: .bold, design: .monospaced))
    .foregroundColor(settings.countdownColor)
    .offset(x: CGFloat((settings.countdownPositionX - 0.5) * 400), 
            y: CGFloat((settings.countdownPositionY - 0.5) * 400))
    .gesture(
        DragGesture()
            .onChanged { value in
                let geometry = UIScreen.main.bounds
                let newX = (value.location.x / geometry.width).clamped(to: 0...1)
                let newY = (value.location.y / geometry.height).clamped(to: 0...1)
                settings.countdownPositionX = newX
                settings.countdownPositionY = newY
            }
    )
    .onHover { hovering in
        if hovering {
            NSCursor.openHand.push()
        } else {
            NSCursor.pop()
        }
    }
```

- [ ] **Step 2: Add clamped extension at end of file**

Add this helper extension to `BreakOverlayPreviewView.swift`:

```swift
extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}
```

- [ ] **Step 3: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Test dragging in preview**

Build and run app, open Break Customization, drag the "5:00" text around

- [ ] **Step 5: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: make countdown timer draggable with position persistence"
```

---

### Task 11: Implement countdown timer resizing

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: `Binding<Double>` (countdownSize)
- Produces: Resizable countdown text

**Steps:**

- [ ] **Step 1: Add MagnifyGesture for resizing**

Open `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`. Modify the countdown timer section to add resize gesture:

```swift
// Countdown timer (draggable & resizable)
Text("5:00")
    .font(.system(size: settings.countdownSize, weight: .bold, design: .monospaced))
    .foregroundColor(settings.countdownColor)
    .offset(x: CGFloat((settings.countdownPositionX - 0.5) * 400), 
            y: CGFloat((settings.countdownPositionY - 0.5) * 400))
    .gesture(
        DragGesture()
            .onChanged { value in
                let geometry = UIScreen.main.bounds
                let newX = (value.location.x / geometry.width).clamped(to: 0...1)
                let newY = (value.location.y / geometry.height).clamped(to: 0...1)
                settings.countdownPositionX = newX
                settings.countdownPositionY = newY
            }
    )
    .gesture(
        MagnifyGesture()
            .onChanged { value in
                let newSize = settings.countdownSize * Double(value.magnitude)
                settings.countdownSize = newSize.clamped(to: 12...72)
            }
    )
    .onHover { hovering in
        if hovering {
            NSCursor.openHand.push()
        } else {
            NSCursor.pop()
        }
    }
```

- [ ] **Step 2: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 3: Test pinch-to-resize in preview**

Build and run, open Break Customization, pinch on "5:00" to resize (or use trackpad pinch)

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: make countdown timer resizable with pinch gesture"
```

---

### Task 12: Implement countdown timer click-to-edit modal

**Files:**
- Create: `W8ASec/BreakOverlay/Components/BreakOverlayCountdownEditor.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: `Binding<BreakOverlayCustomizationSettings>`, font name, size, color
- Produces: `BreakOverlayCountdownEditor` modal

**Steps:**

- [ ] **Step 1: Create countdown editor modal**

Create file `W8ASec/BreakOverlay/Components/BreakOverlayCountdownEditor.swift`:

```swift
import SwiftUI

struct BreakOverlayCountdownEditor: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Customize Countdown")
                .font(.headline)
            
            Form {
                Section("Font") {
                    Picker("Font", selection: $settings.countdownFont) {
                        ForEach(curateFonts(), id: \.self) { font in
                            Text(font).tag(font)
                        }
                    }
                }
                
                Section("Size") {
                    Slider(value: $settings.countdownSize, in: 12...72)
                    Text("Current: \(String(format: "%.0f", settings.countdownSize)) pt")
                        .foregroundColor(.gray)
                        .font(.system(size: 12))
                }
                
                Section("Color") {
                    ColorPicker("Text Color", selection: $settings.countdownColor)
                }
            }
            
            Button(action: { dismiss() }) {
                Text("Done")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .frame(width: 300)
    }
    
    private func curateFonts() -> [String] {
        [
            "San Francisco",
            "Helvetica Neue",
            "Courier New",
            "Georgia",
            "Menlo",
            "Optima"
        ]
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayCountdownEditor(settings: $settings)
}
```

- [ ] **Step 2: Add @State for showing editor in preview**

Open `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift` and add at top of struct:

```swift
@State private var showCountdownEditor = false
```

- [ ] **Step 3: Make countdown timer clickable to open editor**

Modify the countdown timer text to add onTapGesture:

```swift
.onTapGesture {
    showCountdownEditor = true
}
```

And add sheet modifier before closing of ZStack:

```swift
.sheet(isPresented: $showCountdownEditor) {
    BreakOverlayCountdownEditor(settings: $settings)
}
```

- [ ] **Step 4: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 5: Test clicking countdown opens editor**

Build and run, open Break Customization, click on "5:00" - editor modal should appear

- [ ] **Step 6: Commit**

```bash
git add W8ASec/BreakOverlay/Components/BreakOverlayCountdownEditor.swift W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: add click-to-edit modal for countdown timer font/size/color"
```

---

### Task 13: Implement message text click-to-edit modal

**Files:**
- Create: `W8ASec/BreakOverlay/Components/BreakOverlayMessageEditor.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: `Binding<BreakOverlayCustomizationSettings>`, message, font, color
- Produces: `BreakOverlayMessageEditor` modal

**Steps:**

- [ ] **Step 1: Create message editor modal**

Create file `W8ASec/BreakOverlay/Components/BreakOverlayMessageEditor.swift`:

```swift
import SwiftUI

struct BreakOverlayMessageEditor: View {
    @Binding var settings: BreakOverlayCustomizationSettings
    @Environment(\.dismiss) var dismiss
    
    var body: some View {
        VStack(spacing: 20) {
            Text("Customize Message")
                .font(.headline)
            
            Form {
                Section("Message") {
                    TextField("Text", text: $settings.customMessage)
                }
                
                Section("Font") {
                    Picker("Font", selection: $settings.messageFont) {
                        ForEach(curateFonts(), id: \.self) { font in
                            Text(font).tag(font)
                        }
                    }
                }
                
                Section("Color") {
                    ColorPicker("Text Color", selection: $settings.messageColor)
                }
            }
            
            Button(action: { dismiss() }) {
                Text("Done")
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 8)
                    .background(Color.accentColor)
                    .foregroundColor(.white)
                    .cornerRadius(6)
            }
            .buttonStyle(.plain)
        }
        .padding()
        .frame(width: 300)
    }
    
    private func curateFonts() -> [String] {
        [
            "San Francisco",
            "Helvetica Neue",
            "Courier New",
            "Georgia",
            "Menlo",
            "Optima"
        ]
    }
}

#Preview {
    @State var settings = BreakOverlayCustomizationSettings()
    return BreakOverlayMessageEditor(settings: $settings)
}
```

- [ ] **Step 2: Add @State for showing message editor in preview**

Open `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift` and add:

```swift
@State private var showMessageEditor = false
```

- [ ] **Step 3: Make message text clickable and add sheet**

Modify message text section:

```swift
// Message text (clickable)
Text(settings.customMessage)
    .font(.system(size: 18))
    .foregroundColor(settings.messageColor)
    .onTapGesture {
        showMessageEditor = true
    }
```

Add sheet modifier:

```swift
.sheet(isPresented: $showMessageEditor) {
    BreakOverlayMessageEditor(settings: $settings)
}
```

- [ ] **Step 4: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 5: Test clicking message opens editor**

Build and run, click on "Time to take a break" text - editor should appear

- [ ] **Step 6: Commit**

```bash
git add W8ASec/BreakOverlay/Components/BreakOverlayMessageEditor.swift W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: add click-to-edit modal for message text font/color"
```

---

### Task 14: Implement live preview binding updates

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationView.swift`

**Interfaces:**
- Consumes: `BreakOverlayCustomizationSettings`
- Produces: Full customization screen with panel + preview

**Steps:**

- [ ] **Step 1: Update BreakCustomizationSettingsView to show full UI**

Open `W8ASec/Settings/BreakCustomizationSettingsView.swift` and replace entire body:

```swift
var body: some View {
    ZStack {
        // Preview behind everything
        BreakOverlayPreviewView(settings: $settings)
            .ignoresSafeArea()
        
        // Floating panel in corner
        VStack {
            HStack {
                Spacer()
                
                BreakOverlayCustomizationPanel(settings: $settings)
                    .padding(20)
            }
            
            Spacer()
        }
        .ignoresSafeArea()
    }
}
```

- [ ] **Step 2: Make Done button in panel return to settings**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`. Add `@Environment(\.dismiss)` and update Done button:

```swift
@Environment(\.dismiss) var dismiss

// In button action:
Button(action: { dismiss() }) {
    HStack {
        Image(systemName: "checkmark.circle.fill")
        Text("Done")
    }
    // ... rest of button styling
}
```

- [ ] **Step 3: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -5`
Expected: No errors

- [ ] **Step 4: Test full flow**

Build and run:
1. Open Settings → Break Customization
2. Adjust background blur slider
3. Preview should update in real-time
4. Click countdown to edit font/size/color
5. Click Done to return to Settings
6. Changes should persist

- [ ] **Step 5: Commit**

```bash
git add W8ASec/Settings/BreakCustomizationSettingsView.swift W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift
git commit -m "feat: integrate floating panel and preview with live binding updates"
```

---

## Phase 8: Break Overlay Integration

### Task 15: Update BreakOverlayView to use customization settings

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayView.swift`

**Interfaces:**
- Consumes: `BreakOverlayCustomizationSettings` (via @StateObject or @ObservedObject)
- Produces: Customized break overlay display

**Steps:**

- [ ] **Step 1: Add settings to BreakOverlayView**

Open `W8ASec/BreakOverlay/BreakOverlayView.swift`. Add at top of struct:

```swift
@State private var settings = BreakOverlayCustomizationSettings()
```

- [ ] **Step 2: Replace black background with customization**

Replace the current `Color.black.ignoresSafeArea()` with:

```swift
Group {
    switch settings.backgroundStyleEnum {
    case .blur:
        ZStack {
            Color(.windowBackgroundColor)
                .blur(radius: CGFloat(settings.blurIntensity * 20))
            
            settings.backgroundColor
                .opacity(settings.blurIntensity * 0.3)
        }
        .ignoresSafeArea()
        
    case .solid:
        settings.backgroundColor
            .ignoresSafeArea()
        
    case .glass:
        settings.backgroundColor
            .opacity(0.3)
            .ignoresSafeArea()
    }
}
```

- [ ] **Step 3: Update countdown timer text**

Replace countdown display to use customization:

```swift
Text("\(timeRemaining / 60):\(String(format: "%02d", timeRemaining % 60))")
    .font(.system(size: settings.countdownSize, weight: .bold, design: .monospaced))
    .foregroundColor(settings.countdownColor)
    .monospacedDigit()
    .offset(x: CGFloat((settings.countdownPositionX - 0.5) * 200), 
            y: CGFloat((settings.countdownPositionY - 0.5) * 200))
```

- [ ] **Step 4: Update progress bar**

Replace progress bar to use customization:

```swift
ProgressView(value: Double(breakDurationMinutes * 60 - timeRemaining) / Double(breakDurationMinutes * 60), total: 1.0)
    .tint(settings.progressBarColor)
    .frame(width: 200)
```

- [ ] **Step 5: Verify compilation**

Run: `xcodebuild -scheme W8ASec -configuration Debug build 2>&1 | grep -i error | head -10`
Expected: No errors

- [ ] **Step 6: Test break overlay displays customizations**

Build and run:
1. Open Settings → Break Customization
2. Change background color, blur intensity
3. Change countdown color and size
4. Click Done to return to Settings
5. Trigger a break - overlay should show all customizations

- [ ] **Step 7: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayView.swift
git commit -m "feat: update BreakOverlayView to display customization settings"
```

---

## Phase 9: Polish & Edge Cases

### Task 16: Handle edge cases and validation

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationSettings.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`

**Interfaces:**
- Consumes: User input (positions, sizes, font names)
- Produces: Validated, clamped values

**Steps:**

- [ ] **Step 1: Add position clamping in settings**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationSettings.swift` and add property observers:

```swift
@AppStorage("breakOverlay_countdownPositionX") var countdownPositionX: Double = 0.5 {
    didSet {
        countdownPositionX = countdownPositionX.clamped(to: 0...1)
    }
}

@AppStorage("breakOverlay_countdownPositionY") var countdownPositionY: Double = 0.5 {
    didSet {
        countdownPositionY = countdownPositionY.clamped(to: 0...1)
    }
}
```

Add helper extension:

```swift
extension Double {
    func clamped(to range: ClosedRange<Double>) -> Double {
        return min(max(self, range.lowerBound), range.upperBound)
    }
}
```

- [ ] **Step 2: Add font validation (fallback if missing)**

Add method to settings:

```swift
func validatedFont(_ fontName: String) -> String {
    let availableFonts = NSFontManager.shared.availableFontNames ?? []
    return availableFonts.contains(fontName) ? fontName : "San Francisco"
}
```

Update BreakOverlayView to use:

```swift
.font(.custom(settings.validatedFont(settings.countdownFont), size: settings.countdownSize))
```

- [ ] **Step 3: Test edge cases**

Build and run:
1. Manually edit position values to be negative or > 1.0
2. Should clamp to 0...1 range
3. Change system fonts, then uninstall a font
4. Overlay should still display (fallback to San Francisco)

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationSettings.swift W8ASec/BreakOverlay/BreakOverlayView.swift
git commit -m "feat: add edge case handling (position clamping, font validation)"
```

---

### Task 17: Dark mode support

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift`
- Modify: `W8ASec/BreakOverlay/BreakOverlayView.swift`

**Interfaces:**
- Consumes: `@Environment(\.colorScheme)`
- Produces: Dark/light mode aware rendering

**Steps:**

- [ ] **Step 1: Add environment variable to preview**

Open `W8ASec/BreakOverlay/BreakOverlayPreviewView.swift` and add:

```swift
@Environment(\.colorScheme) var colorScheme
```

- [ ] **Step 2: Adjust text contrast in dark mode**

Update countdown timer text color to ensure contrast:

```swift
Text("5:00")
    .font(.system(size: 60, weight: .bold, design: .monospaced))
    .foregroundColor(
        colorScheme == .dark 
            ? settings.countdownColor.opacity(0.9)
            : settings.countdownColor
    )
```

- [ ] **Step 3: Test in dark mode**

Build and run:
1. Open System Settings → Appearance
2. Switch to Dark mode
3. Open Break Customization
4. Verify text is readable

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayPreviewView.swift
git commit -m "feat: add dark mode support with contrast adjustments"
```

---

### Task 18: Accessibility testing and fixes

**Files:**
- Modify: `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift`
- Modify: `W8ASec/BreakOverlay/Components/BreakOverlayBackgroundStylePicker.swift`

**Interfaces:**
- Consumes: VoiceOver accessibility needs
- Produces: Accessible UI elements with labels and hints

**Steps:**

- [ ] **Step 1: Add accessibility labels to floating panel**

Open `W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift` and add to header button:

```swift
Button(action: { isExpanded.toggle() }) {
    Image(systemName: isExpanded ? "minus.circle" : "plus.circle")
        .font(.system(size: 14))
}
.buttonStyle(.plain)
.accessibilityLabel("Toggle panel")
.accessibilityHint("Minimize or expand customization panel")
```

- [ ] **Step 2: Add labels to color palette**

Open `W8ASec/BreakOverlay/Components/BreakOverlayColorPalette.swift` and add to color buttons:

```swift
Button(action: { selectedColor = color }) {
    Circle()
        .fill(color)
        .frame(height: 36)
        .overlay(
            Circle()
                .stroke(Color.white, lineWidth: isSelected(color) ? 3 : 0)
        )
}
.buttonStyle(.plain)
.accessibilityLabel("Color: \(colorName(color))")
.accessibilityHint(isSelected(color) ? "Selected" : "Select this color")
```

Add helper:

```swift
private func colorName(_ color: Color) -> String {
    // Basic color names
    if color == .red { return "Red" }
    if color == .orange { return "Orange" }
    if color == .yellow { return "Yellow" }
    if color == .green { return "Green" }
    if color == .blue { return "Blue" }
    if color == .purple { return "Purple" }
    return "Custom"
}
```

- [ ] **Step 3: Test with VoiceOver**

Build and run:
1. Enable VoiceOver (System Preferences → Accessibility → VoiceOver)
2. Navigate customization panel
3. All buttons should have clear labels

- [ ] **Step 4: Commit**

```bash
git add W8ASec/BreakOverlay/BreakOverlayCustomizationPanel.swift W8ASec/BreakOverlay/Components/BreakOverlayColorPalette.swift
git commit -m "feat: add accessibility labels and hints for VoiceOver"
```

---

## Summary

**Total Tasks:** 18 tasks across 9 phases

**Deliverables:**
- ✅ Data persistence via @AppStorage
- ✅ Settings integration with floating panel UI
- ✅ Visual-first control panels (background, progress bar)
- ✅ Interactive preview with dragging, resizing, click-to-edit
- ✅ Break overlay displays customizations
- ✅ Edge case handling (position clamping, font validation)
- ✅ Dark mode support
- ✅ Accessibility (VoiceOver labels)

**Testing Strategy:**
- Each phase tested during development
- Live preview updates validated
- Break overlay integration tested
- Edge cases verified (clamping, missing fonts)
- Accessibility tested with VoiceOver

**Git Commits:** One per task for clear history

---

## Appendix: File Summary

| File | Purpose | Status |
|------|---------|--------|
| BreakOverlayCustomizationSettings.swift | Data model with @AppStorage | NEW |
| BreakCustomizationSettingsView.swift | Settings screen wrapper | NEW |
| BreakOverlayCustomizationPanel.swift | Floating control panel | NEW |
| BreakOverlayPreviewView.swift | Interactive preview | NEW |
| BreakOverlayBackgroundStylePicker.swift | Background style toggle | NEW |
| BreakOverlayColorPalette.swift | Color grid + picker | NEW |
| BreakOverlayProgressBarStylePicker.swift | Progress bar style selector | NEW |
| BreakOverlayCountdownEditor.swift | Countdown click-to-edit modal | NEW |
| BreakOverlayMessageEditor.swift | Message click-to-edit modal | NEW |
| BreakOverlayView.swift | Updated to use settings | MODIFY |
| SettingsView.swift | Added entry point | MODIFY |

