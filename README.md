# SPFKTesting

[![Version](https://img.shields.io/github/v/tag/ryanfrancesconi/spfk-testing)](https://github.com/ryanfrancesconi/spfk-testing/tags)
[![Swift](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-testing%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/ryanfrancesconi/spfk-testing)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fryanfrancesconi%2Fspfk-testing%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/ryanfrancesconi/spfk-testing)

Shared test infrastructure for Spongefork packages: media fixtures, Swift Testing tags, and readers
that parse container bytes directly, independent of any metadata library.

## Features

- Bundled audio, image and video fixtures, resolved the same way under `xcodebuild` and `swift test`
- Swift Testing tags used by the test plans
- Byte-level readers for RIFF, AIFF, ID3v2, MP4, FLAC, Ogg, Vorbis comments and Matroska, so a test
  can check what a writer actually wrote
- Memory retention measurement (`retainedMemoryMB`)
- `Locked`, the one way a test shares a log, counter, flag or continuation with the code it drives
- `SPFKTestWindows`, a separate library for UI test targets: on macOS it orders the test process's
  windows in at alpha 0, so tests run without windows appearing on screen;
  `SPFK_SHOW_TEST_WINDOWS=1` shows them
- `SPFKBench`, a separate library for timing and regression records in benchmark executables

## Concurrency

Swift 6 language mode with strict concurrency checking. In `SPFKBench`, `PoolLateness` measures how
late a task posted to the cooperative pool starts, which is how a batch holding every pool thread
shows up; it and `PeakFootprint` run on threads of their own, so a saturated pool cannot starve the
measurement.

## About

[Spongefork](https://spongefork.com) is a small software studio in Portland, Oregon. Founded in [1999](https://spongefork.com/history/) by musician and developer [Ryan Francesconi](https://ryanfrancesconi.com/), Spongefork began as a live audio improvisation instrument of the same name. From 2026, it returns as a home for media tools and experiments for anyone curating collections of sound, photos or video. Alongside the apps, Spongefork shares open source components on [GitHub](https://github.com/ryanfrancesconi).
