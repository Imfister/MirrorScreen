# MirrorScreen

Watching a movie that's flipped left to right? Press **Option + M** to flip your entire Mac display horizontally. Press it again or hit **Esc** to restore the normal view.

[Download MirrorScreen for macOS](https://github.com/Imfister/MirrorScreen/releases/latest/download/MirrorScreen-1.2-universal.zip) · macOS 14.4 or newer · Apple Silicon and Intel

## Getting started

1. Unzip the download, move MirrorScreen to Applications and open it. Look for two white panels in the menu bar.
2. Press **Option + M**. When macOS asks, allow Screen Recording in System Settings → Privacy & Security. Restart MirrorScreen if prompted.
3. Start your movie, move the pointer to the display you want to flip, and press **Option + M**. You can also use the menu bar icon to toggle the effect or quit.

MirrorScreen processes frames locally. It never saves or uploads them and does not capture audio. The pointer and click targets stay in their original positions. Protected video may appear black.

The download is ad hoc signed and has not been notarized by Apple. macOS may block it on first launch.

## Build from source

With the Xcode Command Line Tools installed, run `bash build.sh` in the project folder. This creates a universal `MirrorScreen.app`. Run `bash icon.sh` first only if you want to regenerate the app icon.
