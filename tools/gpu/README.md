# GPU driver package from source

Builds the WDDM driver package 0.0.116.0 for the Adreno 710 on an x86-64 Linux PC. Unsigned.

```bash
sudo apt install bison clang curl flex g++ git glslang-tools lld llvm m4 meson ninja-build patch \
    python3 python3-mako python3-packaging python3-yaml unzip xz-utils
bash tools/gpu/build.sh NEW_OUT_DIR
```

Tested with the package versions of Ubuntu 26.04 (clang 21.1.8, glslang 16.2.0, Meson 1.10.1).
Another clang changes `garnetwddm.sys`; another glslang changes the shaders inside the other libraries.
Needs about 4 GB of free disk in this directory; 0.5 GB of downloads stay in `cache/` and are checked again in every
run. After a failure the build tree stays in `cache/work.*`: delete it.

With those versions the files are the released ones bit for bit, except two:

- `libvulkan_freedreno.dll`: only its build id. Turnip hashes the compiler's directory into it; this build leaves that out.
- `garnet_d3d12umd.dll`: the released one was compiled before surfaces carried the rotation of the display. It refuses
  rotated ones; this one takes them, as the miniport and Direct3D 11 do. Not tested on the phone.

The result holds Qualcomm firmware inside `garnetwddm.sys` and code under the LGPL. Read the licenses below before you
give it to others.

## Inputs

`pins.txt` has the address and SHA-256, or the Git commit, of each one. A file that does not match stops the build.

| Input | Used for | License |
|---|---|---|
| Adreno710-KMD, -D3D11, -D3D12, -Mesa, GarnetKit | our sources and build scripts | MIT |
| Mesa 27.0.0-devel | Turnip, Zink | MIT and others, per file |
| DirectX-Headers | headers | MIT |
| utmapp/mesa, `triton` | Direct3D 11 and 12 DDI translation | MIT |
| DXVK 3.2.1 | Direct3D 11 | Zlib |
| D-Ogi/vkd3d-proton | Direct3D 12 engine | LGPL 2.1 or later |
| D-Ogi/dxil-spirv, dxbc-spirv, libdisplay-info | parts of the two above | MIT |
| SPIRV-Headers, Vulkan-Headers | headers | MIT, Apache 2.0 |
| SPIRV-Cross, SPIRV-Tools | parts of dxil-spirv | Apache 2.0 |
| llvm-mingw 20261215 | compiler of the user-mode libraries | Apache 2.0 with LLVM exception, others |
| WDK and SDK 10.0.26100.1 (NuGet) | headers, kernel libraries | Microsoft license terms |
| `gmu_gen70000.bin`, linux-firmware 20261224 | GPU power controller | Qualcomm, redistributable (`LICENSE.qcom-3`) |
| `a710_sqe.fw`, `a710_zap.*`, vendor tree of the phone | GPU command processor, secure start | Qualcomm, no license stated |

## Files here

- `patches/mesa-d3d12.patch`: Mesa for `garnet_d3d12vk.dll`: our Windows port and queues owned by the Direct3D 12
  runtime. License of each Mesa file; the new `garnet_*_abi.h` files are ours, MIT.
- `patches/vkd3d.patch`: five files of vkd3d-proton changed by GarnetWoA in December 2026 (bundles, linear textures
  the CPU can see, sample positions, view instancing). LGPL 2.1 or later.
- `patches/triton-d3d12.patch`: Triton for Direct3D 12, applied after its generator ran. MIT.
- `patches/kmd-unrecorded.patch`: lets the miniport build without the maintainer's package records. MIT.
- `firmware.py`: turns the firmware files into the inputs of the miniport's `gen.py`.
- `hfi/`: numbers the miniport sends to the GPU. `perf_tbl.txt`, `bw_tbl_ddr7.txt`: clock and bandwidth votes, from
  Qualcomm's public KGSL driver and the phone's command database. `cp-bringup/`: register values from KGSL.
  `v10-cp.txt`: the same values and what the device read back.
- `vkd3d-arm64.ini`: Meson cross file.
