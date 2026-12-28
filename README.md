<picture>
  <source media="(prefers-color-scheme: dark)" srcset="https://raw.githubusercontent.com/harflabs/SwiftVLC/main/Assets/logo-dark.svg">
  <source media="(prefers-color-scheme: light)" srcset="https://raw.githubusercontent.com/harflabs/SwiftVLC/main/Assets/logo-light.svg">
  <img alt="SwiftVLC" src="https://raw.githubusercontent.com/harflabs/SwiftVLC/main/Assets/logo-light.svg" width="260">
</picture>

[![Tests](https://github.com/harflabs/SwiftVLC/actions/workflows/test.yml/badge.svg)](https://github.com/harflabs/SwiftVLC/actions/workflows/test.yml)
[![codecov](https://codecov.io/gh/harflabs/SwiftVLC/branch/main/graph/badge.svg)](https://codecov.io/gh/harflabs/SwiftVLC)
[![Swift versions](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fharflabs%2FSwiftVLC%2Fbadge%3Ftype%3Dswift-versions)](https://swiftpackageindex.com/harflabs/SwiftVLC)
[![Platforms](https://img.shields.io/endpoint?url=https%3A%2F%2Fswiftpackageindex.com%2Fapi%2Fpackages%2Fharflabs%2FSwiftVLC%2Fbadge%3Ftype%3Dplatforms)](https://swiftpackageindex.com/harflabs/SwiftVLC)

A Swift wrapper around [libVLC](https://www.videolan.org/vlc/libvlc.html) for iOS, macOS, tvOS, visionOS, and Mac Catalyst.

---

> ### This is a fork — read before building
>
> `c0b1-dev/SwiftVLC-LGPL`, branch `cobiplayer-lgpl`. Two differences from upstream
> [harflabs/SwiftVLC](https://github.com/harflabs/SwiftVLC) matter:
>
> 1. **GPL-free libVLC.** VLC's licence switch reaches only the contribs; VLC's own GPL code is
>    compiled whatever it says. Left out here: the teletext library `zvbi`, VLC's GPL-2+ modules
>    (`VLC_GPL_MODULES` in `scripts/build-libvlc.sh`) and FFmpeg's yadif inside the deinterlace
>    plugin (patch 0008), each with a build guard that hard-fails if it reappears. Upstream's
>    prebuilt binary contains them — linking that binary rules out App Store distribution, and
>    nothing in the build warns you.
> 2. **Eighteen libVLC patches** (`scripts/patches/`, 0001 and 0003–0019; there is no 0002). The
>    important one is **0004, "adopted layer"**: libVLC's native vout adopts an
>    `AVSampleBufferDisplayLayer` owned by the host app. That is what makes VideoToolbox
>    hardware decoding *and* Picture-in-Picture work at the same time — with the stock setup
>    you get one or the other. **0006** backports an upstream MP4 seek fix that the pinned
>    revision predates, **0007** lets the app set a proxy for libVLC's http modules, **0008**
>    takes the GPL yadif out, **0010** repairs recording a stream that plays, **0015** and **0016**
>    keep an odd http answer from ending the app, **0019** an odd picture, and with **0017** and
>    **0018** a stop comes back (see below).
>
> Fetch the prebuilt engine with `./scripts/setup-dev.sh`, which pulls from **this fork's**
> releases. Building it yourself takes about 20 minutes: `./scripts/build-libvlc.sh`.
> `Vendor/libvlc.xcframework` (4.4 GB) is deliberately not in git.
>
> ⚠ A release asset is only as current as the patches it was built from. `libvlc-20261227`,
> tagged at the merge that brings this text, contains `0001` and `0003`–`0019` and none of
> VLC's GPL modules: the build of 2026-12-28, the last of five. Of its third-party libraries only libsmb2 was built
> anew (6.3.2, patches 0011 and 0013), and libdsm (SMB 1) is gone with libtasn1, which only it
> used; the others are reused unchanged from the previous releases (see the Xcode-update and
> automake notes below). `libvlc-20261220` contains `0001` and `0003`–`0009`,
> `libvlc-20261121` `0001` and `0003`–`0008`, `libvlc-20261111` `0001` and `0003`–`0007`,
> `libvlc-20260925` `0001`–`0006`. After changing a patch, rebuild
> **and cut a new release** — otherwise
> `setup-dev.sh` and Cobi Player's Xcode Cloud build (which pins the asset's checksum in
> `ci_scripts/engine.env`) keep using the old binary, with a green build and no warning.
>
> ⚠ `libvlc-20261111` and every release before it still link VLC's GPL-2+ modules (`syslog`,
> `file_logger`, `rotate`, `sap`, `stream_out_rtp`, `stream_out_cycle`, control `dummy`) and
> FFmpeg's GPL yadif (found 2026-11-21). Don't build an app on them.

---

## Why?

AVFoundation is excellent for Apple's native media stack, but its
container, codec, subtitle, and network-protocol support is limited to
what Apple ships. Apps that need MKV, SSA/ASS subtitles, RTSP, SMB,
UPnP, or other VLC-backed formats and protocols need a broader engine.

[VLC](https://www.videolan.org/)'s engine, **libVLC**, supports a broad set of codecs, containers, subtitles, and network protocols through embeddable C APIs.

VideoLAN's Apple wrapper, [VLCKit](https://code.videolan.org/videolan/VLCKit), is written primarily in Objective-C. It uses delegates, KVO, `NSNotificationCenter`, and manual thread management, which is a faithful reflection of the era it was designed in.

**SwiftVLC** wraps libVLC 4.0 directly in Swift, with no Objective-C layer in between. It is built for `@Observable`, `async/await`, and `VideoView(player)`.

## SwiftVLC vs VLCKit

| | SwiftVLC | VLCKit |
|---|---|---|
| **Language** | Swift 6 | Objective-C |
| **Bindings** | Direct C → Swift | C → Objective-C → Swift bridging |
| **State management** | `@Observable`, drives SwiftUI directly | KVO, `NSNotificationCenter`, and delegates |
| **Concurrency** | `@MainActor`, `Sendable`, `async/await` | Manual thread dispatch, no isolation |
| **Video rendering** | `VideoView(player)` | App-supplied view setup plus drawable configuration |
| **Errors** | `throws(VLCError)`, typed and exhaustive | `NSError` codes |
| **Events** | `AsyncStream<PlayerEvent>` with multiple consumers | `NSNotificationCenter` |
| **libVLC generation** | 4.0 | 3.x stable line; 4.0 alpha packages exist |
| **SwiftUI PiP** | iOS via libVLC's native AVKit-backed drawable path; macOS private backend is SPI opt-in | App-supplied integration |
| **Swift 6 safe** | Yes, with strict concurrency | No |

## Features

- `@Observable` player: state, current time, duration, tracks, and volume drive SwiftUI directly.
- `VideoView(player)` handles the rendering lifecycle in a single SwiftUI view.
- Typed errors via `throws(VLCError)` instead of error codes.
- Asynchronous media parsing: `try await media.parse()` with cancellation support.
- 10-band equalizer with libVLC's built-in presets.
- A-B looping, playback rate control, and subtitle and audio delay.
- Picture-in-Picture on iOS with full playback controls; macOS native PiP is available only through an explicit private-API SPI opt-in.
- Media discovery and renderer discovery through services exposed by the bundled libVLC plugins.
- 360° video with full viewpoint control over yaw, pitch, roll, and field of view.
- Asynchronous thumbnail generation at arbitrary timestamps.
- `MediaListPlayer` for playlist playback with loop and repeat modes.

## Requirements

- Swift 6.3+ / Xcode 26+
- iOS 18+ / macOS 15+ / tvOS 18+ / visionOS 2+ / Mac Catalyst 18+

## Installation

In Xcode, choose **File → Add Package Dependencies**, paste the repo
URL, and Xcode will pick up the latest release automatically:

```
https://github.com/harflabs/SwiftVLC.git
```

From a `Package.swift` manifest, add a dependency and pin to the
current release. The version string lives on the
[releases page](https://github.com/harflabs/SwiftVLC/releases).

```swift
.package(url: "https://github.com/harflabs/SwiftVLC.git", from: "x.y.z")
```

The pre-built libVLC xcframework downloads automatically via SPM. It's a large binary (multi-GB unstripped; the release zip is a few hundred MB).

## Quick Start

```swift
import SwiftUI
import SwiftVLC

struct PlayerView: View {
  @State private var player = Player()

  var body: some View {
    VideoView(player)
      .onAppear {
        try? player.play(url: URL(string: "https://example.com/video.mp4")!)
      }
  }
}
```

`Player.play(url:)` expects a direct media stream or file URL. It does
not auto-resolve `.pls` or classic `.m3u` playlist containers; use
`MediaListPlayer` or fetch and parse the playlist to its inner stream
URL before passing it to `Player`. HLS `.m3u8` URLs are supported here
because they are streaming manifests rather than playlists of separate
media URLs.

### Common Operations

```swift
// Playback
let player = Player()
try player.play(url: videoURL)
player.pause()
player.stop()
try player.seek(to: PlaybackPosition(0.5)) // Seek to 50%
try player.setPlaybackRate(1.5)            // 1.5x speed
try player.setAudioVolume(0.8)             // 80% volume
player.isMuted = true

// Tracks
player.selectedSubtitleTrack = player.subtitleTracks[1]

// Metadata
let media = try Media(url: videoURL)
let metadata = try await media.parse()
print(metadata.title, metadata.duration)

// Events
for await event in player.events {
  switch event {
  case .stateChanged(let state): ...
  case .timeChanged(let time): ...
  default: break
  }
}
```

## Documentation

Full API reference is hosted on Swift Package Index:
**[swiftpackageindex.com/harflabs/swiftvlc/documentation](https://swiftpackageindex.com/harflabs/swiftvlc/documentation)**

## Showcase Apps

The `Showcase/` directory contains separate folders, targets, and schemes for each showcase lane:

- **iOS.** Full-featured app target, also enabled for Mac Catalyst.
- **macOS.** Native macOS app target with the same showcase coverage, adapted into sidebar-driven Mac UI.
- **tvOS.** Native tvOS showcase app target with TV-focused focus navigation and Siri Remote controls.
- **visionOS.** Native visionOS app target with a focused simple playback showcase.

Showcase UI tests live under `Showcase/UITests/`. `iOSUITests` covers
the broad showcase flows, `macOSUITests` covers native macOS PiP, and
`tvOSUITests` is a placeholder target. The visionOS showcase does not
have a UI-test target.

## Testing

The core package uses a comprehensive
[Swift Testing](https://developer.apple.com/xcode/swift-testing/) suite
against the real libVLC binary, so regressions in the C bridge surface
immediately rather than hiding behind a fake. Showcase UI tests use
XCTest separately. CI runs package tests, lint, doc coverage, and
Showcase builds on pull requests and on `main`.

```bash
swift test
```

See [ARCHITECTURE.md](ARCHITECTURE.md#testing-strategy) for test tags,
fixtures, and structure.

## Development Setup

```bash
git clone https://github.com/harflabs/SwiftVLC.git
cd SwiftVLC
./scripts/setup-dev.sh
swift test
```

`main` tracks the latest released `url + checksum` form of the libVLC binary target. `setup-dev.sh` downloads `libvlc.xcframework.zip` into `Vendor/` and idempotently flips `Package.swift` plus the Showcase package reference to repo-local sources so package development and Showcase builds use the checkout on disk.

| `setup-dev.sh` flag | Effect |
|---|---|
| *(none)* | Download the latest release if `Vendor/` is empty; otherwise keep existing. |
| `vX.Y.Z` *(positional)* | Pin to a specific release tag. |
| `--force` | Re-download even if `Vendor/` already exists. |
| `--skip-download` | Only flip local references (`Package.swift` and the Showcase app). Expects `Vendor/` to already exist, which is useful after running `build-libvlc.sh`. |

## Building libVLC from Source

Needed only when bumping `VLC_HASH`, modifying build patches, or preparing a release. Day-to-day Swift development doesn't require it.

```bash
brew install autoconf automake libtool cmake pkg-config gettext
./scripts/build-libvlc.sh --all
```

Expect a full `--all` build to take tens of minutes on Apple Silicon. The script clones VLC at a pinned commit into `scripts/.build-libvlc/`, applies the source patches below, builds every contrib (FFmpeg, dav1d, x264, libass, …) per slice, and assembles the result into `Vendor/libvlc.xcframework`.

### Platform selection

| Flag | Platforms |
|---|---|
| *(default)* | iOS device + simulator |
| `--all` | iOS, tvOS, visionOS, macOS, Mac Catalyst (eight slices) |
| `--ios-only` / `--tvos-only` / `--visionos-only` / `--macos-only` / `--catalyst-only` | Replaces `Vendor/` with that single platform |
| `--tvos` / `--visionos` / `--macos` / `--catalyst` | Adds a platform to the default set |
| `--clean` / `--clean-build` | Wipe `scripts/.build-libvlc/` (the latter rebuilds afterwards) |
| `--hash=<sha>` | Override the pinned VLC commit |

> `*-only` flags **replace** the xcframework; any slices already in `Vendor/` are lost.

> ⚠ **After an Xcode update** VLC looks for the built contribs under a folder named after the new
> SDK (`contrib/arm64-iphoneos27.2`), while the contrib build's stamps say everything is done and
> install nothing there: configure stops with "Third party libraries not found!". Either point
> the new name at the old folder (`ln -s arm64-iphoneos26.5 arm64-iphoneos27.2`, likewise for
> the simulator and tvOS folders; Catalyst folders are named after the deployment target and are
> unaffected), which keeps the contribs byte-identical to the last release, or wipe
> `contrib/contrib-*` to rebuild them all (hours). The 2026-11-10 and 11-11 builds took the first way,
> and the 2026-12-20 build again for SDK 27.3 (links `…27.3 -> …26.5`).
>
> To rebuild **one** contrib after that (0011 did, libsmb2), the first way needs one thing more: each
> `contrib/contrib-*/toolchain.cmake` still names the old SDK, and CMake then stops on tvOS ("is not an
> tvOS SDK"). Write the new SDK's path into it and give the file its old date back (`touch -r`): newer
> than the other contribs' stamps, it would rebuild every one of them that uses CMake.
>
> ⚠ **A contrib that VideoLAN's mirror doesn't have** isn't downloaded on macOS 27.3: its `curl`
> reports the mirror's 404 with exit code 0, so VLC's fallback to the library's own address never
> runs, and the build stops at the checksum ("No such file or directory"). Put the archive into
> `scripts/.build-libvlc/vlc/contrib/tarballs/` by hand; its SHA-512 is still checked.

> ⚠ **After Homebrew updates automake**, a patch that changes a `Makefile.am` (0008 does) stops
> the build in the reused VLC tree: make regenerates `Makefile.in` with the automake that
> bootstrapped the tree, "automake-1.18: command not found". Run `./bootstrap` in
> `scripts/.build-libvlc/vlc` first; it regenerates the build files with the installed tools (and
> VLC's own libtool from `extras/tools`), and each slice then reconfigures itself. The contribs are
> not touched. The 2026-11-21 build did this (automake 1.18.1 → 1.19).

### Source patches

VLC master requires a few local patches for SwiftVLC's supported Apple toolchains. The script applies them in-tree on every invocation, idempotently (what `scripts/patches` puts in: see the end of this section):

1. **Mac Catalyst.** Teaches VLC's build system the `macabi` target triple and guards OpenGLES-only code paths.
2. **visionOS deployment target.** Adds the `xros` target triple so object files are stamped with visionOS 2.0 instead of the installed SDK version.
3. **Xcode 26 LDFLAGS.** Adds `-isysroot` to linker invocations so libSystem resolves.
4. **libtool 2.5 OBJC tag.** Adds `_LIBTOOLFLAGS = --tag=CC` to the `Makefile.am` files that contain `.m` sources. Older libtool versions inferred the tag; 2.5 refuses.
5. **Rust contribs disabled.** VLC's contribs pin `cargo-c 0.9.29`, which pulls `time 0.3.31` and fails type inference under the supported Rust toolchain. The only Rust contrib on Apple is `rav1e` (AV1 *encoder*); `dav1d` handles decoding.
6. **`dup3` / `pipe2`.** Forced unavailable via autoconf cache vars. iOS Simulator SDK 26 exports these Linux-only syscalls from libSystem, fooling configure into using them.

#### Backports

`scripts/patches/0006-mp4-roll-group-seek.patch` is upstream VLC commit `ae06c7155afa`
("demux: mp4: do not set sync_sample to sample_group_entry sample", 2026-02-11), which lands
after the pinned revision. Without it, seeking in an `.mp4` whose audio track carries a `roll`
sample group — which is what ffmpeg writes for AAC — sends the audio track back to sample 0 on
every seek, and the demuxer then reads forward one chunk per HTTP request until it catches up
with the video position. On a 2 GB file over the network that never finishes. Drop the patch
when `VLC_HASH` moves past that commit.

#### Own patches

`scripts/patches/0007-darwin-app-proxy.patch` (not upstream): iOS, tvOS and Mac Catalyst have no
system proxy setting `vlc_getProxyUrl()` could read, so an app that routes its own traffic (Cobi
Player's per-profile VPN connection) sets one with `vlc_darwin_SetProxyUrl()`, wrapped in Swift as
`NetworkProxy.set(_:)`. While it is set, libVLC never connects past it:

- `http://` goes to it in absolute form and `https://` as `CONNECT host:port`, by name; so do
  HLS/DASH segments and the legacy HTTP-based schemes libVLC switches to by itself (`icyx` for
  ICY radio answers, `unsv`, `itpc`).
- Every other network scheme is refused in one place (`access_New` in `src/input/access.c`),
  the first URL as much as one a redirect leads to (`rtsp`, `ftp`, `smb`, …); local schemes such
  as `file` still work. FFmpeg gets an empty `protocol_whitelist`, so its own HLS demuxer can't
  fetch segments past the proxy (measured: without it, it does).
- No spelling of a scheme gets past that: `mmsh` is refused since 2026-12-27, because VLC's mms module
  takes "MMSH" for another word and connects by itself.
- `https://` through a proxy works at all: VLC hands the tunnel a wrong pointer as its logger, and every
  such address ended the process (VLC's master of July 2026 still has it). The server has to send its
  whole certificate chain: the system may fetch nothing that is missing, it would do so past the proxy.
  Measured with a real server that leaves one out: without this the system fetched it past the proxy, with it
  that server is refused. Read, not measured: the system does not ask whether a certificate was revoked either
  (`SecRevocationCanAccessNetwork` in Apple's published trustd; VLC sets no revocation policy).
- A login in the URL (`http://user:pass@127.0.0.1:port`, percent-encoded) goes to the proxy as
  Basic `Proxy-Authorization` on every request and nowhere else: a keep-alive connection opened
  another way is dropped, not reused, and a radio that breaks off is asked again only if the proxy is still
  the one it was opened with. The debug log shows only request lines. Cobi Player gives
  its local gateway a fresh login on every start, so no other process on the device can use it.
- A URL of another form becomes a closed port (`http://127.0.0.1:1`), never "no proxy".

The patch header lists every file it touches and why.

`scripts/patches/0008-deinterlace-without-yadif.patch` (not upstream): VLC's deinterlace plugin is
LGPL, but its yadif and yadif2x modes compile FFmpeg's yadif line filter (`deinterlace/yadif.h`,
GPL-2.0-or-later). The patch deletes those files and the two mode names from the plugin and from
the core's lists, so asking for `"yadif"` fails instead of opening a filter without it. The
default (`auto`, which picks `x`) does not change. `verify_no_gpl_objects` refuses an
xcframework with yadif's functions in it.

`scripts/patches/0009-resume-video-after-paused-seek.patch` (not upstream; VLC master of
2026-12-20 still has the code it fixes): after a seek while paused, "play" brought back the sound
but not the picture. To show one picture of the new position, the decoder decodes ahead into the
paused video output. VideoToolbox queues more pictures than that one, and once its slots are used
up the decoder thread waits for the output to release one (`pic_pacer_WaitAllocatableSlot`), which
a paused output never does. The same thread was the only one that resumed the output, so both
waited for good; a seek while playing freed them, because it drops the queued pictures. With the
patch, `vlc_input_decoder_ChangePause` resumes the video output itself.
`scripts/check-paused-seek.sh` holds it: it plays a 1080p film on this Mac's VideoToolbox into an
adopted layer, pauses, seeks, plays, and fails if the decoder stands still (the engine without the
patch: 19 of 20 runs frozen; with it: none of 12). Only on a Mac: the iOS Simulator's decoder
never fills the slots, so there the bug does not show at all.

`scripts/patches/0010-record-name-ts-start.patch` (not upstream; VLC master of 2026-12-27 has all
three places as they were) repairs recording a stream that plays
(`Player.startRecording(to:)`):

- The file is named `vlc-record-<date>-<time>`. The name used to hold the last piece of the
  stream's address and everything behind its question mark: a token or a login stood in it, and an
  address long enough made a name no file system takes, so nothing was written and nobody was told.
- What a broadcast carries is written as MPEG-TS. An HLS stream with AC-3, E-AC-3 or AAC sound used
  to become an `.mp4`, which can be played only once it is closed: a recording whose app was ended
  was lost.
- An HLS recording begins with picture and sound together. It used to begin with seconds of sound
  alone or with a still picture, because the packetizer stamps the first key picture too early. The
  patch gives that picture its own time and starts the file at the key picture nearest to where the
  last track begins.

Two parts recorded in a row miss what lies between the stop and the next key picture. A pause ends
an HLS recording's file: end the part, and begin a new one when the stream plays on. How it was
measured, and what it does not settle, stands in Cobi Player's
`openspec/changes/recording/design.md` (D8).

`scripts/patches/0011-smb2-6.3.2.patch` builds libsmb2 6.3.2 instead of 6.1: security fixes only,
with the same calls. ⚠ An app that calls the library itself needs the headers of the same version.

`scripts/patches/0012-app-proxy-one-nas-folder.patch` (not upstream; needs 0007): while the app's
proxy is set, one folder on a network drive may be read beside it, the one the app names with
`vlc_darwin_SetProxyException()` (`NetworkProxy.setException(_:)`),
`smb://host[:port]/share[/folder]/`. Only an address that begins with exactly that passes; every
other `smb://` stays refused, a redirect's too, and http(s) always goes to the proxy. The host may hold
only letters, digits and `-._~`, or be an IPv6 address in brackets (VLC decodes the address twice before
libsmb2 takes it apart); any other folder means none, and an address with a `?` or `#` of its own never
passes. Nor does one that opens another share or folder than it says (`..`, `%2F`, `%00`, a `%` without its
two digits). Measured on a share served by a Python library, which opens the folder above for `folder\..`;
what a real drive answers to that was not asked.

`scripts/patches/0013-smb2-argument-without-value.patch`: libsmb2's own fix of 2026-07-19 (in 7.0.0, not in
a 6.3 release). `smb://host/share/x?sec`, `?vers` and `?timeout` ended the process, in 6.1 too.

`scripts/patches/0014-no-sdp-while-a-proxy-is-set.patch` (not upstream; needs 0007): an http answer whose
body is an SDP is opened by VLC's `rtp` module, which looks up the server the body names and opens UDP
sockets itself, past the app's proxy. While a proxy is set it refuses an SDP.

`scripts/patches/0015-http-odd-answers.patch` (not upstream; needs 0007): VLC's old http module, which opens
radios (`icyx`) and what the newer one gives up, ended the process at `Authentication-Info: cnonce="x"` and at
a digest login asked for by an answer that breaks off. It asked for ever where the address has a login and the
server wants a digest, and where a server answers and sends nothing; and a radio that had broken off was asked
again with a login that had been freed. `scripts/patches/0016-http-odd-answers-from-vlc.patch` is four commits of
upstream's (November 2026, named in its header): a quote that never closes kept a thread busy for ever, two HTTP/2
answers ended the process (one of them on Android only), and a chunk's length was counted in a type too small for
it. Drop 0016 when `VLC_HASH` moves past them.

`scripts/patches/0017-smb2-stop-comes-back.patch` and `scripts/patches/0018-videotoolbox-picture-count.patch`
(not upstream): two ways a stop never came back. VLC keeps a connection to a network drive for five seconds; where
the drive said nothing on it any more, a stop ended that wait and VLC waited on a new connection, for good. And the
hardware decoder read a flag of a picture after it had handed the picture over, when the callback may have freed
it: its count went wrong, and it waited for ever for a free place.

`scripts/patches/0019-videotoolbox-field-count.patch` (not upstream): the same decoder counts, in fields, the pictures on
their way to the screen. An HEVC stream whose pictures say "a field" while its header says progressive took more off that
count than it had put on, and an assert ended the app; an interlaced H.264 file of the kind put on more than it took off,
and stood still after 12 pictures. `scripts/check-paused-seek.sh` plays one of each.

Cobi Player's `openspec/changes/recording-places/probe/run.sh` asks a built engine what it opens beside the proxy
and what an odd answer does to it (0007 and 0012 to 0017), in a minute. What leaves no text in the libraries
only that shows: 0015 to 0017 and 0007's part for `https`; the rest `build-libvlc.sh` asks each slice for. 0018
shows under the address sanitizer only (its header says how), 0019 in `scripts/check-paused-seek.sh`.

**SMB 1** is left out without a patch: `build-libvlc.sh` switches off the contrib libdsm and VLC's `dsm`
module and checks each slice's `static-libs-list` afterwards. VLC tried it where SMB 2 and 3 failed for
another reason than the network, and with libdsm there it asked the whole home network for a server's name it
could not look up.

**VLC's GPL modules** are left out without a patch: `build-libvlc.sh` adds `VLC_GPL_MODULES` to
the removal list of VLC's own `extras/package/apple/build.sh`, which deletes their plugins before
it writes the static module list, and checks each slice's `static-libs-list` afterwards. Cobi
Player's `Scripts/check-engine-gpl-free.sh` refuses an engine with any of them, by their
descriptions.

⚠ The numbers `0007` to `0019` are this fork's own sequence. Upstream harflabs/SwiftVLC numbers its patches
independently and has an unrelated `0007-rapid-set-media-ownership.patch` (and 0002–0064 by now).
The file names differ, so nothing collides on disk, but "patch 0007" means different things in
the two repositories; when merging upstream's patch set, renumber ours rather than theirs.

`git reset --hard` only runs when HEAD is not at `VLC_HASH`, so the patches and per-platform build dirs survive repeated runs.
What `scripts/patches` has put into the tree is noted there (`refs/swiftvlc/patches`). A run applies only what has changed
since, and builds a contrib again whose patch did (0005, 0011, 0013). If it says that the tree does not fit or lacks a patch
(edited by hand, or patched before 2026-12-27, when there was no such note), put the tree back and run it again; VLC is
then compiled anew, the contribs stay:

```bash
cd scripts/.build-libvlc/vlc
git reset --hard && git clean -fd contrib/src modules src && git update-ref -d refs/swiftvlc/patches
```

## Releasing

### This fork: `libvlc-YYYYMMDD`

The fork does **not** use `release.sh` (below): that is upstream's flow — `vX.Y.Z` tags on `main`,
all eight slices, `Package.swift` switched to a remote URL. Cobi Player needs five slices (iOS,
iOS Simulator, tvOS, tvOS Simulator, Mac Catalyst) and links `Vendor/` as a local package; Xcode
Cloud fetches the zip by the name and checksum pinned in Cobi Player's `ci_scripts/engine.env`.
A fork release is a GitHub Release named and tagged `libvlc-YYYYMMDD` (the build date) at the
`cobiplayer-lgpl` commit it was built from, with two assets (the zip must hold the
`libvlc.xcframework` folder itself: `setup-dev.sh` and `ci_post_clone.sh` unpack it into `Vendor/`):

```bash
./scripts/build-libvlc.sh --tvos --catalyst   # five slices into Vendor/libvlc.xcframework
./scripts/check-libvlc-manifest.sh            # members per slice unchanged (or --write + review)
./scripts/check-paused-seek.sh                # patches 0009 and 0019 work on the real VideoToolbox (ffmpeg)
cd Vendor && ditto -c -k --norsrc --noextattr --keepParent libvlc.xcframework \
  libvlc.xcframework.zip && shasum -a 256 libvlc.xcframework.zip > libvlc.xcframework.zip.sha256 && cd ..
git switch cobiplayer-lgpl && git merge --no-ff <work-branch>   # README already names the release
git push origin cobiplayer-lgpl
gh release create libvlc-YYYYMMDD --repo c0b1-dev/SwiftVLC-LGPL \
  --target "$(git rev-parse cobiplayer-lgpl)" --title libvlc-YYYYMMDD --notes "Patches 0001, 0003–0019 …" \
  Vendor/libvlc.xcframework.zip Vendor/libvlc.xcframework.zip.sha256
```

1. **Before the merge**, the warning at the top of this README names the new release, so the
   tagged tree is right about itself.
2. **Merge, push, release** as above, pushing only with the owner's go. The release targets the
   **full** merge SHA. It becomes the repository's "latest" release, which `setup-dev.sh` without
   a tag downloads.
3. **In Cobi Player's `ci_scripts/engine.env`**: `LIBVLC_RELEASE`, `LIBVLC_SHA256` (the value in
   the `.sha256` asset), `SWIFTVLC_COMMIT` = the full 40-character merge SHA, and rewrite its
   comment that names the commit the current release is tagged at.
4. **Dry-run** `ci_post_clone.sh` with `CI_PRIMARY_REPOSITORY_PATH` set to a scratch folder. It
   fetches `SWIFTVLC_COMMIT` from GitHub, so it only works after the push.
5. Remove the zip from `Vendor/`. It stays under GitHub's 2 GB asset limit (about 1.5 GB).

### Upstream: `release.sh`

Releases advance `main`: `release.sh` rewrites `Package.swift` to the new remote xcframework URL + checksum, pins the Showcase app to that exact SwiftVLC version, tags that commit, uploads the zip as a GitHub Release asset, and then pushes `main` to that same commit. `setup-dev.sh` is what flips a working checkout back to local sources for day-to-day development.

```bash
./scripts/build-libvlc.sh --all          # produces Vendor/libvlc.xcframework
./scripts/release.sh X.Y.Z --dry-run     # strip + zip + checksum, no push
./scripts/release.sh X.Y.Z               # cut the release
```

What `release.sh` does:

1. Verifies all eight platform slices are present in the xcframework.
2. Copies it to a temp dir, strips debug symbols, zips with `ditto`.
3. Computes SHA-256 via `swift package compute-checksum`.
4. Rewrites `Package.swift` to the remote URL and checksum, and pins the Showcase app to `SwiftVLC` exact version `X.Y.Z`.
5. Commits that change and tags it as `vX.Y.Z`.
6. Pushes the tag first so GitHub can attach the release asset to that exact commit.
7. Uploads the zip to a new GitHub Release.
8. Pushes `main` to the same commit, so `main` always references the latest published xcframework and Showcase package version.

Preflight refuses non-`main` branches, uncommitted changes in `Package.swift` or the Showcase project, pre-existing local or remote tags, and unauthenticated `gh`. If a pre-commit rewrite fails, the script restores `Package.swift` and the Showcase project before exiting. If the tag push succeeds but a later step fails, `origin/main` is still untouched; finish the GitHub Release (or delete the tag) before retrying.

## Architecture

For internals, including module design, C interop, the concurrency model, the event system, memory management, and the PiP rendering pipeline, see **[ARCHITECTURE.md](ARCHITECTURE.md)**.

## License

MIT. See [LICENSE](LICENSE).

libVLC is licensed under [LGPLv2.1](https://www.gnu.org/licenses/old-licenses/lgpl-2.1.html). Static linking may have licensing implications. See the [VLC licensing FAQ](https://www.videolan.org/legal.html).

## Acknowledgments

SwiftVLC stands on the work of the [VideoLAN](https://www.videolan.org/) community. VLC and libVLC represent decades of media playback work by hundreds of contributors.

Thanks also to [VLCKit](https://code.videolan.org/videolan/VLCKit) for establishing libVLC on Apple platforms.
