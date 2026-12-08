#!/bin/bash
# prepare-source.sh - DKMS PRE_BUILD for radeon-lvds-ssfix.
# 1. Fetch drivers/gpu/drm/radeon for the target kernel version from kernel.org.
# 2. Apply every patches/NN-*.py in order (anchor-based, idempotent; any failure aborts the build).
# 3. Make radeon's tracepoint header resolvable in an out-of-tree (headers-only) build.
#
# Why kernel.org and not the distro's git: one ~160 MB tarball stream finishes in under a minute on
# this machine, whereas a sparse/blobless clone of archlinux/linux ran for over 8 minutes. Arch does
# not patch drivers/gpu/drm/radeon, so mainline-stable radeon X.Y.Z is what Arch builds.
# Kernel.org drops the trailing ".0" of a .0 release (7.0.0 -> linux-7.0), so both forms are tried.
# Runs with cwd = the DKMS build dir.
set -euo pipefail

kver="${1:-${kernelver:-$(uname -r)}}"      # e.g. 6.18.51-1-lts
base="${kver%%-*}"                          # -> 6.18.51
maj="${base%%.*}"                           # -> 6
log() { printf '[radeon-lvds-ssfix/prepare] %s\n' "$*" >&2; }
tmp="$(mktemp -d)"; trap 'rm -rf "$tmp"' EXIT

cands="$base"; case "$base" in *.0) cands="$cands ${base%.0}" ;; esac
got=""
for v in $cands; do
  log "fetching kernel.org linux-$v (radeon subtree only)"
  if curl -fsSL --retry 3 "https://cdn.kernel.org/pub/linux/kernel/v${maj}.x/linux-${v}.tar.xz" \
      | tar -xJ -C "$tmp" "linux-${v}/drivers/gpu/drm/radeon" 2>/dev/null \
     && [ -f "$tmp/linux-${v}/drivers/gpu/drm/radeon/radeon_atombios.c" ]; then
    got="$tmp/linux-${v}"; break
  fi
  log "  linux-$v not usable, trying next candidate"
done
[ -n "$got" ] || { log "FATAL: could not fetch radeon source for $kver (network?)"; exit 1; }

mkdir -p ./drivers/gpu/drm/radeon
cp -a "$got/drivers/gpu/drm/radeon/." ./drivers/gpu/drm/radeon/

for p in ./patches/[0-9][0-9]-*.py; do
  log "applying $(basename "$p")"
  python3 "$p" . || { log "FATAL: $(basename "$p") did not apply to $kver; the radeon source changed. Refresh the patch."; exit 1; }
done

# Out-of-tree tracepoint fix: radeon_trace.h has TRACE_INCLUDE_PATH ../../drivers/gpu/drm/radeon,
# which only resolves inside a full kernel tree. Point it at the module dir and add -I$(src).
sed -i 's|^#define TRACE_INCLUDE_PATH .*|#define TRACE_INCLUDE_PATH .|' ./drivers/gpu/drm/radeon/radeon_trace.h
grep -q 'radeon-lvds-ssfix: out-of-tree include' ./drivers/gpu/drm/radeon/Makefile || \
  printf '\n# radeon-lvds-ssfix: out-of-tree include path for the tracepoint header\nccflags-y += -I$(src)\n' >> ./drivers/gpu/drm/radeon/Makefile
log "radeon source prepared and patched for $kver"
