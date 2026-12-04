# Contributing

Thanks for helping improve the chart. Bug reports, documentation fixes, new examples and template changes are all welcome.

- **Questions and ideas:** open an [issue](https://github.com/pen-pal/vaultwarden-helm/issues/new/choose).
- **Bugs:** use the bug report template. Include the chart, Kubernetes and Helm versions, your storage and routing setup, the Helm or Kubernetes error, and a minimal redacted values file.
- **Security issues:** report privately through the [security policy](SECURITY.md), never in a public issue.
- **Vaultwarden application bugs** belong in the [upstream project](https://github.com/dani-garcia/vaultwarden).

By participating you agree to follow the [code of conduct](CODE_OF_CONDUCT.md).

## Pull requests

1. Fork the repository and create a branch from `main`.
2. Make the change and run the checks below.
3. Open a pull request with a [Conventional Commit](https://www.conventionalcommits.org/) title, such as `fix(helm): quote the ingress host` or `docs: explain SMTP ports`. The title becomes the changelog entry and decides the next version (see [RELEASING.md](RELEASING.md)). Do not edit `version` in `Chart.yaml` or `CHANGELOG.md`; the release pull request does that.

Keep sample configurations in `examples/` and describe their prerequisites in `site/examples.json`. The website renders the published examples directly from those files. Describe every value in `values.schema.json`; the README parameters tables, the website and Artifact Hub are generated from it. After changing `values.yaml` or the schema, run `ruby scripts/render-docs.rb --readme` (the pre-commit hook does this for you), or CI fails.

## Validate a change

From the repository root, run Helm lint and the render matrix. The matrix renders every file under `examples/` on several Kubernetes versions and checks the security and durability defaults.

```sh
helm lint --strict .
ruby tests/render.rb
ruby tests/render.rb --schemas   # also validates against Kubernetes schemas; needs kubeconform
```

For changes involving storage, upgrades or routing, reproduce the case on a disposable cluster. `tests/smoke.sh` checks persistence and recovery, and the [migration guide](MIGRATING.md) describes the migration drill.

## Local checks

The same scanners run in CI on every pull request, so installing the hooks only gives you faster feedback.

```sh
brew install pre-commit gitleaks actionlint helm
pre-commit install
pre-commit run --all-files
```

| Check | Runs | CI workflow |
| --- | --- | --- |
| gitleaks (secrets in changes, commit messages and history) | commit, push | `security` |
| TruffleHog (verified live credentials) | commit | — |
| zizmor and actionlint (workflow security and syntax) | commit, when workflows change | `security` |
| Trivy (chart misconfiguration, defaults and every example) | — | `security` |
| shellcheck, YAML, JSON and file hygiene | commit | — |
| `helm lint`, render matrix, kubeconform | commit (lint only) | `validate` |

If a scanner reports a false positive, add a narrow allowlist entry with a reason: `.gitleaks.toml` (scoped to a rule and a path) or `.trivyignore`.
