# Security policy

## Supported versions

Only the latest chart release receives fixes. Upgrade to it before reporting, and pin the chart version you deploy.

## Report a vulnerability

Report chart vulnerabilities through [private vulnerability reporting](https://github.com/pen-pal/vaultwarden-helm/security/advisories/new). Include the chart version, the affected values or template, and how to reproduce the issue. Do not attach production vault data, database dumps or unredacted Secrets. Fixes are published as a new chart release and a GitHub security advisory.

Vaultwarden application vulnerabilities belong with the [upstream project](https://github.com/dani-garcia/vaultwarden/security/policy). Keep the image and chart current, read the upstream advisories, and test your backups and restores.

## Verify what you install

- Chart archives from `0.2.5` onward carry Helm provenance signed with key `66BED9DF572E76706486A8A5DAD434CE34F00733`. [Verification steps](README.md#verify-a-release)
- Charts pushed to `ghcr.io/pen-pal/charts/vaultwarden-helm` are signed with keyless cosign from this repository's release workflow.
- CI scans every change for leaked secrets (gitleaks), unsafe workflows (zizmor) and chart misconfiguration (Trivy). Actions are pinned to commit SHAs and scanner images to digests.
