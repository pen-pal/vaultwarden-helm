# Changelog

## [1.2.1](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v1.2.0...chart-v1.2.1) (2026-12-06)


### Documentation

* bring the migration guide and feature lists up to date ([#20](https://github.com/pen-pal/vaultwarden-helm/issues/20)) ([f0ed384](https://github.com/pen-pal/vaultwarden-helm/commit/f0ed384207d42dca9cdbb734bc4cc2becc1be499))

## [1.2.0](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v1.1.0...chart-v1.2.0) (2026-12-05)


### Features

* **helm:** add initContainers with a Litestream backup example ([#17](https://github.com/pen-pal/vaultwarden-helm/issues/17)) ([52601e7](https://github.com/pen-pal/vaultwarden-helm/commit/52601e7250fa6662e02efb605ef1c1e24659e333))


### Documentation

* **readme:** show network flows, ports and policy settings in the architecture diagram ([#19](https://github.com/pen-pal/vaultwarden-helm/issues/19)) ([1c82323](https://github.com/pen-pal/vaultwarden-helm/commit/1c82323fa67ade352b11d970b14c6ed27a47929a))

## [1.1.0](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v1.0.1...chart-v1.1.0) (2026-12-05)


### Features

* **networkpolicy:** add ingress and egress presets ([#12](https://github.com/pen-pal/vaultwarden-helm/issues/12)) ([adf3511](https://github.com/pen-pal/vaultwarden-helm/commit/adf3511fe78d4a8f871402fb9a395148feb1e321))


### Documentation

* **cloudnativepg:** add a CloudNativePG guide and example ([#13](https://github.com/pen-pal/vaultwarden-helm/issues/13)) ([f31f745](https://github.com/pen-pal/vaultwarden-helm/commit/f31f745f43c34ab4274a001815e536ddea94730f))
* **databases:** cover every supported backend in a database guide ([#16](https://github.com/pen-pal/vaultwarden-helm/issues/16)) ([cfb93bf](https://github.com/pen-pal/vaultwarden-helm/commit/cfb93bf4348847d6575937752fcaf7953b4fc763))

## [1.0.1](https://github.com/pen-pal/vaultwarden-helm/compare/chart-v1.0.0...chart-v1.0.1) (2026-12-05)


### Bug Fixes

* **image:** default to the Alpine Vaultwarden image ([#10](https://github.com/pen-pal/vaultwarden-helm/issues/10)) ([c529081](https://github.com/pen-pal/vaultwarden-helm/commit/c529081de0c7341914058a26bacf7c9a3aa0039d))

## 1.0.0 (2026-12-04)


### ⚠ BREAKING CHANGES

* **helm:** The 0.x releases were removed. Install or upgrade to 1.0.0 or later; resource names and selectors are unchanged.

### Features

* **helm:** release standalone Vaultwarden chart ([978841c](https://github.com/pen-pal/vaultwarden-helm/commit/978841c1040b3dea07ab8186548b26197133388d))
* **helm:** rename package to vaultwarden-helm ([885af21](https://github.com/pen-pal/vaultwarden-helm/commit/885af211f00e46d4dc903c252ce3e39147542cfd))
* **helm:** restart 1.0.0 under the replacement signing fingerprint ([#7](https://github.com/pen-pal/vaultwarden-helm/issues/7)) ([a1f1cf8](https://github.com/pen-pal/vaultwarden-helm/commit/a1f1cf8c0238ed6f858baf9b5c99bed6803726c3))
* **helm:** restart releases at 1.0.0 with a new signing key ([03b1eb8](https://github.com/pen-pal/vaultwarden-helm/commit/03b1eb8672331268de6e2d6a96011778c406b901))


### Documentation

* add changelog, code of conduct and contribution templates ([1c98fa3](https://github.com/pen-pal/vaultwarden-helm/commit/1c98fa363b9e709992ae0ca328b2a758e8b4ac5d))
* generate the README parameters reference from the values schema ([12cae41](https://github.com/pen-pal/vaultwarden-helm/commit/12cae413435943708d766a40d4969f1534074edd))
* **helm:** add Artifact Hub badge ([35ee2a8](https://github.com/pen-pal/vaultwarden-helm/commit/35ee2a87f69b3521c8c3b73381535a0cfaa9347d))
* **helm:** add chart icon and deployment architecture ([3b35183](https://github.com/pen-pal/vaultwarden-helm/commit/3b35183d2d14160abb05ab464295e969b23b728b))
* **helm:** improve Artifact Hub configuration reference ([56198fc](https://github.com/pen-pal/vaultwarden-helm/commit/56198fc7a4f9ed7628091190a0e4bde405156035))
* **helm:** improve installation guide and release site ([cdcb4d0](https://github.com/pen-pal/vaultwarden-helm/commit/cdcb4d08e06b75a19fc0d4d384b5d60f9f92b433))
* **helm:** publish runnable values examples and configuration reference ([b1de91a](https://github.com/pen-pal/vaultwarden-helm/commit/b1de91a93d647c602ed94f3687afdd4964b180db))
* **helm:** switch to the new Artifact Hub listing ([5355baa](https://github.com/pen-pal/vaultwarden-helm/commit/5355baa6bd062d2bed3d1b3ef5b63c06d54a210a))
* **helm:** update links for renamed GitHub repository ([2140101](https://github.com/pen-pal/vaultwarden-helm/commit/21401013dabf94dad8363a6cc68378c793791aa4))
* restructure the README around features and quick start ([ab22a1d](https://github.com/pen-pal/vaultwarden-helm/commit/ab22a1db99c0cb80cf99966c62dbc9fd29b22174))
* **site:** add features, OCI install, verification and community links ([e5f2423](https://github.com/pen-pal/vaultwarden-helm/commit/e5f2423b1c27f345af31718b92f21b43098809f4))
* **site:** add Secret keys and upgrade, uninstall and migration sections ([428d3e8](https://github.com/pen-pal/vaultwarden-helm/commit/428d3e8183d193c8324939bd823a9963d98e833f))

## Changelog

All notable changes to this chart are documented here. New entries are written by [Release Please](RELEASING.md) from [Conventional Commit](https://www.conventionalcommits.org/) titles.
