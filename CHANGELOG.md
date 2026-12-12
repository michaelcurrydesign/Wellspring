# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog],
and this project adheres to [Semantic Versioning].

## Planned

- [#4] - Pipeline for [PowerShell Gallery] publishing
  - Update getting-started guide to match
  - dependent on open-sourcing
- [#5] - Pipeline for [Scoop Extras Bucket] deployment
  - dependent on open-sourcing
- [#9] - Improved progress tracking (regular clock-based updates instead of pipeline event-based)
- [#16] - Optimize or replace icacls bottleneck while preserving restore file capability
- Reorganize code structure for better visual clarity

## [Unreleased]

- /

## [1.1.2] - 2026-12-11

### Added

- Wellspring is public and open source! It is [MIT-licensed][MIT] :\) ([#3])

## [1.1.1] - 2026-11-20

### Added

- Authorship, version, and repo link to help comments

### Changed

- Adjusted README for new release particularities that had been omitted

## [1.1.0] - 2026-11-20

### Added

- Implemented `-Quiet`, `-Q` flags to suppress all console output ([#6])
  - Quiet flag increases efficiency in the initial reporting step, with 20% step speedup (10-15% program speedup)
- Implemented `-Clean`, `-C` flags to clean up icacls restore file after use (saves considerable disk space if not needed) ([#10])
- Added % of total paths checked affected to footer
- Added average explicit targets per affected path to footer
- Added unique target count to footer
- Implemented `-Single`, `-S` flags to run against the target path non-recursively ([#8])
- Added `-V` shorthand for Version param
- Added Comment-Based Help docstrings
- Added support for running on single files
- Implemented `-OnlyFiles`, `-F` flags to filter report for files ([#7])
- Implemented `-OnlyDirectories`, `-D` flags to filter report for directories ([#7])
- Added active flags list to report header ([#14])
- Added adequate consideration of SACLs to parse correctly in the event they exist. I think. Maybe. :3 ([#13])
- Implemented param `-ErrorLoggingMode`, `-E` to set handling for icacls path access errors ([#12]):
  - 1 (Default): Log in report file.
  - 2: Log to stderr.
  - 3: Silence completely.
- Added note if no explicit perms found

### Changed

- Total rewrite of report pipe to cut its execution time by ~5.6x (45s to 8s). Overall program execution time reduced by a lesser multiple (2.1x in my benchmark, 70s to 33s), as icacls is now the primary time consumer and cannot be further optimized within Wellspring

### Fixed

- Back-to-back parentheses (e.g. `)(`) in paths no longer parse incorrectly as objects ([#11])
- Fixed a crash when passing a drive letter path with no trailing slash
- Fixed a parsing error that would fail to identify certain permission headers
- Fixed a bug where the last path checked could false-negative
- Fixed invalid parsing of drive-letter-only target paths ([#15])

## [1.0.0] - 2026-11-11

- Initial Release

<!-- Links -->
[keep a changelog]: https://keepachangelog.com/en/1.0.0/
[semantic versioning]: https://semver.org/spec/v2.0.0.html
[MIT]: https://mit-license.org/
[PowerShell Gallery]: https://www.powershellgallery.com/
[Scoop Extras Bucket]: https://github.com/ScoopInstaller/Extras

<!-- Versions -->
[unreleased]: https://github.com/michaelcurrydesign/wellspring/compare/main...dev
[1.1.2]: https://github.com/michaelcurrydesign/wellspring/releases/v1.1.2
[1.1.1]: https://github.com/michaelcurrydesign/wellspring/releases/v1.1.1
[1.1.0]: https://github.com/michaelcurrydesign/wellspring/releases/v1.1.0
[1.0.0]: https://github.com/michaelcurrydesign/wellspring/releases/v1.0.0

<!-- Issues -->
[#16]: https://github.com/michaelcurrydesign/Wellspring/issues/16
[#15]: https://github.com/michaelcurrydesign/Wellspring/issues/15
[#14]: https://github.com/michaelcurrydesign/Wellspring/issues/14
[#13]: https://github.com/michaelcurrydesign/Wellspring/issues/13
[#12]: https://github.com/michaelcurrydesign/Wellspring/issues/12
[#11]: https://github.com/michaelcurrydesign/Wellspring/issues/11
[#10]: https://github.com/michaelcurrydesign/Wellspring/issues/10
[#9]:  https://github.com/michaelcurrydesign/Wellspring/issues/9
[#8]:  https://github.com/michaelcurrydesign/Wellspring/issues/8
[#7]:  https://github.com/michaelcurrydesign/Wellspring/issues/7
[#6]:  https://github.com/michaelcurrydesign/Wellspring/issues/6
[#5]:  https://github.com/michaelcurrydesign/Wellspring/issues/5
[#4]:  https://github.com/michaelcurrydesign/Wellspring/issues/4
[#3]:  https://github.com/michaelcurrydesign/Wellspring/issues/3
