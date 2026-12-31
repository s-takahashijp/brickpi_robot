# brickpi_nav_app: the operator's web app

The screens an end user at home uses to work with the robot: make a map of the rooms, put furniture,
destinations, the charger and no-go areas on it, send the robot somewhere, drive it by hand, record and
manage maps. It runs in the browser of a phone, tablet or PC and talks gRPC-Web to the navigation server on
the laptop. All text on screen is Japanese.

* Flutter 3.50 / Dart 3.14 (web only)
* Contract with the server: `../proto/brickpi_nav_api/nav.proto` (service `brickpi.nav.v1.RobotService`)
* Release build: `../web/`, served by the navigation server from its site root

## Everyday commands

Run them in this directory. The scripts find the Flutter SDK on `PATH`, in `$FLUTTER_ROOT` or in
`/opt/flutter`.

| What | Command |
| --- | --- |
| Get the packages | `flutter pub get` |
| Static checks | `flutter analyze` |
| All tests | `flutter test` |
| One test file | `flutter test test/navigation_flow_test.dart` |
| Regenerate the code of the contract | `tool/gen_proto.sh` |
| Format the hand-written code | `tool/format.sh` (`--check` only reports) |
| Release build into `../web/` | `tool/build_web.sh` |
| Release build somewhere else | `tool/build_web.sh /some/dir` |
| Try it without a server | `tool/build_web.sh /tmp/nav_web && python3 -m http.server 8090 -d /tmp/nav_web`, then open `http://localhost:8090/?demo=1` |

If `flutter` is not on your `PATH`: `export PATH=/opt/flutter/bin:$PATH`. When the SDK belongs to another
user, git refuses to read it ("detected dubious ownership"); the scripts in `tool/` allow that one directory
for their own process (see `tool/_env.sh`). For commands typed by hand, do the same:

```sh
export GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=safe.directory GIT_CONFIG_VALUE_0=/opt/flutter
```

The navigation server does not read `../web/` directly: it serves the copy in the colcon install tree
(`share/brickpi_navigation2/web`, copied or linked file by file when the package is built). After
`tool/build_web.sh`, run `colcon build --packages-select brickpi_navigation2` in the workspace again, or
start the server with `--web <dir>`; otherwise files with new names are missing there.

### Regenerating the code of the contract

```sh
dart pub global activate protoc_plugin 25.1.0   # once; needs protoc 3.21 or newer on PATH
tool/gen_proto.sh
```

The script writes `lib/src/generated/` (four files) from `../proto/brickpi_nav_api/nav.proto`. That
directory holds nothing else, is never edited by hand, and is left out of the analyzer and of
`tool/format.sh`. A failed run leaves the old files in place. After a change of the contract, also adapt
`lib/src/api/` (the interface, the gRPC client and the simulated server) and run the tests.

### Tests

`flutter test` runs everything on the Dart VM, no browser needed (about half a minute):

| File | What it checks |
| --- | --- |
| `geometry_test.dart` | map ↔ pixel ↔ screen conversions (also with an origin that is not zero), rotated rectangles, the robot outline, angle snapping |
| `map_logic_test.dart` | what the map view shows by itself (whole map, follow the robot, reveal, keeping a handle within reach), handles of a selected place, choosing a pose, colours of the map picture |
| `joystick_test.dart` | stick values, zero on release, send rate, keyboard driving |
| `drive_controller_test.dart` | 10 Hz, one command at a time, the zero command, emergency stop |
| `reconnect_test.dart`, `rotating_stream_test.dart` | reconnecting with growing pauses, the watchdog, handing the live stream over to a new one |
| `grpc_errors_test.dart` | how gRPC errors become sentences for the user |
| `launch_config_test.dart` | `?demo=1`, `?warn=1`, `?api=` |
| `fake_api_test.dart` | the simulated server follows the rules of the contract |
| `availability_test.dart` | which action is possible when, and the reason shown otherwise; the verdict on the wireless link from message rate and delay |
| `frame_test.dart` | status bar, emergency stop, warnings of the server, "cannot connect", screen readers |
| `robot_link_test.dart` | the panel "ロボットとの接続": what it shows in every state of the connection to the robot, connecting and reconnecting (with a question first while the robot is connected), refusals, progress and time-out, the refresh every 2 s that ends with the panel, opening it from the first screen and from the status bar, four window sizes |
| `mapping_flow_test.dart`, `navigation_flow_test.dart`, `editor_flow_test.dart`, `lists_flow_test.dart` | whole flows of every screen against the simulated server, at phone and desktop size |
| `screens_smoke_test.dart` | every screen builds without overflow at 390x844 and 1280x800 |
| `responsive_test.dart` | every screen at eight sizes (phone, tablet, desktop; upright and on its side): no overflow, emergency stop visible and large, touch targets of 48 px, every control within reach, the panel folds away; turning the device keeps the state of the screen |
| `floating_stick_test.dart` | the movable joystick: moving by its grip, never off the screen or under the bars, the place remembered per screen and orientation and across reloads, reset and size; moving and steering do not mix; a held stick is let go (and the robot stops) when the window or the place of the stick changes |

