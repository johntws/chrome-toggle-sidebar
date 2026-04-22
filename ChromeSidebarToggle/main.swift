import Cocoa
import ApplicationServices

/// Global reference to the event tap, so the callback can re-enable it on timeout.
var gEventTap: CFMachPort?

/// Recursively search the accessibility tree for a button whose AXDescription
/// matches one of the target labels, then press it.
func findAndPressButton(_ element: AXUIElement, targets: [String], depth: Int = 0, maxDepth: Int = 10) -> String? {
    if depth > maxDepth { return nil }

    var role: CFTypeRef?
    AXUIElementCopyAttributeValue(element, kAXRoleAttribute as CFString, &role)
    let r = (role as? String) ?? ""

    if r == "AXButton" {
        var desc: CFTypeRef?
        AXUIElementCopyAttributeValue(element, kAXDescriptionAttribute as CFString, &desc)
        if let d = desc as? String, targets.contains(d) {
            AXUIElementPerformAction(element, kAXPressAction as CFString)
            return d
        }
    }

    var children: CFTypeRef?
    guard AXUIElementCopyAttributeValue(element, kAXChildrenAttribute as CFString, &children) == .success,
          let kids = children as? [AXUIElement] else { return nil }
    for kid in kids {
        if let found = findAndPressButton(kid, targets: targets, depth: depth + 1, maxDepth: maxDepth) {
            return found
        }
    }
    return nil
}

func toggleSidebarTabs() {
    guard let app = NSWorkspace.shared.frontmostApplication,
          app.bundleIdentifier == "com.google.Chrome" else { return }

    let appElement = AXUIElementCreateApplication(app.processIdentifier)
    var windows: CFTypeRef?
    guard AXUIElementCopyAttributeValue(appElement, kAXWindowsAttribute as CFString, &windows) == .success,
          let wins = windows as? [AXUIElement] else {
        print("No Chrome windows found")
        return
    }

    // Pick the largest window (by width) to avoid tooltip/popup overlays that
    // Chrome may surface as wins.first when the cursor hovers over a link.
    let win: AXUIElement? = wins.max(by: { a, b in
        func width(_ el: AXUIElement) -> Double {
            var sizeVal: CFTypeRef?
            guard AXUIElementCopyAttributeValue(el, kAXSizeAttribute as CFString, &sizeVal) == .success,
                  let sizeStr = sizeVal,
                  CFGetTypeID(sizeStr) == AXValueGetTypeID() else { return 0 }
            var size = CGSize.zero
            AXValueGetValue(sizeStr as! AXValue, .cgSize, &size)
            return size.width
        }
        return width(a) < width(b)
    })

    guard let win = win else {
        print("No Chrome windows found")
        return
    }

    // Chrome labels this button "Collapse Tabs" or "Expand Tabs" depending on state
    if let result = findAndPressButton(win, targets: ["Collapse Tabs", "Expand Tabs"]) {
        // print("Triggered: \(result)")
    } else {
        print("Could not find Collapse/Expand Tabs button in Chrome window")
    }
}

// --- Event tap ---

func eventTapCallback(proxy: CGEventTapProxy, type: CGEventType, event: CGEvent, refcon: UnsafeMutableRawPointer?) -> Unmanaged<CGEvent>? {
    // Re-enable the tap if macOS disabled it due to timeout
    if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
        if let tap = gEventTap {
            CGEvent.tapEnable(tap: tap, enable: true)
            print("Event tap re-enabled (was disabled by \(type == .tapDisabledByTimeout ? "timeout" : "user input")).")
        }
        return Unmanaged.passRetained(event)
    }

    guard type == .keyDown else {
        return Unmanaged.passRetained(event)
    }

    let keycode = event.getIntegerValueField(.keyboardEventKeycode)
    let flags = event.flags

    // Debug: log all Cmd key presses
    if flags.contains(.maskCommand) {
        print("keyDown: keycode=\(keycode) flags=\(flags.rawValue)")
    }

    // Cmd+S: keycode 1, command flag set, no other modifier keys
    // Mask to only the modifier key bits, ignoring device-dependent flags
    let modifiersOnly = flags.intersection([.maskCommand, .maskShift, .maskAlternate, .maskControl])

    if keycode == 1 && modifiersOnly == .maskCommand {
        if let app = NSWorkspace.shared.frontmostApplication,
           app.bundleIdentifier == "com.google.Chrome" {
            print("Cmd+S detected in Chrome, toggling sidebar...")
            DispatchQueue.main.async {
                toggleSidebarTabs()
            }
            return nil // suppress Cmd+S in Chrome
        }
    }

    return Unmanaged.passRetained(event)
}

// --- Main ---

print("ChromeSidebarToggle: Starting...")
print("Cmd+S in Google Chrome will toggle Collapse/Expand Tabs.")
print("Press Ctrl+C to quit.\n")

let trusted = AXIsProcessTrustedWithOptions(
    [kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary
)
if !trusted {
    print("Accessibility permission required. Grant it in System Settings > Privacy & Security > Accessibility, then restart.")
}

let eventMask: CGEventMask = (1 << CGEventType.keyDown.rawValue)

guard let eventTap = CGEvent.tapCreate(
    tap: .cghidEventTap,
    place: .headInsertEventTap,
    options: .defaultTap,
    eventsOfInterest: eventMask,
    callback: eventTapCallback,
    userInfo: nil
) else {
    print("ERROR: Failed to create event tap. Ensure accessibility permissions are granted.")
    exit(1)
}

// Store in global so the callback can re-enable on timeout
gEventTap = eventTap

let runLoopSource = CFMachPortCreateRunLoopSource(kCFAllocatorDefault, eventTap, 0)
CFRunLoopAddSource(CFRunLoopGetCurrent(), runLoopSource, .commonModes)
CGEvent.tapEnable(tap: eventTap, enable: true)

print("Event tap active.")
CFRunLoopRun()
