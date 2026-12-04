# Plimsoll

A small Mac app that shows how much of your Claude Code subscription you've used. It lives in the menu bar, and there's a desktop widget too, so you can see at a glance how close you are to a limit before you hit it.

<img src="docs/screenshots/dropdown.png" width="300" alt="The Plimsoll dropdown showing session, weekly and per-model usage bars with reset times">

<img src="docs/screenshots/widgets.png" width="600" alt="The small and medium Claude Usage widgets, with a ring for the session, the week and the premium model">

## What you get

- **In the menu bar:** the Claude mark and something like `5h 42%`. That's whichever limit you're closest to. The mark turns from green to yellow (50%), orange (75%) and red (90%), and grey when there are no numbers yet or the last ones are more than 15 minutes old.
- **Click it** to see all your limits: the 5-hour session, the weekly limit for all models, and the weekly limit for your plan's premium model if it has one. Each shows when it resets, in your own time zone. If your Claude sign-in is about to expire, you'll get a heads-up here too.
- **A desktop widget** in small or medium size, with a ring for each limit, a bit like the Batteries widget. When a limit resets, its ring drops to 0% on its own. If the app isn't running, the widget fades out after 15 minutes so you know the numbers are old.

The numbers are for your whole Claude account, so they include usage from your other computers too.

## What you need

- A Mac on **macOS 27.2 or later** (that's what the Xcode project currently targets).
- **Xcode**, the latest version.
- **Claude Code**, installed and signed in with a Claude subscription. If typing `claude` in Terminal works, you're set.
- An **Apple ID** added to Xcode (Xcode → Settings → Accounts). A free one is fine; you don't need a paid developer account.

## Running it on your Mac

1. Download the code:
   ```sh
   git clone https://github.com/ArunaRandika/Plimsoll.git
   cd Plimsoll
   open Plimsoll.xcodeproj
   ```
2. Tell Xcode to sign the app as you. Click the blue **Plimsoll** project at the top of the file list. Then, for **both** targets, **Plimsoll** and **Plimsoll AppExtension**, open **Signing & Capabilities** and pick your own name under **Team**.
   - If Xcode says the bundle identifier is already taken, change `com.arunarandika` to something of your own, like `com.yourname`. Do this in both targets. The widget's identifier must stay the app's identifier with `.PlimsollWidget` on the end, otherwise macOS quietly ignores the widget.
3. At the top of the window, pick the **MyApp** scheme and **My Mac**, then press **⌘R**.
4. Look at the top-right of your screen. The Claude mark with a percentage should appear in the menu bar within a few seconds. There's no Dock icon and no window; that's on purpose.

### Adding the widget

Right-click an empty spot on your desktop, choose **Edit Widgets…**, search for **Claude Usage** and drag it onto the desktop. You can also add it to Notification Center.

### Keeping it running

When you run the app from Xcode, it stops as soon as you stop it in Xcode. To keep it around for good, build a copy into your Applications folder:

```sh
xcodebuild -project Plimsoll.xcodeproj -scheme MyApp -configuration Release \
  -destination 'platform=macOS' -derivedDataPath /tmp/plimsoll-build build
ditto /tmp/plimsoll-build/Build/Products/Release/Plimsoll.app /Applications/Plimsoll.app
open /Applications/Plimsoll.app
```

Then click the menu bar item and tick **Launch at login**. If the box unticks itself, open System Settings → General → Login Items, allow Plimsoll there, and tick it again.

Only run one copy at a time. If you see two Plimsoll items in the menu bar, quit the one you started from Xcode.

## How it works

Once a minute, Plimsoll runs `claude -p "/usage" --output-format json` and reads the result. This is the same information you get when you type `/usage` in Claude Code. It doesn't use any tokens or cost anything; `claude` just asks Anthropic for your current usage, the same way `/usage` does. Each check takes about two seconds, and `claude` briefly uses around 250 MB of memory while it runs. The app itself uses about 35 MB and the widget about 9 MB. Checks pause while your Mac is asleep and run again as soon as it wakes.

Widgets on macOS are sandboxed and can't run programs, so the app writes the latest numbers to a small file, `~/Library/Application Support/Plimsoll/widget/snapshot.json`, and the widget reads that. The file only holds percentages and reset times, never your sign-in details. The widget has permission to read that one folder and nothing else.

## When something looks wrong

- **The Claude mark is grey and the dropdown says `notFound`.** Plimsoll can't find `claude`. (Grey on its own means the numbers are more than 15 minutes old; the red line in the dropdown says why.) It looks in the usual install locations (`/opt/homebrew/bin`, `/usr/local/bin`, `~/.local/bin`, `~/.claude/local`, `~/.bun/bin`) and then asks your login shell. Check that `which claude` works in Terminal.
- **The widget isn't in the widget gallery.** Make sure both targets are signed with your team (step 2), not "Sign to Run Locally"; macOS hides widgets from apps signed without a team. After fixing it, run the app again. If it still doesn't show, run `killall chronod` in Terminal to restart the widget service. It restarts by itself.
- **The widget says "Open Plimsoll to start".** The app hasn't saved any numbers yet. Start it and wait a few seconds.
- **The widget looks faded.** The numbers are more than 15 minutes old, which usually means the app isn't running.
- **A limit shows "Unknown".** That line of `/usage` output couldn't be read. You can see the raw numbers with `cd PlimsollCore && swift run plimsoll-probe`.

## Removing it

Untick **Launch at login**, quit Plimsoll from its menu, delete `/Applications/Plimsoll.app`, and delete the folders `~/Library/Application Support/Plimsoll` and `~/Library/Containers/com.arunarandika.Plimsoll.PlimsollWidget` (the widget's sandbox; the name follows your bundle identifier if you changed it).

## For developers

The logic lives in a Swift package, `PlimsollCore`, which you can test without Xcode:

```sh
cd PlimsollCore
swift test               # parser, dates and time zones, widget timing rules, the process runner
swift run plimsoll-probe # fetch your real numbers once and print them
```

The code is split so each piece only knows what it needs:

| Part | What's in it |
|---|---|
| `PlimsollCore/Sources/PlimsollDomain` | The usage data types and the rules about them, like when a limit counts as reset or the data as stale. No file or process access. |
| `PlimsollCore/Sources/PlimsollStorage` | Reading and writing the snapshot file that the app shares with the widget. |
| `PlimsollCore/Sources/PlimsollCLI` | Finding and running `claude`, and making sense of what `/usage` prints. |
| `Plimsoll/` | The menu bar app: a view model that polls and shares the numbers, plus the SwiftUI views. |
| `Plimsoll App/` | The widget. It only links the domain and storage parts, so it never contains any code that runs programs. |
