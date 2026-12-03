# Release and update process

1. Review the [upstream Vaultwarden release notes](https://github.com/dani-garcia/vaultwarden/releases), including security fixes and migration notes. The scheduled GitHub workflow checks stable releases daily and opens a tracking issue when a newer version is available.
2. Update `appVersion` and bump the chart version in `Chart.yaml`. Run the schema matrix, the live smoke test, and the migration/restore drill before tagging. For application updates, verify an upgrade with the persisted data from the prior release.
3. Push `chart-v<VERSION>` from a commit on the default branch. GitHub Pages publishes the versioned archive and keeps previous version tags in the index. Do not move published tags.
4. Verify with `helm repo update vaultwarden-chart` and `helm pull vaultwarden-chart/vaultwarden --version VERSION`.

Artifact Hub can index the HTTPS chart repository at `https://pen-pal.github.io/vault-warden-helm-chart/`. Add the repository as type Helm under the publisher account. To enable verified publisher status, place the assigned repository ID in `artifacthub-repo.yml` at the root of the repository and republish. [Artifact Hub publisher guide](https://artifacthub.io/docs/topics/repositories/)
