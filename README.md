# Notch Mirror

A tiny free macOS app that turns the MacBook notch into a mirror. Click the notch and a mirrored camera preview slides down out of it, so you can check how you look before a call. Click anywhere else or press Esc and it tucks back in, and the camera turns off.

On a Mac without a notch, the click target sits in the center of the menu bar instead.

## Install

1. Download `Notch.Mirror.zip` from the [latest release](../../releases/latest) and unzip it.
2. Drag **Notch Mirror.app** into **Applications**.
3. Open the app once. It isn't notarized by Apple, so macOS blocks it: go to **System Settings → Privacy & Security** and click **Open Anyway**. (On macOS 14 or earlier, **right-click Notch Mirror.app → Open → Open** instead.)
4. Click the notch and allow camera access when macOS asks.

Notch Mirror has no Dock icon or menu-bar icon, and it adds itself to your login items so it's there after a restart. You can turn that off in **System Settings → General → Login Items**.

## Use

- **Click the notch:** open or close the mirror.
- **Esc or click elsewhere:** close it.
- **Right-click the notch:** pick a camera (built-in, external, or Continuity Camera) or quit.

Needs macOS 14 Sonoma or later, Apple silicon or Intel.

## Build from source

Needs only the Xcode Command Line Tools (`xcode-select --install`).

```bash
./build.sh   # build/Notch Mirror.app and build/Notch Mirror.zip, then installs to ~/Applications
```

Pushing a tag like `v1.0.0` builds the app on GitHub Actions and attaches the zip to a release.

## License

MIT
