# Changelog

## 1.0.0 — Initial VICE Release (based on `larp`)

- **VICE Core (`vice.exe`) & Launcher (`vice-launcher.exe`)**: Rebuilt and rebranded standalone Windows x64 build with GitHub Actions automated packaging (`vice-win64.zip` and `vice-amd-win64.zip`).
- **8 GB VRAM / 16 GB RAM Stutter Prevention (`cardmem.rs`, `placeline.rs`, `ownedslab.rs`, `pipeline/make.rs`, `staging.rs`)**: Widened safety reserve margin (`budget / 12`, `512 MiB` min), `70%` shadow placement cap, `16 MiB/frame` PCIe shadow promotions, capped `<= 4` shader compiler threads on `<= 16.5 GiB` RAM, and `3000 ms` staging arena trimming.
- **Texture Streaming & Loading (`mips.rs`, `texevents.rs`)**: Work-stealing `2–3` detile workers, `2` parallel texture event readers, and 2× faster partial-mip promotion (`WATCH_FRAMES = 4`, `WATCH_MOST = 512`).
- **30 FPS Laptop Pacing (`frame.rs`)**: Scales busy-spin tail down to `500 us` at 30 FPS (`>= 28 ms` tick interval).
- **AMD Radeon Edition (`host.rs`, `lower.rs`, `drivercache.rs`, `reflex.rs`, `build-amd.ps1`)**: First-class `0x1002` GPU detection, `LARP_AMD_COMPAT=1`, continuous AMD + NVIDIA DXCache trimming, FSR preset support, and dedicated `vice-amd-win64.zip` packaging.
