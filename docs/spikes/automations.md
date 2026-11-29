# Spike: automations (macOS 26)

2026-11-29.

## Screen sharing as a trigger: left out

Searched the macOS SDK headers (CoreGraphics, AppKit, ScreenCaptureKit, AVFoundation, CoreMediaIO) for a way to learn
that the screen is being shared or recorded by another app. There is none:

- `CGDisplayIsCaptured` means an app took a display for its own exclusive use, and is gone since macOS 10.9.
- The session dictionary's public keys are the user, the console and whether login is done. A "screen is shared" key is
  known only as an undocumented one.
- ScreenCaptureKit is for capturing, and needs the Screen Recording permission, which Aright does not ask for.

The spec promises this trigger only if public API can detect it, so it is not offered.

## Sound output

CoreAudio's public properties list the devices (`kAudioHardwarePropertyDevices`) and set the default output
(`kAudioHardwarePropertyDefaultOutputDevice`). To be checked on this Mac with the owner's yes, using the app's own code.
