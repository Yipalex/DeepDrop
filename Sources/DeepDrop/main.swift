import AppKit

// NSApplicationMain must be called with a proper autorelease pool wrapping all
// pre-run-loop setup. Using CommandLine.arguments to decide between normal and
// demo mode before handing off to the run loop.

// Wrap everything in an autorelease pool so Obj-C objects created during
// framework initialisation have somewhere to drain.
autoreleasepool {
  let app = NSApplication.shared
  app.setActivationPolicy(.accessory)

  let delegate = AppDelegate()
  app.delegate = delegate

  app.run()
}
