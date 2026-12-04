# Changelog

All notable changes to this chart are documented here. New entries are written by [Release Please](RELEASING.md) from [Conventional Commit](https://www.conventionalcommits.org/) titles.

## [0.2.5](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.2.4...chart-v0.2.5) (2026-12-04)

### Features

* Sign chart releases in GitHub Actions and publish Helm provenance (`.prov`) for `helm --verify`.

## [0.2.4](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.2.3...chart-v0.2.4) (2026-12-04)

### Documentation

* Publish runnable values examples, a searchable values reference and contributor documentation.

## [0.2.3](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.2.2...chart-v0.2.3) (2026-12-04)

### Documentation

* Add the chart icon and deployment architecture diagram.

## [0.2.2](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.2.1...chart-v0.2.2) (2026-12-04)

### Documentation

* Switch to the new Artifact Hub listing.

## [0.2.1](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.2.0...chart-v0.2.1) (2026-12-04)

### Documentation

* Update links for the renamed GitHub repository.

## [0.2.0](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.1.2...chart-v0.2.0) (2026-12-04)

### Features

* Rename the Helm package from `vaultwarden` to `vaultwarden-helm`. Kubernetes resource names and selectors are unchanged, so existing releases upgrade in place.

## [0.1.2](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.1.1...chart-v0.1.2) (2026-12-04)

### Documentation

* Improve the Artifact Hub configuration reference, add the Artifact Hub badge and verify the publisher.

## [0.1.1](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v0.1.0...chart-v0.1.1) (2026-12-04)

### Documentation

* Improve the installation guide and release site.

## [0.1.0](https://github.com/pen-pal/vaultwarden-helm/releases/tag/chart-v0.1.0) (2026-12-04)

### Features

* First release of the standalone Vaultwarden chart: one non-root replica, SQLite on a retained PVC, optional PostgreSQL or MySQL, Ingress or Gateway API routing, NetworkPolicy and a values schema.
