#!/bin/sh

# Regenerates rocm*/inst/components.tsv.
# Run from the repository root (or anywhere; paths are resolved relative to
# this script). Requires curl/wget and gzip (apt source only).
#
# apt source (ROCm <= 6.x): pinned versions come from the apt index.
# therock source (ROCm >= 7.x): generates a components.tsv for the TheRock
# multi-arch tarball from stable.repo.amd.com (or ROCM_THEROCK_BASE).

set -e

SCRIPT_DIR=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd)

# component        deb package          extract
COMPONENTS='
core              rocm-core            lib,include,share
runtime           hip-runtime-amd      lib,include,share
hsa-runtime       hsa-rocr             lib,include,share
hsa-dev           hsa-rocr-dev         lib,include
comgr             comgr                lib,include
hip-dev           hip-dev              lib,include,bin,share
device-libs       rocm-device-libs     lib,include,amdgcn
rocblas           rocblas              lib
rocblas-dev       rocblas-dev          lib,include
hipblas           hipblas              lib
hipblas-dev       hipblas-dev          lib,include
hipblas-common    hipblas-common-dev   lib,include
hipblaslt         hipblaslt            lib
hipblaslt-dev     hipblaslt-dev        lib,include
hipfft            hipfft               lib
hipfft-dev        hipfft-dev           lib,include
hipsparse         hipsparse            lib
hipsparse-dev     hipsparse-dev        lib,include
hipsolver         hipsolver            lib
hipsolver-dev     hipsolver-dev        lib,include
rocrand           rocrand              lib
rocrand-dev       rocrand-dev          lib,include
hiprand           hiprand              lib
hiprand-dev       hiprand-dev          lib,include
rccl              rccl                 lib
rccl-dev          rccl-dev             lib,include
miopen            miopen-hip           lib
miopen-dev        miopen-hip-dev       lib,include
rocthrust-dev     rocthrust-dev        include
hipcub-dev        hipcub-dev           include
rocprim-dev       rocprim-dev          include
rocminfo          rocminfo             bin
'

download_file() {
  url="$1"; dest="$2"
  if command -v curl > /dev/null 2>&1; then
    curl -fsSL -o "$dest" "$url"
  elif command -v wget > /dev/null 2>&1; then
    wget -q -O "$dest" "$url"
  else
    echo "ERROR: Neither curl nor wget found." >&2
    exit 1
  fi
}

TMPDIR=$(mktemp -d)
trap 'rm -rf "$TMPDIR"' EXIT

for pkg_dir in "$SCRIPT_DIR"/rocm*/; do
  [ -d "$pkg_dir/inst" ] || continue
  version_env="$pkg_dir/inst/rocm-version.env"
  [ -f "$version_env" ] || continue

  unset ROCM_MINOR ROCM_MAJOR ROCM_PATCH ROCM_PREFIX ROCM_APT_BASE ROCM_APT_SUITE PKG_VERSION \
        ROCM_SOURCE ROCM_THEROCK_BASE ROCM_THEROCK_TARBALL ROCM_VERSION ROCM_DEFAULT_COMPONENTS
  . "$version_env"
  ROCM_SOURCE="${ROCM_SOURCE:-apt}"

  if [ "$ROCM_SOURCE" = "therock" ]; then
    ROCM_THEROCK_BASE="${ROCM_THEROCK_BASE:-https://stable.repo.amd.com/rocm/core/tarball}"
    ROCM_VERSION="${ROCM_VERSION:-${ROCM_MINOR}.0}"
    tarball="${ROCM_THEROCK_TARBALL:-therock-dist-linux-multiarch-${ROCM_VERSION}.tar.gz}"
    url="${ROCM_THEROCK_BASE}/${tarball}"
    echo "==> ${pkg_dir} (ROCm ${ROCM_MINOR}, TheRock)"
    echo "    ${url}"
    out="$pkg_dir/inst/components.tsv"
    printf 'component\tpackage\tversion\tfilename\textract\tlinux_only\n' > "$out"
    cat >> "$out" <<ROWS
core	therock	${ROCM_VERSION}	${tarball}	share,.info	yes
runtime	therock	${ROCM_VERSION}	${tarball}	lib	yes
hip-dev	therock	${ROCM_VERSION}	${tarball}	include,bin	yes
rocblas	therock	${ROCM_VERSION}	${tarball}	lib	yes
hipblas	therock	${ROCM_VERSION}	${tarball}	lib	yes
hipfft	therock	${ROCM_VERSION}	${tarball}	lib	yes
hipsparse	therock	${ROCM_VERSION}	${tarball}	lib	yes
hipsolver	therock	${ROCM_VERSION}	${tarball}	lib	yes
rocrand	therock	${ROCM_VERSION}	${tarball}	lib	yes
hiprand	therock	${ROCM_VERSION}	${tarball}	lib	yes
miopen	therock	${ROCM_VERSION}	${tarball}	lib	yes
rccl	therock	${ROCM_VERSION}	${tarball}	lib	yes
rocthrust	therock	${ROCM_VERSION}	${tarball}	include	yes
hipcub	therock	${ROCM_VERSION}	${tarball}	include	yes
rocprim	therock	${ROCM_VERSION}	${tarball}	include	yes
rocminfo	therock	${ROCM_VERSION}	${tarball}	bin	yes
ROWS
    echo "    wrote ${out}"
    continue
  fi

  index_gz="${TMPDIR}/Packages-${ROCM_MINOR}.gz"
  index_txt="${TMPDIR}/Packages-${ROCM_MINOR}"
  url="${ROCM_APT_BASE}/dists/${ROCM_APT_SUITE}/main/binary-amd64/Packages.gz"

  echo "==> ${pkg_dir} (ROCm ${ROCM_MINOR}, suite ${ROCM_APT_SUITE})"
  echo "    ${url}"
  download_file "$url" "$index_gz"
  gzip -dc "$index_gz" > "$index_txt"

  out="$pkg_dir/inst/components.tsv"
  printf 'component\tdeb_package\tversion\tfilename\textract\tlinux_only\n' > "$out"

  echo "$COMPONENTS" | while read -r component deb extract; do
    [ -z "$component" ] && continue

    row=$(awk -v pkg="$deb" '
      BEGIN { RS = ""; FS = "\n" }
      {
        p = ""; v = ""; f = ""
        for (i = 1; i <= NF; i++) {
          if ($i ~ /^Package: /)  p = substr($i, 10)
          if ($i ~ /^Version: /)  v = substr($i, 10)
          if ($i ~ /^Filename: /) f = substr($i, 11)
        }
        if (p == pkg) { print v "\t" f; exit }
      }
    ' "$index_txt")

    if [ -z "$row" ]; then
      echo "    ERROR: package '${deb}' not found in the index." >&2
      exit 1
    fi

    ver=$(printf '%s' "$row" | cut -f1)
    filename=$(printf '%s' "$row" | cut -f2)
    printf '%s\t%s\t%s\t%s\t%s\tyes\n' \
      "$component" "$deb" "$ver" "$filename" "$extract" >> "$out"
    echo "    ${component}: ${deb} ${ver}"
  done
done
