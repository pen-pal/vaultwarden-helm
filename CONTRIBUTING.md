# Contributing

Open a GitHub issue for chart and Kubernetes problems. Include the chart version, Kubernetes and Helm versions, which storage and routing integrations you use, and the error from Helm or Kubernetes. Share a minimal redacted values file. Report security issues privately using the [security policy](SECURITY.md).

## Validate a change

From the repository root, run Helm lint and the render matrix. The matrix includes every file under `examples/`.

```sh
helm lint --strict .
ruby tests/render.rb
ruby tests/render.rb --schemas
```

The schema option requires kubeconform. For behavior changes involving storage, upgrades, or routing, reproduce the case on an isolated cluster. The [migration guide](MIGRATING.md) describes the existing migration drill, and `tests/smoke.sh` checks persistence and recovery on a disposable cluster.

Keep sample configurations in `examples/` and describe prerequisites in `site/examples.json`. The website renders the published examples directly from those YAML files. Describe values in `values.schema.json` so Artifact Hub and the website can use the same reference. See the [release process](RELEASING.md) for publishing.
