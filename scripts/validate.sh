#!/usr/bin/env bash
set -euo pipefail

usage() {
  echo "Usage: bash scripts/validate.sh <binary> <version-without-v> [smoke-config]" >&2
  exit 2
}

die() {
  echo "validate: $*" >&2
  exit 1
}

[[ $# -ge 2 && $# -le 3 ]] || usage
binary="$1"
version="$2"
script_dir="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
config="${3:-$script_dir/v2ray-api-smoke.json}"

[[ -x "$binary" ]] || die "binary is missing or not executable: $binary"
[[ -s "$config" ]] || die "smoke configuration is missing: $config"

build_info="$(go version -m "$binary")" || die "could not read Go build information"
tag_list="$(awk '$1 == "build" && $2 ~ /^-tags=/ { sub(/^-tags=/, "", $2); print $2; exit }' <<<"$build_info")"
[[ -n "$tag_list" ]] || die "Go build metadata does not contain build tags"
if [[ ",$tag_list," != *",with_v2ray_api,"* ]]; then
  die "binary does not contain the with_v2ray_api build tag (found: $tag_list)"
fi
echo "Verified build tag with_v2ray_api ($tag_list)"

version_output="$("$binary" version)" || die "could not run sing-box version"
grep -F "sing-box version $version" <<<"$version_output" >/dev/null \
  || die "binary version does not match expected $version"
echo "Verified sing-box version $version"

"$binary" check -c "$config"
echo "V2Ray API smoke configuration accepted"
