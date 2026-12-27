# Native Seaport theme verification

## Scope

The popover, process rows, inspection panel, Settings shell, About panel, group icons, empty states, action controls and menu bar symbol now share an adaptive ocean palette. Typography uses macOS system fonts. Port numbers and technical addresses retain system monospaced text. Existing appearance, scanning, filtering, grouping, tunnel, LAN/QR and termination flows remain connected.

The search shortcut now focuses search with Command-K. Process termination uses the existing row action with a confirmation step.

## Apple guidance

- [Materials](https://developer.apple.com/design/human-interface-guidelines/materials): keep glass in navigation and controls; use readable content surfaces.
- [Applying Liquid Glass to custom views](https://developer.apple.com/documentation/SwiftUI/Applying-Liquid-Glass-to-custom-views): native glassEffect on macOS 26 and later.
- [Liquid Glass overview](https://developer.apple.com/documentation/TechnologyOverviews/liquid-glass): prefer standard components and restrained color.

Search uses native Liquid Glass when compiled with Swift 6.2 or later and running on macOS 26. The compiler guard keeps Xcode 15 builds on regular material. macOS 14 and 15 also use regular material, and Reduce Transparency selects a solid surface. Content uses adaptive navy and seafoam surfaces. System label colors provide readable text. SF Symbols identify actions and process categories.

## Evidence

Captured from the actual SwiftUI views hosted in a temporary native AppKit window using sample port data and isolated preferences:

- `popover-dark.png`
- `popover-light.png`
- `settings-dark.png`
- `settings-light.png`

These are native NSView bitmap captures at 2x scale, not website mockups. The preview harness did not run real scanners, tunnels or process termination. Native material rendering in bitmap captures can differ from the live window compositor.

## Compiler verification

- All production app view source files passed Swift parsing.
- Theme.swift passed direct typechecking with a macOS 14 deployment target.
- All app sources passed full macOS 14 typechecking against the project's minimum declared KeyboardShortcuts 2.0 dependency.
- A native preview executable linked and ran successfully using the actual views.
- Four new accessibility strings have English and Arabic translations.
- No new em dash characters were added to edited view files.

The Command Line Tools SDK exposes a new State macro but omits its SwiftUI macro plugin. For full typechecking and previews, temporary source copies explicitly alias the standard SwiftUI.State property wrapper. The temporary KeyboardShortcuts copy excludes only Xcode preview declarations. Production sources and dependency configuration contain neither workaround.

`typecheck.log` records two pre-existing weak capture warnings in AppDelegate.swift. Those app lifecycle lines were not changed.

## Verification limits

Full Xcode is not installed. SwiftPM compiled the core target, but XCTest is missing from the Command Line Tools environment, so focused unit tests could not run. No signed app archive, notarization or macOS 14 runtime test was performed. Native end-to-end interaction and VoiceOver review remain to be done in Xcode before distribution.