The widget tests never use `pumpAndSettle` (the simulated robot never comes to rest); see
`test/support/harness.dart`.

## Using the app

* `http://<laptop>:5050/` is the app, served by the navigation server. The server for gRPC-Web is the
  address the page was loaded from.
* `?api=http://host:port` talks to another server. The choice is kept until the tab is closed
  (`sessionStorage`); `?api=` (empty) forgets it. The other server must allow the page's origin (CORS).
* `?demo=1` uses a simulated robot in a simulated home instead of a server. A yellow ribbon on every
  screen says so. Nothing is sent anywhere, so it is safe to try everything.
* `?demo=1&warn=1` additionally lets the simulated robot report a warning (its lidar is "off"), to see
  how warnings of the server look and what is refused meanwhile.
* The screens have addresses after the `#` (`#/mapping`, `#/editor?map=NAME`, `#/navigate`, `#/drive`,
  `#/recordings`, `#/maps`). Reloading a page is safe: every screen shows what the server reports, not
  what the app remembers. Parameters go before the `#`: `/?demo=1#/drive`.

* The joystick lies on the map. Drag the round grip at its upper left corner to put it anywhere; the stick
  itself only steers. A tap (or long press) on the grip opens a menu: "位置を戻す" and the size (小 / 中 /
  大). The place is remembered by the browser (`localStorage`) for each screen and separately for a device
  held upright and on its side.
* The button at the lower right corner of a map folds the panel away, so that the map has all the room,
  and opens it again.

## How it is built

```
lib/main.dart                 start: reads the address, chooses the real or the simulated server
lib/src/app.dart              MaterialApp, routes, the objects shared by all screens
lib/src/routes.dart           addresses of the screens
lib/src/theme.dart            colours, sizes (touch targets of at least 48 px)
lib/src/generated/            code of the contract (tool/gen_proto.sh), not edited by hand
lib/src/api/
  robot_api.dart              RobotApi: everything the screens can ask of a server; ApiException
  grpc_robot_api.dart         RobotApi over gRPC-Web; timeouts; gRPC errors -> ApiException
  rotating_stream.dart        replaces the long-lived Subscribe call by a new one now and then
  channel_factory*.dart       the gRPC-Web channel (browser) and a plain gRPC channel (tests on the VM)
  pb_ext.dart                 small helpers on the generated messages
  fake/                       FakeRobotApi: the simulated server, robot and home (demo mode, tests)
lib/src/platform/             the page address (LaunchConfig), sessionStorage and localStorage
lib/src/geometry/             map <-> pixel <-> screen maths, rectangles, angles (no Flutter widgets)
lib/src/state/                what outlives a screen: RobotSession (live stream, reconnect),
                              DriveController (joystick -> Drive calls), EditorModel, lists, messages,
                              "which action is possible now" (availability.dart)
lib/src/map/                  MapView (pan, zoom, drawing), recolouring of the map picture,
                              handles of places, choosing a pose
lib/src/widgets/              the frame around every screen (status, emergency stop, warnings),
                              joystick, dialogs, the panel "ロボットとの接続" (robot_link_panel.dart),
                              small shared widgets, formatting of numbers,
                              the sizes at which layouts change (breakpoints.dart)
lib/src/screens/              one file per screen (the editor has two)
```

Rules the code keeps:

* Screens talk to `RobotApi`, never to gRPC. `GrpcRobotApi` and `FakeRobotApi` are interchangeable; the
  widget tests and the demo mode use the fake.
* `Ack.ok == false` is an ordinary answer: the server's `message` is shown as it is. An `ApiException`
  means the server could not be reached, did not answer in time, or answered with a gRPC error.
* The live stream (`Subscribe`) is the source of truth. `RobotSession` holds the newest status, pose,
  lidar points, map, navigation status, places and routes as separate listenables, so a new pose repaints
  the map and nothing else. It reconnects after 1, 2, 4, 8, 10, 10, ... seconds and treats 6 seconds of
  silence as a lost connection.
* The frame (`AppFrame`) is outside the navigator: the emergency stop stays visible and usable on every
  screen and while a dialog is open. Messages are shown in the frame, not as snack bars.
* The connection from the server to the robot is the server's business (`GetRobotLink`, `RestartRobot`).
  The panel "ロボットとの接続" shows the server's answer and its advice as they are; it opens from the state
  card of the first screen and, while the robot does not answer, from "再接続" in the status bar of every
  screen (through `AppServices.navigatorKey`, because the frame is not below the navigator). It asks the
  server every 2 seconds while it is open and never while the app has no connection to the server. The
  reconnecting of `RobotSession` to the server is separate from it and stays automatic.
