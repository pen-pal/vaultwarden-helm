# Release and update process

Releases are automated with [Release Please](https://github.com/googleapis/release-please) and [Conventional Commits](https://www.conventionalcommits.org/).

1. Merge pull requests to `main` with Conventional Commit titles. `fix:` and `docs:` bump the patch version, `feat:` bumps the minor version, and `!` or `BREAKING CHANGE:` bumps the major version. The first release is `1.0.0`. `ci:`, `chore:`, `test:` and `refactor:` do not release.
2. Release Please keeps one release pull request open. It bumps `version` in `Chart.yaml` and adds the next section to `CHANGELOG.md`. Before merging it, update the `artifacthub.io/changes` annotation in `Chart.yaml` on the release branch so Artifact Hub shows the same changes.
3. Merge the release pull request. GitHub Actions then:
   - tags the merge commit `chart-v<VERSION>` and creates a draft GitHub release from the changelog;
   - lints and tests the chart, signs it with the `HELM_SIGNING_KEY` Actions secret, verifies the signature, attaches the `.tgz` and `.tgz.prov` files and publishes the release;
   - deploys the Helm repository index and documentation site to GitHub Pages;
   - pushes the signed chart to `oci://ghcr.io/pen-pal/charts/vaultwarden-helm` and signs it with keyless cosign.

Later deploys reuse the verified release assets. Keep published versions and tags immutable.

## Vaultwarden updates

The scheduled `Track Vaultwarden releases` workflow opens an issue for each new stable upstream release. Review the [upstream release notes](https://github.com/dani-garcia/vaultwarden/releases), update `appVersion` and the matching `artifacthub.io/images` entry in `Chart.yaml` (the render test checks they agree) in a `feat:` or `fix:` pull request, and run the [migration drill](MIGRATING.md) with persisted data from the prior release before merging.

## Repository settings

- `HELM_SIGNING_KEY` (secret): the armored private key for fingerprint `BB3DACD8392CCF518243C1D00418024E75ABC2FC`. Its public key is tracked in `helm-signing-key.asc` and published on the Helm repository. When the key is rotated, keep the retired public key in that file and never remove a retired public key while releases it signed are published: the publish workflow verifies every release against this file.
- `RELEASE_APP_CLIENT_ID` (variable) and `RELEASE_APP_PRIVATE_KEY` (secret), optional: a GitHub App that opens release pull requests. Pull requests opened with the default `GITHUB_TOKEN` do not trigger CI, so without the App the release pull request has no status checks.
- After the first OCI publish, set the `vaultwarden-helm` GHCR package visibility to public.

## Pinned CI dependencies

Actions are pinned to commit SHAs and container images to digests. Dependabot proposes action updates. To re-pin by hand after editing a workflow, run `scripts/pin-ci.sh`. Helm and kubeconform versions and their SHA-256 checksums live in `scripts/install-tools.sh`.

The existing `vaultwarden-chart` Artifact Hub registration picks up versions from the Pages Helm index. Artifact Hub reads the signing key fingerprint and URL from `Chart.yaml` and detects the `.prov` file next to each archive. [Artifact Hub Helm annotations](https://artifacthub.io/docs/topics/annotations/helm/)
