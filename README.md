# MacNotch

A lightweight, native macOS notch overlay and interactive Dynamic Island utility for Macs without a hardware notch.

## Features

- **Authentic MacBook Notch Silhouette**: Matte-black notch centered at the top of your screen with smooth outward concave top fillets and customizable dimensions (`Menu Bar Fit`, `MacBook Air`, `MacBook Pro`, or custom sliders).
- **Live Now Playing Media HUD**: Works across Safari Web Apps, Chrome, Safari, Spotify, and Apple Music with album artwork, playback progress bar, and playback/volume controls.
- **Collapsed Mini Player**: Shows mini album artwork and live equalizer bars while music plays.
- **Document Drop Shelf**: Drag and drop documents directly onto the notch to park them; click to open, right-click to reveal/copy path, or drag them back out into any app.
- **Touch / Top-Edge / Hover Triggers**: Opens when hovering, clicking/tapping the notch, touching the top center edge of the screen, or scrolling down at the notch.
- **Classic Pure Notch Mode**: Optional click-through static notch overlay.
- **Menu Bar Controls**: Toggle visibility (`⌘⇧N`), switch modes, customize size, hide in fullscreen apps, and launch at login.

## Requirements

- macOS 14.0+ (Apple Silicon `arm64`)
- Xcode Command Line Tools (`swift`, `clang`)

## Build & Run

```zsh
./scripts/build_app.sh
cp -R build/MacNotch.app /Applications/
open /Applications/MacNotch.app
```
