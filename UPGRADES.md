# VICE — 30 FPS RTX 5050 Laptop (8 GB VRAM / 16 GB RAM) & AMD Edition Upgrades

## 1. Stable 30 FPS on RTX 5050 Laptop (8 GB VRAM / 16 GB RAM)
- **Tighter VRAM reserve margin (`crates/larp-gpu/src/cardmem.rs`)**: Sub-10 GiB GPUs reserve `max(budget / 12, 512 MiB)` (~608–640 MiB on Windows 8 GB DXGI budgets) instead of `budget / 16`, and lower shadow placement ceiling from 80% to 70% (`placement_room_since`), preventing WDDM PCIe paging spikes.
- **Smoothed PCIe promotion (`crates/larp-gpu/src/cardmem/placeline.rs`)**: Caps read-only shadow promotions to `16 MiB/frame` (overrideable with `LARP_PLACE_MOVE_MB`) instead of `64 MiB/frame` on 8 GB GPUs.
- **Halved slab slack (`crates/larp-gpu/src/ownedslab.rs`)**: Reduces pinned buffer-slab slack from `64 MiB` to `32 MiB` when `cardmem::tight_budget()` is true.
- **Power-aware 30 FPS pacing (`crates/larp-gpu/src/frame.rs`)**: Drops the busy-spin tail from `1500 us` to `500 us` at frame intervals `>= 28 ms` (30 FPS), freeing laptop TDP headroom for the GPU.

## 2. Reliable Texture Loading (Prevent Black/Missing/Stalled Textures)
- **Parallel loaded-texture detiling (`crates/larp-gpu/src/mips.rs`)**: Replaces the single `larp-detile` channel thread with a work-stealing 2–3 thread pool sharing `Arc<Mutex<mpsc::Receiver<_>>>`, clearing streaming burst queues without main-thread fallback stalls while respecting a `128 MiB` tight-RAM snapshot cap.
- **Parallel texture-event reader + faster mip promotion (`crates/larp-gpu/src/texevents.rs`)**: Runs 2 `larp-textures-*` worker threads, halves `LARP_FILLED_LEVELS` watcher cadence (`WATCH_FRAMES = 4`, `WATCH_MOST = 512`) so partial textures promote twice as fast, and bounds pending upload staging to `128 MiB` on `<= 18 GiB` RAM hosts.
- **8 GB launcher preset (`launcher/src-tauri/src/pcsetup.rs`, `launcher/src/main.ts`)**: Recommends `Series S + 1 level down` for 8 GB cards instead of unconstrained `default`.

## 3. System Memory Optimization (16 GB RAM Stutter Prevention)
- **RAM-bounded PSO compiler workers (`crates/larp-gpu/src/pipeline/make.rs`)**: Adds `memory_cap(total_ram_gib, amd_compat)` so 16 GB laptops run at most `4` shader compiler workers (instead of up to 15+ on 20-thread CPUs), saving ~4–6 GB of peak commit charge and eliminating pagefile thrashing (`LARP_PSO_WORKERS` override supported).
- **Aggressive upload staging trim (`crates/larp-gpu/src/staging.rs`)**: Drops retained idle arenas from `4` to `1` per `Staging` on tight RAM hosts (`<= 18 GiB`) and cuts idle expiry from `5s` to `3s`.
- **Tighter kept-mip cache ceiling (`crates/larp-gpu/src/mips.rs`)**: Scales kept-mip cache to `target / 32` (`96–256 MiB`) on 16 GB systems.

## 4. Dedicated AMD Radeon Edition & Continuous Cache Trimming
- **Native AMD (`0x1002`) support (`crates/larp-gpu/src/host.rs`, `crates/larp-shader/src/emit/lower.rs`, `launcher/src-tauri/src/pcsetup.rs`)**: First-class AMD RDNA detection (`LARP_AMD_COMPAT=1`), caps shader compile workers to `<= 4` to avoid `amdxc64.dll` crashes, short-circuits NVAPI Reflex probes cleanly (`crates/larp-gpu/src/reflex.rs`), and trims `\AMD\DxCache\`, `\AMD\D3DSCache\`, and `\D3DSCache\` continuously past startup (`crates/larp-gpu/src/drivercache.rs`).
- **AMD Edition Packager**: Run `.\scripts\build-amd.ps1` on Windows x64 to emit `dist\vice-amd-win64.zip` alongside `presets\launch-amd-30fps.ps1`.
