# Optimus Popularis Manager

Optimus Popularis Manager is a macOS configurator for the Optimus Popularis
keyboard. The main window uses the existing device-aware configurator for
application profiles, per-key image writes, brightness, and local macro drafts.
The experimental Layers/Macros window is available separately from the main
window.

## MVP architecture

The experimental Swift/SwiftUI MVP includes:

- JSON project configuration for layers, conditions, displays, actions, and
  macros in `Application Support/OptimusPopularisManager/Project.json`.
- `LayerEngine` and `ConditionEngine` for priority, fallback, active/running
  application, and keyboard input language conditions.
- `ActionExecutor` for macros, shell commands, AppleScript, Automator,
  Shortcuts, clipboard operations, key events, and text insertion.
- `MockTransport`, `MSDTransport`, and a deliberately unimplemented
  `LiveTransport` placeholder. The app does not reverse-engineer or write the
  live USB HID protocol.
- A three-zone SwiftUI configurator: layer list, 78-key virtual keyboard,
  and Display/Action inspector with macro editing.
- The experimental MVP interface is Mock-only. Physical keyboard images and
  brightness are handled by the main configurator; the MVP does not write
  layer frames to the device.
- A `hidutil` helper for VID `0x4d9` / PID `0x22` consumer-control devices.
  It is only run explicitly from the Tools menu.

The main configurator detects the mounted `VOPTIMUS` storage directory and
uses the existing per-key file-write implementation for images and the
`order.sys` brightness command. It does not use a live USB HID protocol. The
experimental MVP's Mock transport is virtual-only; its MSD and Live transport
transports do not send frames to the keyboard and are intentionally not
selectable in the MVP interface.

Use **Считать изображения** to preview packed RGB frames already present in
`VOPTIMUS/dynamic`. The displayed brightness value is read from `order.sys`.
Both indicate storage contents only; this app cannot confirm that the keyboard
firmware has applied them.

> **Important:** GIFs and videos are currently imported as a single still
> frame. Macro definitions are saved on the Mac and are not yet sent to the
> keyboard. Animated playback and on-device macros need verification against
> the physical keyboard and its firmware protocol.

## What the app can do

- Show a visual layout of the keyboard's 78 display keys.
- Select a key in the layout to reveal its image and macro actions in the
  right-hand inspector. Right-click a key for the same contextual actions.
- Set a key image by dragging an image onto the key.
- Import PNG, JPEG, GIF, TIFF, BMP, HEIC, MOV, MP4, or M4V from a key's
  right-click menu. GIFs use their first frame; videos use a frame at the
  beginning. The image is fitted to the display without stretching and
  converted to the keyboard's pixel format.
- Create an image profile for an installed application and switch profiles
  manually or automatically when the active application changes.
- Edit a macro definition for a key, enter steps manually, or record keyboard
  shortcuts while the recorder is focused. The editor allows up to 32 lines.
- Adjust keyboard brightness from the main keyboard window when `VOPTIMUS` is
  mounted.

The inspector also includes **Theme** and **Strip** sections to reflect the
keyboard configurator layout; these sections are visibly marked as not yet
available.

Images and macro definitions are stored locally under:

```text
~/Library/Application Support/OptimusPopularisManager/Profiles/
```

Each application profile uses its application bundle identifier as its folder
name. The default profile uses `__default__`.

### Macro step format and current limits

Enter one action per line in the macro editor:

```text
KEY:⌘S
TEXT:Example text
WAIT:250
```

The legacy editor can record key presses and modifier keys into `KEY:` lines.
These definitions are drafts stored on the Mac only. The separate experimental
Layers/Macros window can execute local actions, but neither editor programs
macros into the keyboard.

## Requirements

- macOS 13 or later; the project supports Apple silicon Macs.
- Xcode (including Command Line Tools) to build locally.
- Optimus Popularis keyboard for testing device communication. The app can
  launch without the keyboard connected.

### Accessibility and mock testing

1. In the main window, check that the status says the `VOPTIMUS` volume was
   found. If not, reconnect the keyboard and click **Проверить**.
2. Select a key and choose **Загрузить изображение…**. The app writes that key
   only; it does not perform a bulk device update.
3. Use the brightness slider to send a brightness command.
4. Open **Слои / макросы** to test the experimental local layer and macro UI.
   In that window, select an `always` layer to see preview changes in Mock.
5. Grant Accessibility only if testing local key or text macro steps. Use
   **Настроить доступ** to open macOS privacy settings, then return and verify
   the status.

The Macro editor rejects more than 32 steps. Macro definitions are saved on
the Mac; the experimental window can execute local actions, but macros are not
programmed into the keyboard. `CGEvent` key and text actions require
Accessibility permission. Shell, AppleScript, Automator, and Shortcuts actions
run local macOS processes only.

### HID consumer-control helper

Open **Tools → Fix Caps Lock / Consumer Control**. The app runs:

```text
hidutil property --matching '{"VendorID":1961,"ProductID":34,"DeviceUsagePage":12,"DeviceUsage":1}' --set '{"DeviceEnabled":0}'
```

The helper is never applied automatically. HID properties can reset after
reboot. Caps Lock remapping is not changed by this action.

