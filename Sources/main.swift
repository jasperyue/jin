import AppKit

let delegate = AppDelegate()
let app = autoreleasepool { NSApplication.shared }
app.delegate = delegate
app.setActivationPolicy(.accessory)
app.run()
