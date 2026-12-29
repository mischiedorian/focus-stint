<img src="docs/logo.png" width="160" alt="FocusStint logo: a red kitchen timer shaped like an apple">

# FocusStint

A small Pomodoro timer for the macOS menu bar that makes sure you take your breaks.

Set how long you want to focus and start. When the time is up, all your screens go dark
and only the break timer stays lit. You can take the break, skip it, or keep working for
a few more minutes.

![The break screen: a large countdown on a darkened screen, with buttons to work 5 more minutes or skip the break](docs/break.png)

## Features

- Suggests a break of one fifth of your focus time: 10 minutes for 50, 5 for 25
- Shows the countdown in the menu bar
- Darkens every connected screen during a break and blocks clicks on the apps behind
- Shows how much you focused each day of the last year, saved in iCloud Drive
- Lets you choose your own focus times, and a light or dark look
- Can turn on Do Not Disturb while you focus, then bring back the Focus you had before

## Install

There is no ready-made download yet, so a script builds the app on your Mac and installs it.

**You need:**

- macOS 14 or later
- [Xcode](https://apps.apple.com/app/xcode/id497799835) 16 or later, opened once to finish
  its setup

So far the app has only been tested on macOS 27 with Xcode 27.

**Open Terminal and run:**

```sh
git clone https://github.com/mischiedorian/focus-stint.git
cd focus-stint
./install.sh
```

The script checks your Mac, builds the app, moves it to Applications and opens it. It also
asks whether you want to set up [Do Not Disturb](#do-not-disturb), which is optional.

A timer icon appears in the menu bar, with the setup panel open below it. The app has no
Dock icon.

To start it automatically, add it in **System Settings > General > Login Items**.

## Use

<img src="docs/setup.png" width="352" alt="The setup panel, with focus time, break time, a Do Not Disturb checkbox and a Start focus button">

1. **Click the timer icon** in the menu bar.
2. **Set the focus time.** Type the minutes, or pick 25, 50 or 90. The break is suggested
   for you, and you can change it.
3. **Click Start focus.** The panel closes and the countdown runs in the menu bar. Click
   it to see when the break starts, or to stop.
4. **When the screens go dark, take your break,** or choose:
   - **Work 5 more min** to keep going. Change the minutes with − and +. A full break
     follows afterwards.
   - **Skip break** to end the break now.
5. **When the break ends,** a sound plays and the screens return to normal. The next
   session starts when you start it.

If your Mac sleeps past the end of the focus time, that sleep counts as break time.

### Settings

Click **Settings…** in the panel to change:

- **Focus times:** the three buttons in the panel, 25, 50 and 90 minutes at first
- **Appearance:** Light, Dark, or System to follow your Mac. The break screen is always
  dark.

Both are saved in iCloud Drive and shared between your Macs. The latest change wins.

### Statistics

The panel shows how long you focused today. Click **Statistics** for your totals, your
streak of days in a row, and a heatmap of the last year. Point at a day to see its hours
and minutes.

![The statistics window: totals above a heatmap with one square per day, darker for days with less focus](docs/statistics.png)

Only focus time counts: not breaks, and not time while your Mac sleeps. If you stop early,
the minutes you did still count.

Your statistics are saved in the **FocusStint** folder in iCloud Drive. If you use FocusStint
on several Macs with the same Apple Account, their time is added together. Without iCloud
Drive, they stay on your Mac.

### Do Not Disturb

Tick **Do Not Disturb during focus** to silence notifications while you work. It is off by
default.

Unless you set it up during the install, macOS asks you to add a shortcut called
**FocusStint Switch**. Click **Add Shortcut**. It is needed because macOS lets apps
change Focus only through the Shortcuts app. Keep the shortcut and its name, or this
option stops working.

Do Not Disturb turns off at the break, when you stop, and when you quit. If another Focus
was on before, such as Personal or Work, it comes back.

If your devices share their Focus, your iPhone goes quiet too. You can change this in
**System Settings > Focus > Share across devices**.

## Update

Run this in the `focus-stint` folder. It closes the app, so finish your session first:

```sh
git pull
./install.sh
```

## Uninstall

Quit FocusStint from its panel, then delete it from Applications. If you used Do Not
Disturb, also delete **FocusStint Switch** in the Shortcuts app.

To delete your statistics and settings too, remove the **FocusStint** folder from iCloud Drive and from
`~/Library/Application Support`.

## Development

The app is written in Swift with SwiftUI and AppKit, and has no dependencies. Open
`Package.swift` in Xcode to edit it, and run the tests with:

```sh
swift test
```

`./build.sh` builds `build/FocusStint.app` without installing it.

To try a whole session quickly, make each "minute" last one second. This works in debug
builds only:

```sh
swift build && FOCUSSTINT_SECONDS_PER_MINUTE=1 .build/debug/FocusStint
```

| Path | Contents |
| --- | --- |
| `Sources/FocusStintCore` | Timer, statistics, settings and Do Not Disturb logic, without any UI |
| `Sources/FocusStint` | Menu bar item, setup panel, windows and break screen |
| `Tests` | Tests for `FocusStintCore` |
| `Resources` | The app icon, and the signed shortcut that switches Focus |
| `scripts/make-dnd-shortcut.py` | Rebuilds that shortcut |
