# Livii × Grok Bot — Cosmic Latte Design System

Sistema de diseño extraído de `grok.com/product/bot` y adaptado íntegramente a **Cosmic Latte (`#FFF8E7`)** y **OLED Dark Mode (`#000000`)** para la aplicación nativa iOS 26 (`LiviiApp`), preservando al 100 % la UX y todos los componentes nativos de iOS (`TabView`, `NavigationStack`, `List`, `Form`, `Toggle`, `Picker`, `Menu`, `Sheet`, `GlassEffectContainer`, `.glassEffect`).

---

## 1. Paleta de Color y Tokens Semánticos

| Rol | Token en `grok.com/product/bot` | Light Mode (`LiviiColor`) | Dark OLED (`LiviiColor`) | Uso |
| :--- | :--- | :--- | :--- | :--- |
| **Canvas principal** | `--gc-bg-muted: #f9f8f7` | `#F9F8F7` (`canvas`) | `#000000` (`canvas`) | Fondo raíz de pantallas |
| **Canvas IA** | `--gc-bg-muted` + Cosmic Latte | `#FAF7F0` (`aiCanvas`) | `#000000` (`aiCanvas`) | Fondo del chat y escenario del compañero |
| **Superficie elevada** | `--gc-bg-elevated: #fefefc` / `--tui-bg: #141414` | `#FEFEFC` (`elevatedSurface`) | `#141414` (`elevatedSurface`) | Tarjetas, filas de tareas, paneles |
| **Superficie interactiva** | `--gc-bg-secondary: #3b14000d` | `#F2EFEA` (`oledElevated`) | `#1F1F1F` (`oledElevated`) | Chips, pills, botones secundarios |
| **Acento de marca** | `--primary` adaptado | `#FFF8E7` (`cosmicLatte`) | `#FFF8E7` (`cosmicLatte`) | Compañero IA, CTAs, día activo, badges |
| **Tinta sobre acento** | Alto contraste WCAG AAA | `#111111` (`cosmicLatteInk`) | `#111111` (`cosmicLatteInk`) | Texto e iconos sobre `#FFF8E7` |
| **Tinta primaria** | `--gc-fg-primary` | `#2C2C2B` (`primaryInk`) | `#FCFCFC` (`primaryInk`) | Títulos y cuerpo principal |
| **Tinta secundaria** | `--gc-fg-secondary` | `#7E7A74` (`secondaryInk`) | `#9E9E9E` (`secondaryInk`) | Subtítulos, metadatos, placeholders |
| **Tinta terciaria** | `--gc-fg-tertiary` | `#A29E98` (`tertiaryInk`) | `#858585` (`tertiaryInk`) | Etiquetas sutiles, timestamps |
| **Borde hairline** | `--gc-border` | `#E6E5E3` (`hairlineBorder`) | `rgba(255,255,255,0.08)` | Borde de 1 pt en todas las tarjetas |
| **Borde de control** | `--gc-border-control` | `#D4D3CF` (`controlBorder`) | `rgba(255,255,255,0.14)` | Inputs, sliders, indicadores activos |

---

## 2. Tipografía (Alternativas Open-Source a Fuentes Propietarias de Grok Bot)

`grok.com/product/bot` utiliza las fuentes propietarias `CursorGothic` / `xVf` junto con `GeistMono`. Para mantener fidelidad visual sin licencias propietarias, la rama incluye e instala en `Info.plist` (`UIAppFonts`) la familia **Geist** (licencia SIL OFL):

| Rol en Grok Bot | Fuente original | Alternativa incluida (SIL OFL) | Archivos en `LiviiApp/Resources/Fonts/` | Uso en `LiviiTypography` |
| :--- | :--- | :--- | :--- | :--- |
| **Display & Headings** | `CursorGothic` / `xVf` | **Geist** (v1.10.0) | `Geist-Regular.ttf`, `Geist-Medium.ttf`, `Geist-SemiBold.ttf`, `Geist-Bold.ttf` | `displayTitle`, `sheetHeadline`, `editorialHeadline`, `sectionHeading`, `screenNavTitle`, `modalNavTitle`, `moodValueLabel`, `display(...)` |
| **Monospace / Métricas** | `GeistMono` | **Geist Mono** (v1.10.0) | `GeistMono-Regular.ttf`, `GeistMono-Medium.ttf`, `GeistMono-SemiBold.ttf` | `timerDigits`, `sectionPill`, `microLabel`, `mono(...)`, contadores tabulares y badges |
| **Cuerpo y Controles UI** | System UI | **San Francisco Pro (nativo iOS)** | Sistema iOS (`Font.system`) | `bodyRegular`, `cardTitle`, `cardSubtitle`, `chipLabel`, `caption`, `ctaLabel` y controles nativos |

---

## 3. Geometría, Superficies y Componentes

- **Superficies planas con borde hairline (`liviiCardStyle`)**: Fondo `elevatedSurface`, radio continuo (`RoundedRectangle(cornerRadius: LiviiRadius.card, style: .continuous)`), borde de `1 pt` en `hairlineBorder` y sombra ultradiscreta (`opacity 0.03`, `radius 4`).
- **Escala de radios (`LiviiRadius`)**: `sm` (10 pt), `md` (14 pt), `card` (20 pt), `sheet` (28 pt), `pill` (999 pt).
- **Componentes nativos intactos**: No se altera ningún flujo UX ni ningún componente nativo de Apple (`TabView`, `NavigationStack`, `List`, `Form`, `Toggle`, `Picker`, `DatePicker`, `Menu`, `Sheet`, `Alert`, `GlassEffectContainer`, `.glassEffect`).

---

## 4. Identidad Visual del Compañero IA (Squircle + Ojos Pie-Cut)

- **Silueta**: Squircle continuo mate en gradiente vertical Cosmic Latte (`#FFFCF5` → `#FFF8E7` → `#F0E5CC`) con borde sutil cálido.
- **Ojos**: Píldoras minimalistas `#111111` directamente sobre el cuerpo Cosmic Latte (**sin esclerótica blanca ni anillos de contorno**) con muesca triangular *pie-cut* recortada en el cuadrante superior derecho.
- **Cobertura completa de superficies**:
  - **App Icon (Light & Dark)**: `AppIcon-1024.png` y `AppIcon-Dark-1024.png`.
  - **Tab Bar**: `LiviiAIAsteriskTab@1x/2x/3x.png` (silueta de squircle con ojos recortados).
  - **Onboarding & Chat IA (8 estados)**: `idle`, `listening`, `listeningEmpathy`, `thinking`, `speaking`, `completed`, `downloading`, `error`.
  - **Mood Log (`CelestialMoodOrbView` & `CelestialMoodMiniBadge`)**: Escala de 7 estados con `MoodPieCutPillEyeView` (recorte *pie-cut* vía `.blendMode(.destinationOut)` + `.compositingGroup()`), arcos cálidos en el estado radiante y píldoras de descanso en baja energía.
