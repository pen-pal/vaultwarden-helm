#!/usr/bin/env bash
set -euo pipefail

if [[ $# -ne 2 ]]; then
  echo "Usage: $0 OUTPUT_DIRECTORY REPOSITORY_URL" >&2
  exit 2
fi

chart_root=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
output=$1
repository_url=${2%/}
mkdir -p "$output"
output=$(cd "$output" && pwd)
cd "$chart_root"

scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
tags=$(git tag --list 'chart-v*' --sort=version:refname)

if [[ -z "$tags" ]]; then
  echo "No chart-v<VERSION> tags found" >&2
  exit 1
fi

while IFS= read -r tag; do
  version=${tag#chart-v}
  mkdir "$scratch/$tag"
  git archive "$tag" | tar -x -C "$scratch/$tag"
  metadata=$(helm show chart "$scratch/$tag")
  chart_name=$(sed -n 's/^name: //p' <<< "$metadata")
  chart_version=$(sed -n 's/^version: //p' <<< "$metadata")
  app_version=$(sed -n 's/^appVersion: //p' <<< "$metadata" | tr -d '"')
  if [[ "$chart_version" != "$version" ]]; then
    echo "$tag: Chart.yaml version is $chart_version" >&2
    exit 1
  fi
  helm lint --strict "$scratch/$tag"
  helm package "$scratch/$tag" --destination "$output"
  latest_chart="$scratch/$tag"
done <<< "$tags"

helm repo index "$output" --url "$repository_url"
sed -e "s|__REPOSITORY_URL__|$repository_url|g" \
    -e "s|__CHART_NAME__|$chart_name|g" \
    -e "s|__CHART_VERSION__|$chart_version|g" \
    -e "s|__APP_VERSION__|$app_version|g" site/index.html > "$output/index.html"
cp site/site.css site/site.js site/chart-icon.png "$output/"
cp "$latest_chart/values.yaml" "$output/values.yaml"
cp -R "$latest_chart/examples" "$output/examples"
if [[ -f artifacthub-repo.yml ]]; then
  cp artifacthub-repo.yml "$output/artifacthub-repo.yml"
fi
