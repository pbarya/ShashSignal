# ShashSignal v0 Beta

Free Indian FM radio and live TV for people living away from their home city or country. Listen to music, news, and regional programming from existing live feeds.

**[Enjoy ShashSignal online](https://pbarya.github.io/ShashSignal/Web/)**. Open it in your browser to listen to radio or watch live TV.

ShashSignal inserts no ads, collects no user data, and requires no account. It connects directly to stream providers, which may log requests or include ads. A feed must already be available from your location. The app does not host or rebroadcast programming or bypass geographic restrictions, paywalls, or copyright protections. See [Privacy](PRIVACY.md) and [Third-party notices](THIRD_PARTY.md).

Broadcasters and their rights holders own the programming. The ShashSignal maintainer does not own the content or take responsibility for what third-party feeds broadcast or whether a feed is available. You can check any live feed directly with its provider using **Open provider stream** in the web app.

## Downloads

Get the builds, source, and checksums from the [v0 Beta release](https://github.com/pbarya/ShashSignal/releases/tag/v0.0.0-beta).

| Platform | Requirements |
|---|---|
| Mac | macOS 13 or later, Apple silicon or Intel. The beta build is ad hoc signed. |
| Android | Android 8 or later. One standard APK. If using it in a vehicle, watch video only while parked. |
| iPhone and iPad | Xcode source only, targeting iOS 17 or later. Device installation requires building and signing in Xcode. |
| Windows | Windows 10 or 11 with VLC Desktop. Extract the ZIP and run Windows/Launch.cmd. |

## Build from source

Use this repository or download the project source ZIP from the release.

- Mac. Run `bash macOS/build.sh` with the Swift command-line tools.
- Android. Run `bash Android/build.sh phone`. Set `SHASHSIGNAL_ANDROID_TOOLS` and `SHASHSIGNAL_SIGNING_DIR` to your local SDK tools and signing directory.
- iOS. Open `iOS/ShashSignal.xcodeproj` in full Xcode.
- Windows. Keep the `Windows` and `Shared` directories alongside each other.

## Noncommercial license

You may use, modify, and share the original app for noncommercial purposes under the [ShashSignal Noncommercial License](LICENSE). Selling or monetizing the app or modified versions requires written permission. Broadcasters and other rights holders retain their rights.
