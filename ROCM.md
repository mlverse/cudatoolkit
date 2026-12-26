# cudatoolkit (ROCm)

R packages that provide ROCm toolkit binaries at install time. Source packages are lightweight — components are fetched during installation.

- ROCm 6.x: pre-built `.deb` packages from `repo.radeon.com` (no `apt install`).
- ROCm 10.x: TheRock multi-arch tarballs from `stable.repo.amd.com` (primary source, per <https://github.com/ROCm/TheRock/blob/main/RELEASES.md>).

## Packages

+------------+------+-------------------------------------------------------------------------------+
| Package    | ROCm | Source                                                                        |
+============+======+===============================================================================+
| `rocm6.4`  | 6.4  | `repo.radeon.com` apt `.deb` (`opt/rocm-6.4.0/`)                              |
+------------+------+-------------------------------------------------------------------------------+
| `rocm10.0` | 10.0 | TheRock `therock-dist-linux-gfx{version}-10.0.0.tar.gz` (AMD supported list)  |
|            |      | or TheRock `therock-dist-linux-multiarch-10.0.0.tar.gz` (other)               |
+------------+------+-------------------------------------------------------------------------------+

## Installation

``` r
# Install the remotes package if needed
install.packages("remotes")

# Install a ROCm toolkit
remotes::install_github("mlverse/cudatoolkit/rocm6.4")
remotes::install_github("mlverse/cudatoolkit/rocm10.0")
```

`configure` downloads the artifacts listed in `inst/components.tsv` and installs the payload into the R library. ROCm 6.x uses `.deb` packages extracted with `dpkg-deb -x` (or `ar` + `tar`); ROCm 10.x uses TheRock tarballs.

### Installing specific components

`ROCM_COMPONENTS` selects which components are installed (comma-separated names from `inst/components.tsv`, or `all`).

**ROCm 6.x (apt `.deb` packages):** selection controls what is downloaded and installed. The default is a lean set (runtime, HSA, HIP headers, device libs, comgr, rocBLAS/hipBLAS, hipFFT, hipSPARSE, hipSOLVER, rocRAND/hipRAND and their `-dev` packages). `miopen`, `rccl`, `hipblaslt` and the header-only Thrust/CUB/rocPRIM packages are opt-in.

``` r
Sys.setenv(ROCM_COMPONENTS = "runtime,rocblas,hipblas-common")
remotes::install_github("mlverse/cudatoolkit/rocm6.4", ref = "rocm6.4")
```

Installing **all components** is large (\~15 GB for ROCm 6.x): `rocblas` is \~3.6 GB, `hipblaslt` \~2.7 GB and `miopen` \~2.2 GB installed.

``` sh
ROCM_CACHE=~/.cache/rocm ROCM_COMPONENTS=all R CMD INSTALL rocm6.4
```

**ROCm 10.x (TheRock tarball):** the tarball is downloaded and extracted as a whole, so `ROCM_COMPONENTS` does **not** reduce download size or extraction peak. After extraction, `configure` installs only the selected component payloads (matching libraries, headers, binaries, and CMake/share metadata), which can reduce the final installed size. Component dependencies are not resolved automatically; include prerequisites such as `core`, `runtime`, and `hip-dev` when needed. The package default is `all`.

``` sh
# Install only selected ROCm 10.x components (smaller installed footprint)
ROCM_CACHE=~/.cache/rocm ROCM_COMPONENTS=core,runtime,hip-dev,rocblas,hipblas R CMD INSTALL rocm10.0
```

To reduce download size, select a GPU-specific TheRock tarball (see below). Downloads are cached in `ROCM_CACHE` (default `~/.cache/rocm`) to avoid re-downloading artifacts.

### Selecting a GPU-specific TheRock tarball (ROCm 10.x)

The default multiarch TheRock tarball is large (about 8.8 GB to download for ROCm 10.0.0, plus roughly 2 x 20 GB for extraction and the installed payload; plan for several tens of GB of free disk space).
The ROCm 10.x package attempts to detect the local AMD GPU and downloads a matching GPU-specific tarball when available, which is much smaller than the multiarch tarball.

If detection fails or if you need to override the GPU gfx model, you can use:

+----------------------------+-------------+--------------------------------------------------------+
| Variable                   | Default     | Purpose                                                |
+============================+=============+========================================================+
| `TORCH_ROCM_ARCH`          | auto        | GPU arch for TheRock tarball selection (e.g. `gfx90a`) |
+----------------------------+-------------+--------------------------------------------------------+
| `HSA_OVERRIDE_GFX_VERSION` | auto        | Runtime gfx version fallback (`9.0.12` -\> `gfx90c`)   |
+----------------------------+-------------+--------------------------------------------------------+
| `ROCM_THEROCK_TARBALL`     | auto        | Force a TheRock tarball filename (or `auto`)           |
+----------------------------+-------------+--------------------------------------------------------+

For ROCM 10.x package installs, `configure` selects a tarball before download in that order:

1.  `TORCH_ROCM_ARCH` (build-time, PyTorch) — first `gfx*` token is used (e.g. `gfx90a` or `gfx90a;gfx942`).
2.  `HSA_OVERRIDE_GFX_VERSION` (runtime) — converted to a `gfx` arch (e.g. `9.0.0` -\> `gfx900`, `9.0.12` -\> `gfx90c`).
3.  Auto-detection from `/sys/class/kfd/kfd/topology/nodes/*/properties` (`gfx_target_version`, no root / no ROCm required), with `rocminfo` as fallback. If multiple GPUs are detected, the first detected arch is used (set `TORCH_ROCM_ARCH` to override).

The detected arch is mapped to an available TheRock tarball name and verified with an HTTP probe; if no GPU-specific tarball is published, it falls back to `therock-dist-linux-multiarch-${ROCM_VERSION}.tar.gz`.

``` sh
# explicit GPU arch 
TORCH_ROCM_ARCH=gfx942 R CMD INSTALL rocm10.0

# or runtime override value
HSA_OVERRIDE_GFX_VERSION=9.4.2 R CMD INSTALL rocm10.0

# force a specific tarball / disable auto-selection
ROCM_THEROCK_TARBALL=therock-dist-linux-multiarch-10.0.0.tar.gz R CMD INSTALL rocm10.0
```

`USE_ROCM=1` is a PyTorch build flag and is not used for tarball selection.

### Overriding platform detection

ROCm packages are only available for Linux x86_64; platform detection fails on other platforms. `ROCM_PLATFORM` exists mainly for tests and error messages:

``` r
Sys.setenv(ROCM_PLATFORM = "linux-x64")
```

### Large downloads

ROCm 10.x tarballs are several GB. A progress bar is on by default and turned off in CI or when `ROCM_NO_PROGRESS` is set. Network behaviour can be tuned with:

+-------------------------+-----------------+---------------------------------------------+
| Variable                | Default         | Purpose                                     |
+=========================+=================+=============================================+
| `ROCM_DOWNLOAD_TIMEOUT` | `21600`         | Overall budget per attempt (6h)             |
+-------------------------+-----------------+---------------------------------------------+
| `ROCM_CONNECT_TIMEOUT`  | `60`            | Seconds to establish a connection           |
+-------------------------+-----------------+---------------------------------------------+
| `ROCM_RETRIES`          | `10`            | Retries on connection failure (with resume) |
+-------------------------+-----------------+---------------------------------------------+
| `ROCM_CACHE`            | `~/.cache/rocm` | Persistent download cache directory         |
+-------------------------+-----------------+---------------------------------------------+

A stalled transfer is aborted (and resumed) after 120 s below 1 KB/s rather than failing the whole installation. Partial downloads are kept in `ROCM_CACHE` (default `~/.cache/rocm`) so a rerun resumes them.

## Usage

``` r
library(rocm6.4)

# Path to shared libraries (*.so)
lib_path()

# Path to the shared headers (include/hip, include/rocblas, ...)
include_path()

# Validate a component name, still returns the shared include root
include_path("hipsparse")

# Path to component binaries (e.g., rocminfo, hipcc helpers)
bin_path("rocminfo")

# Path to a component's installation root
rocm_path("runtime")

# Alias for lib_path(); all components share one library directory
all_lib_paths()
```

`include_path()` contains `hip/`, `rocblas/`, `hipsparse/`, ... just like `/opt/rocm/include`; the version metadata is available at `file.path(include_path(), "..", ".info", "version")`.

## Available components

core, runtime, hsa-runtime, hsa-dev, comgr, hip-dev, device-libs, rocblas, rocblas-dev, hipblas, hipblas-dev, hipblas-common, hipfft, hipfft-dev, hipsparse, hipsparse-dev, hipsolver, hipsolver-dev, rocrand, rocrand-dev, hiprand, hiprand-dev, rccl, rccl-dev, miopen, miopen-dev, hipblaslt, hipblaslt-dev, rocthrust-dev, hipcub-dev, rocprim-dev, rocminfo

The default set is: core, runtime, hsa-runtime, hsa-dev, hip-dev, device-libs, comgr, rocblas, rocblas-dev, hipblas, hipblas-dev, hipblas-common, hipfft, hipfft-dev, hipsparse, hipsparse-dev, hipsolver, hipsolver-dev, rocrand, rocrand-dev, hiprand, hiprand-dev.

`inst/components.tsv` is generated by `resolve-rocm.sh` and has the columns:

```         
component  package|deb_package  version  filename  extract  linux_only
```

`component` is the name used by the public API. For apt-based packages the second column is the Debian package and `filename` is pool-relative; for TheRock packages it is `therock` and `filename` is the tarball name. `extract` is the comma-separated list of top-level directories to keep (`lib`, `include`, `bin`, `share`, `.info`, `amdgcn`).

## Supported platforms

- Linux x86_64

macOS and Windows are not supported (no ROCm). ROCm 6.x uses Ubuntu 22.04 "jammy" `.deb` payloads; ROCm 10.x uses TheRock Linux multi-arch tarballs.

## Development

The repo uses a `shared-rocm/` directory for files common to all ROCm versions. Version-specific configuration lives in each `rocm*/inst/` directory.

### Installed layout

```         
inst/
  include/                  all headers (include/hip, include/rocblas, ...)
  lib/                      all shared libraries (single directory)
  .info/version             ROCm version (copied from rocm-core)
  rocm/<component>/
    bin/                    tools (hipcc helpers, rocminfo, ...)
    share/                  licenses and data
    amdgcn/                 device bitcode (device-libs only)
    lib/cmake/              CMake package files
    .info/version           ROCm version (copied from rocm-core)
```

Headers and libraries are merged into shared directories because ROCm components resolve each other by soname and include path, mirroring `/opt/rocm/{include,lib}`. `rocm_path(component)` keeps per-component binaries, data and CMake files namespaced. `configure` sets `RPATH` to `$ORIGIN:$ORIGIN/rocm_sysdeps/lib:$ORIGIN/host-math/lib` so the shared directory is used before `LD_LIBRARY_PATH`.

### Updating component versions

1.  Edit `rocm*/inst/rocm-version.env` with new toolkit/suite versions (`ROCM_MINOR`, `ROCM_PREFIX`, `ROCM_APT_BASE`, `ROCM_APT_SUITE`).
2.  Run `./resolve-rocm.sh` to regenerate `inst/components.tsv` from the apt `Packages.gz` index.
3.  Run `./sync-rocm.sh` to copy shared files and regenerate DESCRIPTION files.
4.  Commit and push.

### Adding a new ROCm version

1.  Create a new directory: `mkdir -p rocm{X.Y}/inst`

2.  Add `rocm{X.Y}/inst/rocm-version.env` with the version info:

    ```         
    ROCM_MINOR="X.Y"
    ROCM_MAJOR="X"
    ROCM_PATCH="Z"
    ROCM_PREFIX="opt/rocm-X.Y.Z"
    ROCM_APT_BASE="https://repo.radeon.com/rocm/apt/X.Y"
    ROCM_APT_SUITE="jammy"
    PKG_VERSION="0.1.0"
    ROCM_DEFAULT_COMPONENTS="..."
    ```

3.  Run `./resolve-rocm.sh` and `./sync-rocm.sh`.

4.  Commit and push.

### Editing shared files

Edit files in `shared-rocm/` (`configure`, `NAMESPACE`, `R/paths.R`, `LICENSE`, `DESCRIPTION.template`), then run `./sync-rocm.sh` to propagate changes to all packages.

### CI

`.github/workflows/test-install.yaml` has a `test-rocm` job matrix that installs a small component subset for each ROCm package and checks the API, headers, version metadata and `$ORIGIN` RPATH.

## Relationship to torch

The torch ROCm CI uses:

1.  `rocm6.4` for the ROCm SDK (this package);
2.  the official libtorch ROCm archive from `download.pytorch.org` (`libtorch-shared-with-deps-<version>+rocm<X.Y>.zip`).

The kit stages libtorch with `--from-zip` and reads the SDK paths from `rocm_path()` / `include_path()` (`ROCM_PATH` = the installed package root); no Python venv is involved.

## Open questions

- `hipcc`/LLVM are not included yet. Building ROCm kernels from R needs `clang`/`lld` (the `rocm-llvm` package); add it when needed.
- CI: a full install is too heavy for every run; the `test-rocm` job uses a small subset and the `ROCM_CACHE` directory can be cached.
- Generate `man/` from the roxygen comments before a release (the package currently installs without help pages).
- Compatibility with `load_cudatoolkit_libs()` in `{torch}` (package-name detection, ROCm vs CUDA) is still to be validated.
