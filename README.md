|Old|New|
|---|---|
|<img width="374" height="180" alt="image" src="https://github.com/user-attachments/assets/67d6dacf-7ef6-4c7c-9d49-56e3683ed003" />| <img width="369" height="199" alt="image" src="https://github.com/user-attachments/assets/4b43559f-532a-4dfc-8ad8-52b1cbd9895b" /> |

# Volume Enhancer for Windows 11

Brings back the Windows 10 style volume flyout that also shows what's
currently playing with **Previous / Play-Pause / Next** controls and album cover -
the media part Microsoft removed from the Windows 11 volume popup.

When you change the volume, or the track changes ([if set true](https://github.com/evilstdio/Enhanced-Volume-Bar/blob/main/VolumeEnhancer.ps1#L4)), a rounded flyout appears
showing:

- the volume level, draggable slider, and a **toggle mute** speaker icon
- the current **title**, **artist**, and **album / video cover**
- buttons to rewind / play - pause / skip

It runs quietly in the system tray. No install, no dependencies - it's a
single PowerShell script that uses APIs already built into Windows.

### Changelog:

- added track progress + seek
- changed the layout slightly

## How it works

| Part | API used |
|------|----------|
| Volume read / set / mute | Core Audio COM (`IAudioEndpointVolume`) |
| "Now playing" + transport controls | WinRT `GlobalSystemMediaTransportControlsSessionManager` — the same media API Windows itself uses |
| The flyout UI | WPF (runs on Windows PowerShell 5.1) |

## Run it

Double click **`Start Volume Enhancer.vbs`** - it starts silently and puts an icon in the system tray.

To quit: **right click the tray icon and press Exit**.
Left click the tray icon (or "Show now playing") to pop the flyout on demand.

> It must run on **Windows PowerShell 5.1** (`powershell.exe`, ships with
> Windows), not PowerShell 7 (`pwsh`) — the WinRT media API is only reachable
> from 5.1. The launcher already uses the right one.

## Start automatically with Windows

1. Press `Win + R`, type `shell:startup`, press Enter.
2. Copy **`Start Volume Enhancer.vbs`** (or a shortcut to it) into that folder.

## Settings

Open `VolumeEnhancer.ps1` in a text editor and edit the block at the top:

```powershell
$AutoHideMs        = 3000     # how long the flyout stays visible (ms)
$ShowOnTrackChange = $false   # pop the flyout automatically when the song changes
$SuppressNativeOsd = $true    # hide Windows own OSD 
$Position          = 'Bottom' # 'Top' or 'Bottom'
$TopMargin         = 12       # gap from top edge    when Position = 'Top'
$BottomClearance   = 8        # gap from bottom edge when Position = 'Bottom'
```

## Hiding the native Windows volume pill

By default this tool shows **only its own flyout**, the little Windows volume
pill does not appear at all.

On current Windows 11 builds that pill can't be hidden the "normal" way: it's a
protected shell surface drawn straight into the compositor.

Instead, this tool takes a different route. The native pill only appears because
Windows handles the volume key. So the app installs a low-level keyboard hook,
intercepts the Volume Up / Down / Mute keys, changes the volume itself, and
swallows the key so Windows never sees it, meaning Windows never shows its OSD.
Only this flyout does.

Notes:

- This covers the **keyboard/media volume keys** (the usual way the OSD pops up).
  Changing volume another way (the taskbar slider, per-app mixer, some apps)
  doesn't trigger the Windows OSD anyway, and this flyout still updates to match.
- Each key press steps the volume by 2% and unmutes on the way up, same as
  Windows.
- If the volume keys ever stop responding, it's this hook - set
  `$SuppressNativeOsd = $false` (the native pill comes back, and you may prefer
  `$Position = 'Top'` so the two don't overlap). The hook is removed the instant
  the app exits.
