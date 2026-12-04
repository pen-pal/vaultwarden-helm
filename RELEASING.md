# Release and update process

1. Review the [upstream release notes](https://github.com/dani-garcia/vaultwarden/releases) for application updates. The scheduled workflow opens a tracking issue for a new stable release.
2. Bump `version` in `Chart.yaml` and update its Artifact Hub changelog. For an application update, also update `appVersion` and run the [migration drill](MIGRATING.md) with persisted data from the prior release.
3. Merge the change to `main`. GitHub Actions validates the chart, creates the `chart-v<VERSION>` tag, signs and verifies the archive, creates the GitHub release with the `.tgz` and `.tgz.prov` files, and deploys the Helm index and documentation to Pages. Future deploys reuse the verified release assets. Keep published versions and tags immutable.

The existing `vaultwarden-chart` registration automatically picks up versions from the Pages Helm index. Artifact Hub reads the signed chart’s fingerprint and key URL from `Chart.yaml` and detects the `.prov` file next to the archive. [Artifact Hub Helm annotations](https://artifacthub.io/docs/topics/annotations/helm/)

The signing workflow uses the repository’s `HELM_SIGNING_KEY` Actions secret. The public key is tracked in `helm-signing-key.asc` and published on the Helm repository. Consumers can use Helm’s `--verify` flag starting with version `0.2.5`. [Verification instructions](README.md#verify-chart-provenance)
