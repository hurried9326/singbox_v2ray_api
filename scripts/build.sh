#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: bash scripts/build.sh <version-without-v> <amd64|arm64> [dist-directory]" >&2
  exit 2
}

die() {
  echo "build: $*" >&2
  exit 1
}

[[ $# -ge 2 && $# -le 3 ]] || usage
version="$1"
arch="$2"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
repo_dir="$(cd -- "$script_dir/.." && pwd)"
upstream_dir="${UPSTREAM_SOURCE_DIR:-$repo_dir/sing-box}"
dist_dir="${3:-$repo_dir/dist}"

[[ "$version" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]] || die "version must be a stable X.Y.Z value without a v prefix"
[[ "$arch" == amd64 || "$arch" == arm64 ]] || die "unsupported architecture: $arch"
[[ -d "$upstream_dir" ]] || die "upstream source directory not found: $upstream_dir"

tags_file="$upstream_dir/release/DEFAULT_BUILD_TAGS"
ldflags_file="$upstream_dir/release/LDFLAGS"
[[ -s "$tags_file" ]] || die "missing upstream $tags_file"
[[ -s "$ldflags_file" ]] || die "missing upstream $ldflags_file"

build_tags="$(tr -d '[:space:]' < "$tags_file")"
release_ldflags="$(tr -d '\r\n' < "$ldflags_file")"
[[ -n "$build_tags" ]] || die "upstream default build tags are empty"
[[ -n "$release_ldflags" ]] || die "upstream release linker flags are empty"

has_tag() {
  [[ ",$1," == *",$2,"* ]]
}

append_tag() {
  if ! has_tag "$build_tags" "$1"; then
    build_tags="$build_tags,$1"
  fi
}

append_tag with_v2ray_api
cronet_commit=""
if has_tag "$build_tags" with_naive_outbound; then
  append_tag with_purego
  cronet_version_file="$upstream_dir/.github/CRONET_GO_VERSION"
  [[ -s "$cronet_version_file" ]] || die "upstream enables with_naive_outbound but has no .github/CRONET_GO_VERSION"
  cronet_commit="$(tr -d '[:space:]' < "$cronet_version_file")"
  [[ "$cronet_commit" =~ ^[[:xdigit:]]{40}$ ]] || die "invalid cronet-go commit in $cronet_version_file"
fi

tmp_dir="$(mktemp -d)"
trap 'rm -rf "$tmp_dir"' EXIT
binary="$tmp_dir/sing-box"

echo "Building sing-box $version for linux/$arch"
echo "Build tags: $build_tags"
echo "Using upstream release/LDFLAGS: $release_ldflags"
(
  cd "$upstream_dir"
  env GOOS=linux GOARCH="$arch" CGO_ENABLED=0 go build -v -trimpath \
    -o "$binary" \
    -tags "$build_tags" \
    -ldflags "-X 'github.com/sagernet/sing-box/constant.Version=$version' $release_ldflags -s -w -buildid=" \
    ./cmd/sing-box
)

stage_dir="$tmp_dir/package"
mkdir -p "$stage_dir" "$dist_dir"
install -m 0755 "$binary" "$stage_dir/sing-box"

if [[ -n "$cronet_commit" ]]; then
  cronet_repo="$tmp_dir/cronet-go"
  mkdir -p "$cronet_repo"
  git -C "$cronet_repo" init --quiet
  git -C "$cronet_repo" remote add origin https://github.com/SagerNet/cronet-go.git
  git -C "$cronet_repo" sparse-checkout set --no-cone "/lib/linux_$arch/libcronet.so"
  git -C "$cronet_repo" fetch --quiet --depth=1 --filter=blob:none origin "$cronet_commit"
  git -C "$cronet_repo" checkout --quiet --detach FETCH_HEAD
  cronet_library="$cronet_repo/lib/linux_$arch/libcronet.so"
  [[ -s "$cronet_library" ]] || die "upstream cronet-go commit $cronet_commit has no lib/linux_$arch/libcronet.so"
  install -m 0644 "$cronet_library" "$stage_dir/libcronet.so"
fi

(
  cd "$stage_dir"
  bash "$script_dir/validate.sh" "$stage_dir/sing-box" "$version" "$script_dir/v2ray-api-smoke.json"
)

archive_name="sing-box-$version-linux-$arch.tar.gz"
archive_path="$dist_dir/$archive_name"
if [[ -n "$cronet_commit" ]]; then
  tar -C "$stage_dir" -czf "$archive_path" sing-box libcronet.so
else
  tar -C "$stage_dir" -czf "$archive_path" sing-box
fi

(cd "$dist_dir" && sha256sum -- "$archive_name" > "$archive_name.sha256" && sha256sum --check "$archive_name.sha256")
echo "Created $archive_path"
