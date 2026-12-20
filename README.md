# Alexander Catropa: Chessblade

A mobile-first Flutter chess game with a medieval armory theme, local two-player
and computer-opponent modes, playful copyable match messages, and PGN export.

Play the web demo: [Alexander Catropa: Chessblade](https://devcatropa.github.io/alexander-catropa-chessblade/).

![Chessblade on desktop](print-desktop.png)

## Run

```powershell
flutter pub get
flutter run -d chrome
```

To build a production web version, run `flutter build web --release`; the files
will be written to `build/web`. The web app can also be installed from a
compatible browser as a standalone app.

For Android, connect a device or install an Android SDK/emulator, then run
`flutter run`. iOS builds require macOS and Xcode.

## Checks

```powershell
flutter analyze
flutter test
```

## Chess.com

The Chess.com button opens its official online-play page. This companion app
does not modify Chess.com's board, inject pieces, or send chat messages there.
Use the copy/share controls for taunts and PGN export.

## Rules engine

The game uses `dartchess_webok`, a GPL-3.0 web-compatible fork of Lichess'
`dartchess`. Review that license before distributing the app.
