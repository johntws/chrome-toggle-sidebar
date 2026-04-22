# Chrome Sidebar Toggle

Overrides **Cmd+S** in Google Chrome to toggle **Collapse Tabs / Expand Tabs** instead of triggering "Save As". Only affects Chrome — all other apps keep their normal Cmd+S behavior.

## Build

```bash
swift build -c release
```

The binary is at `.build/release/ChromeSidebarToggle`.

## Run

```bash
.build/release/ChromeSidebarToggle
```

On first run, macOS will prompt you to grant **Accessibility** permissions in **System Settings > Privacy & Security > Accessibility**. You must grant this and restart the app.

## Run at Login (optional)

1. Build a release binary: `swift build -c release`
2. Copy it somewhere permanent: `cp .build/release/ChromeSidebarToggle /usr/local/bin/`
3. Create a Launch Agent at `~/Library/LaunchAgents/com.chrome-sidebar-toggle.plist`:

```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.chrome-sidebar-toggle</string>
    <key>ProgramArguments</key>
    <array>
        <string>/Users/JONATEH/projects/chrome-sidebar-toggle/build/release/ChromeSidebarToggle</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <true/>
</dict>
</plist>
```

4. Load it: `launchctl load ~/Library/LaunchAgents/com.chrome-sidebar-toggle.plist`

## Stop

Press **Ctrl+C** in the terminal, or if using the Launch Agent:

```bash
launchctl unload ~/Library/LaunchAgents/com.chrome-sidebar-toggle.plist
```
