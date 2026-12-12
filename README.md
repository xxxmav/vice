# VICE

**VICE** is a performance-tuned Windows x64 compatibility runtime and launcher built on the [`larp`](https://github.com/larpcity/larp) / `VIctory` core, engineered for **locked 30 FPS stability on 8 GB VRAM / 16 GB RAM laptops** (such as NVIDIA RTX 5050 Laptop), **reliable stutter-free texture streaming**, and **first-class AMD Radeon RDNA support**.

**This repository and its release ZIPs contain no original game files, game code, game assets, saves, caches, or proprietary SDK binaries.** Supply your own copy of the Xbox Series title. This project is independent of the game's developer and publisher and uses hand-written / translated HLSL replacement shaders under `shaders/replace/`.

## Core VICE Improvements

| Subsystem | What Changed | Why It Matters |
| --- | --- | --- |
| **8 GB VRAM Reserve & Paging** (`cardmem.rs`, `placeline.rs`, `ownedslab.rs`) | Raises WDDM/DWM safety reserve on `< 10 GiB` GPUs to `max(budget / 12, 512 MiB)`, lowers shadow placement ceiling to `70%`, halves slab slack (`32 MiB`), and caps PCIe read-only shadow promotions to `16 MiB/frame`. | Prevents sudden WDDM PCIe paging spikes and stutters on 8 GB cards like RTX 5050 Laptop & RX 7600M. |
| **16 GB RAM Guardrails** (`pipeline/make.rs`, `staging.rs`, `drivercache.rs`) | Caps shader PSO compiler workers to `4` when physical RAM is `<= 16.5 GiB`, trims idle staging arenas to `1` after `3000 ms`, and continuously trims NVIDIA & AMD DXCache mappings. | Eliminates 5–8 GB compiler commit spikes and pagefile freezes on 16 GB systems. |
| **Faster Texture Loading** (`mips.rs`, `texevents.rs`) | Replaces single-thread texture detiling with a `2–3` worker pool + `2` parallel stream readers, halves partial-mip promotion delay (`8 -> 4` frames), and doubles filled-level batching (`256 -> 512`). | Stops blurry, missing, or stalled world textures without blowing up 16 GB system RAM (`128 MiB` staging bounds). |
| **30 FPS Pacing** (`frame.rs`) | Scales busy-spin tail from `1500 us` down to `500 us` when frame interval `>= 28 ms` (30 FPS). | Frees laptop CPU thermal/power headroom for GPU boost clocks. |
| **AMD Radeon Edition** (`host.rs`, `lower.rs`, `reflex.rs`, `scripts/build-amd.ps1`) | Auto-detects `VendorId == 0x1002`, enables `LARP_AMD_COMPAT=1`, caps `amdxc64.dll` compile workers (`<= 4`), bypasses NVAPI probes, trims `\AMD\DxCache\` / `\AMD\D3DSCache\`, and ships `vice-amd-win64.zip`. | Native RDNA 2 / 3 / 4 stability with FidelityFX FSR upscaling and zero NVIDIA-only blocks. |

## System Requirements

- **GPU**: NVIDIA GeForce RTX (including 8 GB RTX 5050 Laptop) **or** AMD Radeon RDNA 2 / 3 / 4 with DirectX 12 Shader Model 6.6, Resource Binding Tier 3, and DXR Hardware Ray Tracing.
- **OS & CPU**: Windows 10 or Windows 11 x64, x86-64-v3 CPU (AVX2), 16 GB+ system RAM with a **System Managed** Windows pagefile.
- **Runtimes**: Microsoft D3D12 Agility SDK `1.620.2` (plus optional DLSS, FidelityFX FSR, Streamline, MFG-Unlocker, and SDL3 via `scripts\get-runtimes.ps1`).

## Quick Start

### Option A — Ready-to-Run Release ZIPs (GitHub Releases)

Every push to `main` runs `cargo test --workspace --locked` and builds both release bundles via GitHub Actions:
- **NVIDIA RTX**: `vice-win64.zip`
- **AMD Radeon**: `vice-amd-win64.zip`

1. Extract your ZIP into a writable folder **outside** your game directory.
2. Fetch required D3D12 / upscaler DLLs:
   ```powershell
   .\scripts\get-runtimes.ps1 -Components D3D12,DLSS,Streamline,MFG,FSR,SDL3
   ```
3. Launch with the tuned 30 FPS wrapper for your GPU:
   ```powershell
   # NVIDIA RTX 5050 Laptop (8 GB VRAM / 16 GB RAM, locked 30 FPS)
   .\presets\launch-rtx5050-30fps.ps1 -GameExe "F:\Games\YourTitle\game_scarlett_master.exe" -ViceExe ".\vice.exe"

   # AMD Radeon RDNA (30 FPS + FSR)
   .\presets\launch-amd-30fps.ps1 -GameExe "F:\Games\YourTitle\game_scarlett_master.exe" -ViceExe ".\vice.exe"
   ```

### Option B — Direct CLI Launch

```powershell
$env:LARP_RESOLUTION = '1920x1080'
$env:LARP_FRAME_RATE = '30'
.\vice.exe run "F:\Games\YourTitle\game_scarlett_master.exe" --execute --console series-s --card-budget 7168
```

Check active cache and data locations anytime with `.\vice.exe config` (defaults to `%LOCALAPPDATA%\larp\data` and `%LOCALAPPDATA%\larp\cache`, or override via `LARP_DATA_DIR` and `LARP_CACHE_DIR`).

### Offline Shader Prewarming

Pre-compile gameplay shaders into `LARP_CACHE_DIR\shaders` before launching:

```powershell
.\vice.exe prepare-shaders "F:\Games\YourTitle" --pipelines
```

## Features Included

- **Built-in Ultrawide (`crates/larp-ultrawide`)**: Toggle `LARP_ULTRAWIDE=1` or enable in the launcher for 21:9 / 32:9 aspect ratios with scaled HUD (`ultrawide\uw-options.ini`).
- **Mods Loader (`mods\`)**: `.dll` and `.asi` plugins placed in `mods\` beside `vice.exe` load automatically (`LARP_NO_MODS=1` to disable).
- **Native PC Keyboard & Mouse Controls**: Raw 1:1 mouse aiming, per-seat driving/aircraft controls, `F9` performance overlay, `F10` in-game settings/controls, and `Alt+Enter` borderless toggle.
- **Post-Processing Toggles (`settings.ini`)**: Toggle `motion_blur`, `depth_of_field`, `vignette`, `aim_vignette`, `dark_edges`, and `heat_haze`.

## Build from Source (Windows x64)

Prerequisites:
- [Rust](https://rustup.rs/) (`x86_64-pc-windows-msvc`, toolchain pinned in `rust-toolchain.toml`)
- Visual Studio Build Tools (Desktop C++ x64 workload + Windows 10/11 SDK with `dxc.exe`)
- Optional GUI launcher: Node.js, pnpm, and WebView2 (`cd launcher && pnpm install && pnpm tauri build`)

```powershell
# Build standard release (dist\vice-win64.zip)
.\scripts\build-release.ps1

# Build AMD Radeon Edition (dist\vice-amd-win64.zip)
.\scripts\build-amd.ps1
```

## License & Upstream Credits

VICE is licensed under **GPL-3.0-or-later** ([LICENSE](LICENSE)). Any redistributed binary release must include corresponding source access under GPLv3 Section 6.

VICE builds upon open-source work from the Xbox Series compatibility ecosystem:
- **larp** (`larpcity/larp`, `CNF-larp-GTA-6`, `gamingwithhomie/larp`) and **VIctory** (`Marvisak/VIctory`) — core Xbox Series translation, HLE, GPU, shader compiler, audio, and runtime layer (GPL-3.0-or-later).
- **Darner** (`TrustNo1/Darner`) & **VI-Patch** — mouse/keyboard bindings and post-processing shader toggles.
- **VI-Ultrawide** (`outcome/VI-Ultrawide`) — built-in ultrawide and aspect-ratio patching.
- **Universal MFG-Unlocker** (`dashdogy/MFG-Unlocker`) — optional on-demand DLSS Frame Generation unlocker verified via pinned SHA-256.
- **XCL** (`ivall/xcl`), **OceanDrive** (`SpaYco/OceanDrive`), **Gimzzy** (`GimzzyLarpSrcV3.0.0`), **DropItLikeItsHot**, **MiniXS**, and **Boxon** — upstream stability, async audio, DXR, shader, and cache optimizations.
