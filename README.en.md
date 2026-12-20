[Tiếng Việt](README.md) | **English**

# Better-ViKey for macOS

A native macOS (macOS 13+, Apple Silicon / Universal) Vietnamese input method powered by a shared Rust core (`crates/engine`, `crates/core`) and a native SwiftUI interface (`macos/`). The default UI language is **Vietnamese**, with built-in instant switching between **Tiếng Việt** and **English** without restarting the app.

## Pain Points Solved

- **Chrome Omnibox prefix deletion bug (`cais` → `ái`):** Legacy input injection inserts a temporary `U+202F` character and sends compensating Backspaces. When Google Chrome's address bar has inline autocomplete active and drops the temporary character, an extra Backspace deletes the leading `c`. Better-ViKey pairs `ChromeOmniboxDetector` (Accessibility focus detection without reading text contents) with `Shift + Left` selection and direct Unicode replacement.
- **Cluttered and non-native macOS IME interfaces:** Better-ViKey uses a minimalist native SwiftUI interface with a 4-tab `NavigationSplitView` (`Typing`, `Macros`, `Apps`, `System`), grouped `Form` sections, native macOS controls, Light / Dark / System appearance, Liquid Glass on macOS 26+, and concise configuration labels.
- **Bloat and privacy concerns from AI or cloud features:** Better-ViKey removes AI Translate, Gemini API, and Action Panel. Typing runs 100% offline with zero external API calls, pauses automatically in Secure Input password fields, and does not hijack `Ctrl+Option+T` or `Ctrl+Option+A`.
- **Friction when typing mixed Vietnamese and English across apps:** Includes per-app V/E mode memory, an excluded apps list (Terminal, IDEs), spell validation, non-Vietnamese and English word restoration, `Esc` word undo, pause key, and macros with UniKey / OpenKey import.

## Key Features

- **Input methods:** `Telex`, `VNI`, `Simple Telex 1`, `Simple Telex 2`.
- **Encodings:** `Unicode`, `TCVN3`, `VNI Windows`, `Unicode compound`.
- **Smart typing:** Spell check, free tone placement, new/old tone placement, non-Vietnamese and English word restoration, Quick Telex, quick initial/final consonants, custom consonants, auto-capitalize, per-app mode memory, and `Esc` word undo.
- **Macros:** Dynamic variables (`{date}`, `{time}`, `{clipboard}`, `{cursor}`), automatic case matching, and direct import from UniKey / OpenKey macro files.
- **App exclusions & configuration:** Bundle ID exclusion list, instant bilingual VI/EN UI, and full TOML backup/restore for settings and macros.

## Installation and First-Time Setup

1. Quit EVKey or any other third-party Vietnamese IME. Select the macOS **ABC** input source.
2. Build from source or open `build/Better-ViKey.app`.
3. In **System Settings → Privacy & Security**, enable **Accessibility** for Better-ViKey. Enable **Input Monitoring** if macOS prompts for it, then reopen the app if asked.
4. Switch UI language (`Tiếng Việt` / `English`) anytime from the Menu Bar popup (**Language**) or the **System** tab in Settings.

The app uses bundle ID `com.mainhatduy.bettervikey` and stores its configuration in `~/Library/Application Support/Better-ViKey`.

## Chrome Omnibox Fix and Benchmarks

For `cais`, the engine replaces `ai` with `ái`. Instead of inserting `U+202F` and sending three Backspaces, when `ChromeOmniboxDetector` detects focus on Google Chrome's address bar (`com.google.Chrome`), Better-ViKey sends two `Shift + ←` events to select `ai` (extending any active inline autocomplete selection) and replaces it directly with `ái` via Unicode events. The detector inspects Accessibility tree attributes only and never reads field contents; outside the Omnibox, inside web pages, or during macros and key resends, the standard path is used and Secure Input pauses conversion.

On macOS 27.2 ARM64, all **59 Rust tests** (`cargo test --locked`) and **Swift `EVKeyKitSelfCheck`** pass.

| Simulated `cais` typing | No autocomplete | With inline autocomplete |
| --- | ---: | ---: |
| Processed immediately per key | 100/100 | 100/100 |
| Processed after full sequence queued | 100/100 | 100/100 |

5,000-iteration Swift debug `CGEvent` generation benchmark for the final tone replacement of `cais` (after 100 warmup iterations):

| Dispatch method | P50 | P99 |
| --- | ---: | ---: |
| Temporary char and Backspace | 3,750 µs | 4,375 µs |
| Select then replace | 2,417 µs | 2,709 µs |

The release Rust engine achieves **125 ns** P50 per key.

## Build and Test

Requires macOS 13+, Apple Silicon (or `x86_64-apple-darwin` Rust target for Universal builds), Swift 6, Xcode / Command Line Tools, and stable Rust supporting edition 2024. Run from the repository root:

```sh
./scripts/build-macos.sh
codesign --verify --deep --strict build/Better-ViKey.app
cargo test --locked
swift run --package-path macos EVKeyKitSelfCheck
```

Optional benchmarks:

```sh
cargo run --locked --release -p evkey-core --example bench_keys
swift run --package-path macos EVKeyKitSelfCheck --bench-omnibox
```

The build script ad-hoc signs by default (pass `CODESIGN_IDENTITY` for a custom certificate and `--universal` for a Universal binary).

## References & Source Attribution

- [`ngocnc/EVKey`](https://github.com/ngocnc/EVKey) (forked from commit [`7dd9d7c`](https://github.com/ngocnc/EVKey/tree/7dd9d7c91655b4d912330c6b73b8f6cd3ea2d3b8), copyright Chris Nguyen) — upstream Rust core (`crates/engine`, `crates/core`), C FFI, and original macOS app foundation.
- [`tuyenvm/OpenKey`](https://github.com/tuyenvm/OpenKey) — original Vietnamese typing engine algorithm ported to Rust in `crates/engine`.
- [Chromium `omnibox_view_views.cc`](https://github.com/chromium/chromium/blob/main/chrome/browser/ui/views/omnibox/omnibox_view_views.cc) — reference for Chromium inline autocomplete selection direction used in the Chrome address bar fix.
- License: [`GPL-3.0-only`](LICENSE), preserving upstream copyright attribution.
