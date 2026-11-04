# AquaKind

An iPad aquarium game for kids aged 7–12, from the iOS Development Center at Graphic Era University.
Built in SwiftUI with an iPadOS 26 minimum, landscape only.

## Run it

1. Open `AquaKind.xcodeproj` in Xcode.
2. Pick an iPad simulator (or your iPad) and press ⌘R.
3. Run the tests with ⌘U.

To start the game over, add `-resetGame` under **Product › Scheme › Edit Scheme › Run › Arguments**.

## Where things live

| Folder | What's inside |
|---|---|
| `AquaKind/App` | App entry point and `RootView`, which decides between onboarding and the tank |
| `AquaKind/DesignSystem` | `Theme` (colours and fonts from the Figma/HTML) and shared components: chunky buttons, cards, speech bubbles, pills, ring buttons |
| `AquaKind/Model` | `GameRules` (every number and rule, as pure functions), `GameState` (what screens read and change, saved on the iPad), `Fish` |
| `AquaKind/Scene` | Drawings: the tank backdrop, Bubbles and the small fish (ported from the prototype's SVG) |
| `AquaKind/Screens` | One folder per part of the app. Each screen names the prototype HTML it comes from |
| `AquaKindTests` | Unit tests for the rules and game state (Swift Testing) |

New files dropped into these folders are picked up by Xcode automatically.

## Built so far

- Onboarding 1: name screen (Bubbles in his cup, still white)
- Home tank: rails, need rings, status pills, Good Days bar, a "just watch" mode. Tap the water and Bubbles turns, swims to your finger and blows you bubbles (giggles after 5 taps; 10 taps completes the daily Play mission for +5 Moti)
- "Let it swim!": the painting slides away to a real aquarium on a table; the fish leaps in with a splash, explores, and the camera dives into the water, landing on Home with a happy flip and hearts
- Name your fish by typing or by saying it into the mic (on-device speech when available; falls back to typing)
- Aqua Art: Fill a part with one tap, or paint freely with Brush/Crayon/Eraser (finger or Apple Pencil, via PencilKit), with Undo, Start again and a "Show me" sample. Strokes are saved in the fish's own 270 × 230 box, so they reappear on the swimming fish (and will become the 3D fish's texture). Painting Bubbles the first time pays +10 Moti.
