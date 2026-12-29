# egui-rattle

An unofficial, MIT-licensed port of [egui 0.38.1](https://github.com/emilk/egui/tree/0.38.1) for Rattle.

## Build on Apple silicon

Use macOS 15 or later, Xcode command line tools and the [Rattle Foundation Mac package](https://github.com/rattle-foundation/rattle/blob/631d6848a021131ca9f3ddd9b4fa436f4c8cc915/rattle/docs/macos.md). Tested with commit `631d6848a0`. Set `RATTLE_COMPILER` to the unpacked directory if it differs from `~/.local/opt/rattle-foundation`.

```sh
scripts/build
.build/gallery
```

Use `RELEASE=1 scripts/build` for an optimized build. Keep `libegui.dylib` beside the executable. The Mac compiler builds without proofs.

See [LICENSE](LICENSE) for this port and [LICENSE-egui](LICENSE-egui) for the upstream code.
