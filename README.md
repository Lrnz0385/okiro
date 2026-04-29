# Okiro

A retro-styled pixel-art alarm and timer application built with Flutter.

## Project Overview

Okiro is designed with a unique "pixel-tech" aesthetic, utilizing frame-by-frame animations and pixelated typography to create a nostalgic yet functional user experience.

### Key Features

*   **Animated Home Screen:** Features a 38-frame custom idle animation that pauses during interactions.
*   **Alarm Creation:** A fully functional setup workflow with validation for alarm names, times (24h format), and durations.
*   **Themed UI:**
    *   **History:** Tracks alarm events with a stylized card-based list.
    *   **Profile:** Mock user profile with themed settings and options.
    *   **Auth Flow:** Consistent pixel-art aesthetic for both Sign Up and Log In screens.
*   **Custom Navigation:** Uses a themed bottom navigation bar and directional slide transitions between primary screens.

## Technical Details

*   **Framework:** Flutter (Material 3)
*   **Fonts:** `Pixelify Sans` and `DotGothic16` via `google_fonts`.
*   **State Management:** Local `StatefulWidget` state for current prototype phase.
*   **Validation:** Robust input validation for all alarm parameters.

## Getting Started

1.  **Dependencies:** Run `flutter pub get` to install required packages (`google_fonts`, `cupertino_icons`).
2.  **Run:** Launch on your preferred emulator or device using `flutter run`.
3.  **Analysis:** The project is lint-free; run `flutter analyze` to verify.

---
*"Never Remain"*
