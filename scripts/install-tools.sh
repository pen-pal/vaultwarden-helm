#!/usr/bin/env bash
# Install pinned, checksum-verified CI tools into $RUNNER_TEMP/bin and add it to PATH.
# Usage: scripts/install-tools.sh helm [kubeconform]
# Bump a version together with its SHA-256 from the upstream release checksums.
set -euo pipefail

HELM_VERSION=v4.3.2
HELM_SHA256=d1c0278d46beab79582d7e50f5b3dc206944ba8e577cde618513fd07daa53983
KUBECONFORM_VERSION=v0.8.0
KUBECONFORM_SHA256=9bc2bffbf71f261128533edaf912153948b7ff238f9a531ae6d34466ec287883

bin="${RUNNER_TEMP:?}/bin"
mkdir -p "$bin"

fetch() { # url sha256 member [strip-components]
  local archive="$RUNNER_TEMP/download.tar.gz"
  curl --fail --silent --show-error --location --output "$archive" "$1"
  echo "$2  $archive" | sha256sum --check --quiet
  tar -xzf "$archive" --directory "$bin" ${4:+--strip-components="$4"} "$3"
  rm "$archive"
}

for tool in "$@"; do
  case "$tool" in
    helm) fetch "https://get.helm.sh/helm-$HELM_VERSION-linux-amd64.tar.gz" "$HELM_SHA256" linux-amd64/helm 1 ;;
    kubeconform) fetch "https://github.com/yannh/kubeconform/releases/download/$KUBECONFORM_VERSION/kubeconform-linux-amd64.tar.gz" "$KUBECONFORM_SHA256" kubeconform ;;
    *) echo "Unknown tool: $tool" >&2; exit 2 ;;
  esac
done
echo "$bin" >> "${GITHUB_PATH:?}"
