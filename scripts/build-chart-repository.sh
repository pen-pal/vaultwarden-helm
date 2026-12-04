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
cleanup() {
  if [[ -d "$scratch/gnupg" ]]; then
    gpgconf --homedir "$scratch/gnupg" --kill gpg-agent || true
  fi
  rm -rf "$scratch"
}
trap cleanup EXIT
export -n HELM_SIGNING_KEY

publish_signed_chart() {
  local tag=$1 chart=$2 archive=$3 fingerprint=$4 status
  local keyring="$scratch/pubring.gpg"
  local key_file="$chart_root/helm-signing-key.asc"

  gpg --batch --no-options --homedir "$scratch" --with-colons --show-keys "$key_file" |
    awk -F: -v expected="$fingerprint" '$1 == "fpr" && $10 == expected { found = 1 } END { exit !found }'
  gpg --batch --dearmor < "$key_file" > "$keyring"

  if [[ ! -f "$scratch/releases.json" ]]; then
    gh api --paginate --slurp 'repos/{owner}/{repo}/releases?per_page=100' > "$scratch/releases.json"
  fi
  status=$(ruby -rjson -e '
    release = JSON.parse(STDIN.read).flatten(1).find { |item| item.fetch("tag_name") == ARGV.first }
    puts release.fetch("draft") if release
  ' "$tag" < "$scratch/releases.json")
  if [[ "$status" == false ]]; then
    gh release download "$tag" --dir "$output" --pattern "$archive" --pattern "$archive.prov"
  else
    if [[ ! -f "$scratch/secring.gpg" ]]; then
      : "${HELM_SIGNING_KEY:?Configure the HELM_SIGNING_KEY Actions secret}"
      mkdir -m 700 "$scratch/gnupg"
      gpg --batch --homedir "$scratch/gnupg" --import <<< "$HELM_SIGNING_KEY"
      gpg --batch --homedir "$scratch/gnupg" --export-secret-keys "$fingerprint" > "$scratch/secring.gpg"
      unset HELM_SIGNING_KEY
    fi
    # Helm selects the signing key by user ID, so look it up from the fingerprint.
    key_name=$(gpg --batch --no-options --homedir "$scratch" --with-colons --show-keys "$key_file" |
      awk -F: -v expected="$fingerprint" '$1 == "pub" { match_key = 0 } $1 == "fpr" { match_key = ($10 == expected) } match_key && $1 == "uid" { print $10; exit }')
    helm package "$chart" --destination "$output" --sign \
      --key "${key_name:?No user ID for $fingerprint}" --keyring "$scratch/secring.gpg"
    helm verify --keyring "$keyring" "$output/$archive"

    if [[ "$status" == true ]]; then
      gh release upload "$tag" "$output/$archive" "$output/$archive.prov" --clobber
    else
      gh release create "$tag" "$output/$archive" "$output/$archive.prov" \
        --draft --verify-tag --title "Vaultwarden Helm chart ${tag#chart-v}" --generate-notes
    fi
    gh release edit "$tag" --draft=false
  fi

  helm verify --keyring "$keyring" "$output/$archive"
  cp "$key_file" "$output/"
}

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
  fingerprint=$(ruby -ryaml -e '
    annotations = YAML.safe_load(STDIN.read).fetch("annotations", {})
    if (sign_key = annotations["artifacthub.io/signKey"])
      fingerprint = YAML.safe_load(sign_key).fetch("fingerprint")
      abort "Invalid chart signing fingerprint" unless fingerprint.match?(/\A[0-9A-F]{40}\z/)
      puts fingerprint
    end
  ' <<< "$metadata")
  if [[ -n "$fingerprint" ]]; then
    publish_signed_chart "$tag" "$scratch/$tag" "$chart_name-$version.tgz" "$fingerprint"
  else
    helm package "$scratch/$tag" --destination "$output"
  fi
  latest_chart="$scratch/$tag"
done <<< "$tags"

helm repo index "$output" --url "$repository_url"
ruby scripts/render-docs.rb site "$latest_chart" "$output" "$repository_url" "$chart_name" "$chart_version" "$app_version"
cp site/site.css site/site.js site/chart-icon.png "$output/"
cp "$latest_chart/values.yaml" "$output/values.yaml"
cp -R "$latest_chart/examples" "$output/examples"
if [[ -f artifacthub-repo.yml ]]; then
  cp artifacthub-repo.yml "$output/artifacthub-repo.yml"
fi
