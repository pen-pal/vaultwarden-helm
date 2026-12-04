# Release and update process

1. Review the [upstream Vaultwarden release notes](https://github.com/dani-garcia/vaultwarden/releases), including security fixes and migration notes. The scheduled GitHub workflow checks stable releases daily and opens a tracking issue when a newer version is available.
2. Update `appVersion` and bump the chart version in `Chart.yaml`. Run the schema matrix, the live smoke test, and the migration/restore drill before tagging. For application updates, verify an upgrade with the persisted data from the prior release.
3. Push `chart-v<VERSION>` from a commit on the default branch. GitHub Pages publishes the versioned archive and keeps previous version tags in the index. Do not move published tags.
4. Verify with `helm repo update vaultwarden-chart` and `helm pull vaultwarden-chart/vaultwarden-helm --version VERSION`.

## List the chart on Artifact Hub

In the signed-in Artifact Hub control panel, open **Repositories** and edit the existing entry using these values.

| Field | Value |
| --- | --- |
| Owner | Your Artifact Hub account, or the organization that will maintain the chart |
| Kind | Helm |
| Name | `vault-warden-helm-chart` |
| Display name | `Vaultwarden Helm Chart` |
| URL | `https://pen-pal.github.io/vaultwarden-helm/` |

The `vaultwarden-helm` package is published under our registered `vault-warden-helm-chart` Artifact Hub repository. Point its URL at the public Helm repository root. Artifact Hub reads `index.yaml` and the chart archives from that URL. The repository name becomes part of the public package URL and is permanent after saving. Leave authentication fields empty.

For verified publisher status, copy the repository ID shown in the control panel and put it in `artifacthub-repo.yml` with the key `repositoryID`, then republish. Artifact Hub verifies the chart publisher on a subsequent indexing run. [Artifact Hub publisher guide](https://artifacthub.io/docs/topics/repositories/)