The app looks for a mounted volume containing a `VOPTIMUS` directory; it does
not require the volume to have a particular name.

### Diagnostics and device write errors

The app records a local plain-text diagnostic log at:

```text
~/Library/Application Support/OptimusPopularisManager/Diagnostics.log
```

Use **Экспорт лога…** in the main window to save a copy to share when
reporting a problem. The log records app/macOS versions, the detected volume's
free and total capacity, device file paths relative to `VOPTIMUS`, byte
counts, brightness command text, and write errors. It does not record image
contents or the full path of the selected media. To diagnose a problem, launch
the app with the keyboard connected, reproduce the brightness or image-write
failure once, then export and share the log. If a write reports that the volume
is out of space, stop retrying bulk transfers and check the mounted volume's
available capacity. Do not format the keyboard volume.

## Build and run with Xcode

1. Clone the repository and open `OptimusPopularisManager.xcodeproj` in Xcode.
2. Select the shared **OptimusPopularisManager** scheme and **My Mac** as the
   run destination.
3. Choose **Product → Build** (`⌘B`) or **Product → Run** (`⌘R`).
4. To run the unit tests, choose **Product → Test** (`⌘U`).

The project has no third-party package dependencies. The minimum deployment
target is macOS 11.

### Build from Terminal

From the repository root, build a Release app bundle:

```sh
xcodebuild \
  -project OptimusPopularisManager.xcodeproj \
  -scheme OptimusPopularisManager \
  -configuration Release \
  -destination 'generic/platform=macOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  build
```

The app bundle will be at:

```text
build/Build/Products/Release/OptimusPopularisManager.app
```

To run the tests on the current Mac:

```sh
xcodebuild \
  -project OptimusPopularisManager.xcodeproj \
  -scheme OptimusPopularisManager \
  -configuration Debug \
  -destination 'platform=macOS' \
  -derivedDataPath build \
  CODE_SIGNING_ALLOWED=NO \
  test
```

## Download a CI build

The **macOS app build** GitHub Actions workflow builds the Release app, runs
the test scheme, opens the app briefly as a launch check, and uploads
`OptimusPopularisManager-macOS.zip`.

1. Open the repository's **Actions** tab.
2. Select a successful **macOS app build** run for the branch or pull request
   you want to test.
3. Download the `OptimusPopularisManager-macOS` artifact and unzip it.
4. Open `OptimusPopularisManager.app`. For a test build that macOS has not
   verified, use Finder's **Control-click → Open** flow if Gatekeeper asks for
   confirmation.

These are development artifacts, not signed/notarized release installers.

## First use

1. Connect the keyboard and wait for its storage volume to appear in Finder.
2. Launch the app. The configurator window opens even when the device is
   disconnected. Its status reports whether a mounted volume contains
   `VOPTIMUS`; this confirms storage detection, not that the keyboard firmware
   accepted a command.
3. Click a key to select it. Use **Загрузить изображение…** in the inspector,
   or right-click it and choose **Загрузить изображение, GIF или видео
   (первый кадр)…**. A click selects the key; it does not start a drag.
4. First test with one harmless PNG on a key whose display you can easily
   identify. The app writes the converted fixed-size image file to the
   keyboard volume. Check the status message for a successful file write, then
   verify the physical key display yourself. Image orientation, colors, and
   whether this firmware consumes that file format still require confirmation
   on the device.
5. Use **Проверить** to refresh the connection status. Mass resend of all key
   image and layout files is intentionally disabled: on a full device volume it
   can overwrite every screen, and firmware acceptance is not verified.
6. Test the brightness slider separately and confirm the physical result.
   Avoid relying on the local macro editor: its definitions are not sent to or
   executed by the keyboard.
7. Use **＋ Добавить приложение…** in the left profile list to add a profile.
   Select a profile there, or enable **Переключать по активному приложению**
   in the **Профиль** inspector to switch automatically.
8. Select a key and choose **Настроить макрос…** in the inspector, or
   right-click the key, to create or record a local macro definition.

When the keyboard is disconnected, you can still try the app's local UI,
profiles, and macro editor, but changes cannot be written to the device.
Device writes, brightness commands, frame appearance/orientation, and whether
the current firmware consumes the written files need to be tested with the
physical keyboard. The app currently sends only explicitly changed key images;
bulk layout and image resending is disabled until the file format and update
sequence are confirmed. In particular, GIF/video import only writes a static
image; it does not animate the display.

The original Configurator's full layer/condition and display/action plugin
model is not implemented yet. The macro editor currently stores local drafts
only; neither those definitions nor macro execution on the keyboard are
implemented. These features require confirming the keyboard's firmware file
and command formats before claiming device support.

## Current limitations and follow-up

- No animated GIF/video playback or animation effects are written to the
  keyboard. First-frame import is the safe static fallback until the firmware
  protocol and display update rate are confirmed.
- Macro definitions are not transmitted to or executed by the keyboard yet.
  Confirm its supported 32-step format before relying on macros.
- Test storage detection, image updates, brightness, and macros with the
  physical keyboard on the target macOS release and Apple silicon hardware.