* The window sizes at which layouts change are defined once, in `WindowLayout`
  (`widgets/breakpoints.dart`): phone, tablet or desktop by the shorter side of the window; map and panel
  side by side when the window is wide or on its side, the panel below the map otherwise; lower bars on a
  phone that lies on its side. (A widget may still adapt to the room it is given itself, such as a panel
  that scrolls as a whole when it is low.) The widgets of a screen stay the same ones when the arrangement
  changes, so turning the device loses nothing.
* A joystick that is held is let go at once, and the robot stops, when the window changes its size (the
  device is turned), when the stick changes its size or place, when the pointer is lost, and when the app
  goes to the background.
* `Drive` is sent 10 times a second while a stick is held, at most one call under way at a time (on a slow
  link commands are skipped, not queued). On release one command with zero speed follows; if a command
  with speed is still under way at that moment a second zero follows its answer, so that the last word the
  server hears is "stop".

### gRPC-Web in the browser

The `grpc` package (5.2.1) sends every call as an `XMLHttpRequest`: `POST
/brickpi.nav.v1.RobotService/<Method>` with `Content-Type: application/grpc-web+proto`, `X-Grpc-Web: 1`
and `X-User-Agent: grpc-web-dart/5.2.1`, and reads the answer as binary `application/grpc-web+proto`
while it arrives. The server therefore has to flush every message of `Subscribe` and end with a trailer
frame (`0x80`) that carries `grpc-status`.

An `XMLHttpRequest` keeps everything it has received in memory until it ends. `Subscribe` never ends, so
`rotating_stream.dart` opens a new call after about 2 MiB or 5 minutes and drops the old one when the first
event of the new one arrives. The server sees two streams of one screen for a moment and must send the
current state at the start of each.

## Without internet

The app is made for a home network that may have no internet. The release build contains everything it
loads at run time:

* `tool/build_web.sh` builds with `--no-web-resources-cdn`, which puts the drawing engine (CanvasKit) into
  the build instead of loading it from `www.gstatic.com`.
* The Japanese font is part of the build: Noto Sans JP, Regular and Bold, in `assets/fonts/`. It is
  registered under the family name `Roboto` on purpose (see `pubspec.yaml`): that is the family Flutter's
  web engine uses for every text, and it downloads one from `fonts.gstatic.com` when the app does not bring
  a family of that name. With the entry all text, Japanese included, is drawn with the bundled font.
* `web/flutter_bootstrap.js` points the engine's "missing glyph" fallback to `fallback_fonts/` on the same
  server instead of `fonts.gstatic.com`. That directory does not exist; a character that Noto Sans JP does
  not contain (some emoji, rare scripts in a name typed by the user) is drawn as an empty box. To support
  more, put the font files the engine asks for into `web/fallback_fonts/`.
* The strings `www.gstatic.com/flutter-canvaskit` and `fonts.gstatic.com/s/` still occur in the built
  JavaScript as unused defaults of the engine. Checked with a browser that cannot reach any other host:
  no request leaves the server the app was loaded from.
* The build needs no particular server: any static file server works, from the site root. To serve it
  from a sub-path, build with `flutter build web --release --no-web-resources-cdn --base-href /sub/path/`.

The build is about 42 MB on disk because it contains several variants of the engine; a browser loads
one of them, the app (3.5 MB) and the two font files (9 MB).

## Licences

* Noto Sans JP 2.004 (`assets/fonts/NotoSansJP-Regular.otf`, `NotoSansJP-Bold.otf`), unchanged:
  © 2014-2021 Adobe (http://www.adobe.com/). "Noto" is a trademark of Google Inc. Licensed under the SIL
  Open Font License, Version 1.1. The licence text is `assets/fonts/OFL.txt`; it is part of the build
  (`assets/assets/fonts/OFL.txt`, next to the fonts), and the font files carry the copyright and licence
  notice in their own name tables.
* Material Icons (part of Flutter, reduced by the build to the icons in use): Apache License 2.0.
* The packages in `pubspec.yaml`: `grpc` Apache-2.0; `protobuf`, `fixnum`, `web`, `material_ui` and
  Flutter itself BSD-3-Clause. Flutter collects the licence texts of everything compiled into the app in
  `assets/NOTICES` of the build.

## Dependencies, and why

| Package | Why |
| --- | --- |
| `material_ui` | the Material widgets (with this Flutter version they come as a package of their own) |
| `grpc` | the gRPC-Web client |
| `protobuf`, `fixnum` | run time of the generated code (`fixnum` for 64-bit fields in the browser) |
| `web` | `sessionStorage` for `?api=` |
| `fake_async` (dev) | tests of timers: reconnect pauses, send rate |
| `flutter_lints` (dev) | the lint rules in `analysis_options.yaml` |

State is kept with `ValueNotifier` / `ChangeNotifier` and one `InheritedWidget` (`AppScope`); navigation
uses the Navigator with named routes. No state-management or routing package is needed for an app of this
size.
