<img src="docs/logo.png" width="160" alt="Maccydoro logo: a red kitchen timer shaped like an apple">

# Maccydoro

A small Pomodoro timer for the macOS menu bar that makes sure you take your breaks.

Set how long you want to focus and start. When the time is up, all your screens go dark
and only the break timer stays lit. You can take the break, skip it, or keep working for
a few more minutes.

Maccydoro is not related to the [Maccy](https://github.com/p0deje/Maccy) clipboard manager,
and is not affiliated with or endorsed by Apple.

![The break screen: a large countdown on a darkened screen, with buttons to work 5 more minutes or skip the break](docs/break.png)

## Features

- Suggests a break of one fifth of your focus time: 10 minutes for 50, 5 for 25
- Shows the countdown in the menu bar
- Darkens every connected screen during a break and blocks clicks on the apps behind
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
git clone https://github.com/mischiedorian/maccydoro.git
cd maccydoro
./install.sh
```

The script checks your Mac, builds the app, moves it to Applications and opens it. It also
asks whether you want to set up [Do Not Disturb](#do-not-disturb), which is optional.

A timer icon appears in the menu bar, with the setup panel open below it. The app has no
Dock icon.

To start it automatically, add it in **System Settings > General > Login Items**.

## Use

<img src="docs/setup.png" width="280" alt="The setup panel, with focus time, break time, a Do Not Disturb checkbox and a Start focus button">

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

### Do Not Disturb

Tick **Do Not Disturb during focus** to silence notifications while you work. It is off by
default.

Unless you set it up during the install, macOS asks you to add a shortcut called
**Maccydoro Focus Switch**. Click **Add Shortcut**. It is needed because macOS lets apps
change Focus only through the Shortcuts app. Keep the shortcut and its name, or this
option stops working.

Do Not Disturb turns off at the break, when you stop, and when you quit. If another Focus
was on before, such as Personal or Work, it comes back.

If your devices share their Focus, your iPhone goes quiet too. You can change this in
**System Settings > Focus > Share across devices**.

## Troubleshooting

**I can't see the timer icon.** The menu bar may be full, especially on a MacBook with a
notch. Quit or hide a few other menu bar icons. Opening Maccydoro again from Applications
also shows the panel.

**Do Not Disturb doesn't turn on.** Open the panel. If it says a shortcut is needed, click
**Add…** and then **Add Shortcut**.

## Update

Run this in the `maccydoro` folder. It closes the app, so finish your session first:

```sh
git pull
./install.sh
```

## Uninstall

Quit Maccydoro from its panel, then delete it from Applications. If you used Do Not
Disturb, also delete **Maccydoro Focus Switch** in the Shortcuts app.

## Development

The app is written in Swift with SwiftUI and AppKit, and has no dependencies. Open
`Package.swift` in Xcode to edit it, and run the tests with:

```sh
swift test
```

`./build.sh` builds `build/Maccydoro.app` without installing it.

To try a whole session quickly, make each "minute" last one second. This works in debug
builds only:

```sh
swift build && MACCYDORO_SECONDS_PER_MINUTE=1 .build/debug/Maccydoro
```

| Path | Contents |
| --- | --- |
| `Sources/MaccydoroCore` | Timer and Do Not Disturb logic, without any UI |
| `Sources/Maccydoro` | Menu bar item, setup panel and break screen |
| `Tests` | Tests for `MaccydoroCore` |
| `Resources` | The app icon, and the signed shortcut that switches Focus |
| `scripts/make-dnd-shortcut.py` | Rebuilds that shortcut |
