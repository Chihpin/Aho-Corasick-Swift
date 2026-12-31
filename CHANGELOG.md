# Change Log
All notable changes to this project will be documented in this file.
`Aho-Corasick-Swift` adheres to [Semantic Versioning](http://semver.org/).

## [3.0.0] - 2026-12-31
### Added

- Swift Package Manager support (`Package.swift`, product `AhoCorasick`).
- Public `TrieOptions` option constants (`removeOverlaps`, `onlyDelimited`, `caseInsensitive`, `diacriticInsensitive`, `stopOnHit`).
- macOS 13.0+ support via Swift Package Manager.

### Changed

- Migrated to Swift 6 language mode (Swift 6.4 toolchain / Xcode 27.3).
- Raised the minimum deployment target to iOS 15.0 in the Xcode project and CocoaPods podspec.
- Replaced the deprecated `Hashable.hashValue` implementation with `hash(into:)`.
- Updated the README with requirements, installation instructions and supported platforms.
- Updated version metadata and the podspec for the 3.0.0 release.

### Removed

- Support for iOS versions below 15.0.

## [Master](https://github.com/fpg1503/Aho-Corasick-Swift)
### Added

### Changed

### Removed
