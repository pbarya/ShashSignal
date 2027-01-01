# ShashSignal Beta 1

ShashSignal is a free player for Indian FM radio and live TV, with music,
news, and regional programming. It is made for people living away from
their home city or country who want to keep up with familiar stations.
Beta builds are available for Mac, Android, iPhone, iPad, and Windows.

ShashSignal is a playback interface for existing live feeds. It connects
directly to the provider and plays a feed only if it is already available
from your location. The app does not host or rebroadcast programming,
bypass geographic restrictions or paywalls, or help anyone access
copyrighted content without permission. Broadcasters and other rights
holders retain their rights, and their terms apply.

ShashSignal inserts no ads, collects no user data, and requires no account.
Broadcasters may include ads in their feeds, and stream providers receive
ordinary connection information when you tune in. See [Privacy](PRIVACY.md).

[Version 1.0 Beta 1](https://github.com/pbarya/ShashSignal/releases/tag/v1.0.0-beta.1) is a public prerelease.

The shared catalog contains 526 radio streams and 26 live TV channels. The regional catalog, playlist choices and stream availability can change independently of the app. The Mac build uses the Aaj Tak HD feed.

| Platform | Local test package | Requirements |
|---|---|---|
| macOS | [Mac ZIP](ShashSignal-Beta1-macOS.zip) | macOS 13 Ventura or later, Intel or Apple silicon |
| Android and BYD | [Android APK](ShashSignal-Beta1-Android.apk) | Android 8 or later. Install over the earlier private Android build to keep favourites. BYD sideloading and the vehicle APIs depend on the specific DiLink firmware. |
| iPhone and iPad | [iOS source ZIP](ShashSignal-Beta1-iOS-Source.zip) | Full Xcode, iOS or iPadOS 17 or newer. Open the included Xcode project and select a development team for a physical device. |
| Windows | [Windows ZIP](ShashSignal-Beta1-Windows.zip) | Windows 10 or 11 and VLC Desktop. Extract the ZIP and open Windows/Launch.cmd. |

## Test before sharing more widely

- Mac. Try the minimum supported version and a physical Intel Mac. Test search, favourites, a radio feed, a news feed and full-screen controls. The provided package is ad hoc signed for local testing.
- Android. Test a clean install and upgrade, audio and video, quality changes, camera focus handoff and Android Automotive gear signals on the actual BYD. Verify parked-only behaviour in a stationary test environment before relying on it.
- iOS. Build and run on a simulator and signed physical iPhone and iPad. Test landscape, audio interruptions and stream playback. Add release app icons and archive with Apple Distribution before TestFlight.
- Windows. Run on Windows with VLC installed. Verify startup, station selection, stream handoff and fullscreen in VLC.
- Distribution. Sign and notarize the Mac package for external testers. Confirm packaging, streaming permissions and distribution terms for third-party station feeds before public release. Publish a privacy disclosure describing the app’s requests to broadcasters and stream hosts. This prerelease is available on GitHub and has no app store submission.

## Rebuild

Extract the [complete project archive](ShashSignal-Beta1-Project.zip) first.

Run `bash macOS/build.sh` from this folder on a Mac with the Swift command-line tools. The universal build packages both CPU architectures.

Run `bash Android/build.sh` on this Mac with the existing Android SDK and signing key. Set `SHASHSIGNAL_ANDROID_TOOLS` and `SHASHSIGNAL_SIGNING_DIR` to absolute paths on another machine. Release signing material stays outside the project. Preserve the existing key to issue Android upgrades.

Open `iOS/ShashSignal.xcodeproj` using full Xcode. The Windows beta runs from source. Keep its Windows folder alongside Shared when packaging.


## Copyright and noncommercial use

You may use, modify, and share the original app for noncommercial
purposes under the [ShashSignal Noncommercial License](LICENSE). Selling
the app or monetizing a modified copy requires prior written permission.
The app is source-available under these terms. See the
[third-party notices](THIRD_PARTY.md) for station and broadcaster rights.
