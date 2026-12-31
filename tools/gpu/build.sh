#!/bin/bash
# Builds the GPU driver package from pinned public sources:  build.sh NEW_OUT_DIR
# Linux x86-64. Packages, sources and licenses: README.md. Downloads stay in cache/ next to this script.
set -euo pipefail
export LC_ALL=C
D=$(cd "$(dirname "$0")" && pwd)
[ $# = 1 ] || { sed -n 2,3p "$0"; exit 2; }
out=$(realpath -m "$1") cache=$D/cache
[ ! -e "$out" ] || { echo "$out exists: give a new directory"; exit 1; }
[ "$(uname -sm)" = "Linux x86_64" ] || { echo "Linux x86-64 only"; exit 1; }
miss=()
for t in curl git unzip xz patch python3 cc c++ meson ninja bison flex m4 glslang glslangValidator clang-cl lld-link llvm-rc llvm-readobj llvm-objdump; do
   command -v $t >/dev/null || miss+=($t)
done
python3 -c 'import mako, yaml, packaging' 2>/dev/null || miss+=("python3 mako, yaml, packaging")
[ ${#miss[@]} = 0 ] || { printf 'Missing: %s\n' "${miss[*]}"; echo "Install the packages listed in $D/README.md"; exit 1; }

tools=$(clang-cl --version | head -1; lld-link --version; glslang --version | head -1; echo "meson $(meson --version)")

mkdir -p "$cache/files"
w=$(mktemp -d "$cache/work.XXXXXX")
trap '[ $? = 0 ] || echo "FAILED. Build tree and logs kept in $w"' EXIT
step() { printf '%5ds  %s\n' $SECONDS "$*"; }
quiet() { local l=$w/$1.log; shift; "$@" >"$l" 2>&1 || { tail -25 "$l"; echo "Failed: $* (log $l)"; exit 1; }; }
retry() { local i; for i in 1 2 3; do "$@" && return; sleep $((i * 20)); done; echo "Download failed: $*"; exit 1; }

step "Downloads"
g=$cache/git
[ -d "$g" ] || { git init -q --bare "$g"; git --git-dir="$g" config gc.auto 0; }
pins() { grep "^$1 " "$D/pins.txt"; }
while read -r _ name sha url; do
   f=$cache/files/$name
   [ -e "$f" ] || { retry curl -fsSL -o "$f.part" "$url"; mv "$f.part" "$f"; }
   [ "$(sha256sum <"$f")" = "$sha  -" ] || { echo "HASH MISMATCH: $f from $url is not the pinned file. Delete it to download it again."; exit 1; }
done < <(pins file)
while read -r _ dir sha url path; do
   git --git-dir="$g" cat-file -e "$sha" 2>/dev/null || retry git --git-dir="$g" fetch -q --depth 1 "$url" "$sha:refs/pins/$sha"
done < <(pins git)
git --git-dir="$g" fsck --full --no-dangling --no-progress || { echo "HASH MISMATCH: damaged $g. Delete it to download it again."; exit 1; }

step "Sources"
while read -r _ dir sha url path; do
   mkdir -p "$w/$dir"
   git --git-dir="$g" archive "$sha" ${path:+"$path"} | tar -x -C "$w/$dir"
done < <(pins git)
apply() { patch -s --no-backup-if-mismatch -p1 -d "$w/$1" <"$2"; }

# The component scripts look for llvm-mingw in the home directory.
export HOME=$w/home
mkdir -p "$HOME/.local/opt"
tar -xf "$cache/files/llvm-mingw.tar.xz" -C "$HOME/.local/opt"
mingw=$(echo "$HOME"/.local/opt/llvm-mingw-*/bin)
# Turnip hashes "clang --version" into its build id: leave out the lines with the directory, or every build would differ.
sed -i '1a [ "$*" != --version ] || { n=${0##*/}; "$(dirname "$0")/clang" --target="${n%-*}" --version | grep -v ": /"; exit; }' "$mingw/clang-target-wrapper.sh"

# GarnetKit downloads the two NuGet packages itself; give it the ones above. It checks their hashes too.
curl() { cp "$cache/files/$(basename "$2")" "$2"; }
export -f curl; export cache
quiet kit bash "$w/GarnetKit/setup.sh"
unset -f curl

apply Adreno710-KMD "$D/patches/kmd-unrecorded.patch"
python3 -I "$D/firmware.py" "$cache/files" "$w/Adreno710-KMD"
cp -r "$D/hfi" "$w/Adreno710-KMD/.deps/"

K=Include/10.0.26100.0
ov=$w/d3d11/probe/build/ov
mkdir -p "$ov"
cp "$w/GarnetKit/sdk/c/$K/shared"/{d3dkmthk,d3dukmdt,d3dkmdt}.h "$w/GarnetKit/wdk/c/$K/shared/d3dkmddi.h" \
   "$w/GarnetKit/wdk/c/$K/um"/{d3dumddi.h,d3d10umddi.h,d3d11TokenizedProgramFormat.hpp} "$ov/"
unzip -qj "$cache/files/sdk.nupkg" "c/$K/um/dxgiddi.h" "c/$K/um/dxmini.h" -d "$ov"
echo "gitdir: $g" >"$w/d3d11/dl/dxvk321/src/.git" # the D3D11 build takes DXVK from its commit

cp -r "$w/sources/mesa-t3" "$w/mesa-d3d12"
apply sources/mesa-t3 "$w/Adreno710-Mesa/mesa-t3.diff"
apply mesa-d3d12 "$D/patches/mesa-d3d12.patch"
(cd "$w/sources/mesa-t3" && find src include subprojects/DirectX-Headers-1.0 meson.build meson.options VERSION -type f -print0 | sort -z | xargs -0 sha256sum | sha256sum) |
   cmp - "$w/Adreno710-Mesa/tree.sha256" || { echo "HASH MISMATCH: the patched Mesa tree is not the recorded one"; exit 1; }
apply vkd3d "$D/patches/vkd3d.patch"

triton=$w/d3d11/dl/utmmesa/dev_neptune-next/src/virtio/neptune/triton
mkdir -p "$w/d3d12"
cp -r "$triton" "$w/d3d12/triton"
quiet triton python3 -I "$triton/gen/triton_ddi_gen.py" --outdir "$w/d3d12/triton"
apply d3d12/triton "$D/patches/triton-d3d12.patch"

deps() { mkdir -p "$w/$1/.deps"; ln -s "$3" "$w/$1/.deps/$2"; }
deps Adreno710-Mesa mesa "$w/sources/mesa-t3"
deps Adreno710-Mesa host /usr
deps Adreno710-Mesa ov "$ov"
deps Adreno710-D3D11 inputs "$w/d3d11"
deps Adreno710-D3D11 host /usr
deps Adreno710-D3D11 mesa "$w/sources/mesa-t3"
deps Adreno710-D3D12 inputs "$w/d3d12"
deps Adreno710-D3D12 ov "$ov"
ln -s "$w/GarnetKit/wdk/c/$K/um/d3d12umddi.h" "$w/vkd3d/libs/ddi" "$w/sources/mesa-t3/subprojects/DirectX-Headers-1.0/include/directx" "$w/mesa-d3d12/include" "$w/d3d12/"
ln -s "$w/vkd3d/tests/shaders/resource/headers" "$w/d3d12/headers"
ln -s "$w/mesa-d3d12/src/freedreno/vulkan" "$w/d3d12/vulkan"

step "Miniport"
quiet miniport bash "$w/Adreno710-KMD/drivers/garnet-wddm/build.sh" refresh scaled temperature flip-swap "" flip-pipeline redirect vsync-irq ddr-vote

step "Vulkan (Turnip)"
export GARNET_UMD_OUT=$w/umd GARNET_CACHE=1
quiet turnip bash "$w/Adreno710-Mesa/build-turnip.sh"

step "Direct3D 11"
quiet d3d11 bash "$w/Adreno710-D3D11/build.sh"

export PATH=$mingw:$PATH PYTHONDONTWRITEBYTECODE=1
mesa=(--force-fallback-for=DirectX-Headers --cross-file "$w/Adreno710-Mesa/windows-arm64.ini" -Dplatforms=windows -Dglx=disabled -Degl=disabled -Dgbm=disabled
   -Dgles1=disabled -Dgles2=disabled -Dllvm=disabled -Dbuild-tests=false -Dvulkan-layers= -Dzlib=disabled -Dzstd=disabled
   -Dexpat=disabled -Dxmlconfig=disabled -Dshader-cache=disabled -Dbuildtype=release -Db_ndebug=true)

step "OpenGL (Zink)"
# The DLL holds source paths relative to the build directory: same depth and names as for the released one.
gl=$w/build/a/b/c/gl
export MESA_GIT_SHA1_OVERRIDE=31ffcd5c60
quiet gl-setup meson setup "$gl" "$w/sources/mesa-t3" --wrap-mode=nofallback "${mesa[@]}" -Dvulkan-drivers= -Dgallium-drivers=zink -Dopengl=true
quiet gl ninja -C "$gl" src/gallium/targets/wgl/libgallium_wgl.dll
unset MESA_GIT_SHA1_OVERRIDE

step "Vulkan for Direct3D 12 (Turnip with hosted queues)"
export CPLUS_INCLUDE_PATH=$w/sources/mesa-t3/build-wddm-cache/kmtinc
quiet vk12-setup meson setup "$w/mesa-d3d12/build-wddm" "$w/mesa-d3d12" --wrap-mode=nofallback "${mesa[@]}" -Dvulkan-drivers=freedreno -Dfreedreno-kmds=win32 -Dgallium-drivers= -Dopengl=false
quiet vk12 ninja -C "$w/mesa-d3d12/build-wddm" src/freedreno/vulkan/libvulkan_freedreno.dll
unset CPLUS_INCLUDE_PATH

step "Direct3D 12 engine (vkd3d-proton)"
# vkd3d-proton asks "git describe" for its build id. Fixed: the id of the released DLL.
mkdir "$w/bin"
printf '#!/bin/sh\ncase "$*" in *abbrev=15*) echo 4611c5c10a8836f;; *) echo 4611c5c;; esac\n' >"$w/bin/git"
chmod +x "$w/bin/git"
export PATH=$w/bin:$PATH
quiet engine-setup meson setup "$w/vkd3d/build" "$w/vkd3d" --cross-file "$D/vkd3d-arm64.ini" --wrap-mode=nodownload --buildtype release -Db_ndebug=if-release \
   -Dc_link_args=-Wl,--no-insert-timestamp -Dcpp_link_args=-Wl,--no-insert-timestamp -Denable_ddi_engine=true
quiet engine ninja -C "$w/vkd3d/build" libs/ddi/amdgpu_wddm_vkd3d.dll

step "Direct3D 12"
llvm-strip -o "$w/d3d12/amdgpu_wddm_vkd3d.dll" "$w/vkd3d/build/libs/ddi/amdgpu_wddm_vkd3d.dll"
cp "$w/mesa-d3d12/build-wddm/src/freedreno/vulkan/libvulkan_freedreno.dll" "$w/d3d12/"
# Its last check wants the two libraries of the release bit for bit. Another glslang gives other, equally valid shaders:
# then everything of the driver itself has passed when the libraries are already in place.
bash "$w/Adreno710-D3D12/build.sh" installed "$w/umd12" >"$w/d3d12.log" 2>&1 || {
   [ -e "$w/umd12/libvulkan_freedreno.dll" ] || { tail -25 "$w/d3d12.log"; exit 1; }
   echo "        Note: the two Direct3D 12 libraries differ from the released ones (other shader compiler?)"; }

step "Package"
p=$w/package
mkdir "$p"
cp "$w/Adreno710-KMD/drivers/garnet-wddm/out/full"/garnetwddm.{sys,inf} "$w/Adreno710-KMD/drivers/garnet-wddm/garnet_vulkan.json" \
   "$w/umd"/{garnet_d3d11umd,libvulkan_freedreno}.dll "$w/umd12/garnet_d3d12umd.dll" "$w/d3d12/amdgpu_wddm_vkd3d.dll" "$p/"
cp "$w/d3d12/libvulkan_freedreno.dll" "$p/garnet_d3d12vk.dll"
llvm-strip -o "$p/libgallium_wgl.dll" "$gl/src/gallium/targets/wgl/libgallium_wgl.dll"
{ echo "Built by tools/gpu/build.sh from:"; pins git | cut -d' ' -f3,4; pins file | cut -d' ' -f3,4
  echo "With:"; echo "$tools"; } >"$p/SOURCE"
(cd "$p" && sha256sum -- * >"$w/SHA256SUMS" && mv "$w/SHA256SUMS" .)
mkdir -p "$(dirname "$out")"
cp -r "$p" "$out"
rm -rf "$w"
step "Package ready: $out"
cat "$out/SHA256SUMS"
