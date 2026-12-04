## What and why

<!-- What does this change, and what problem does it solve? Link the issue if there is one. -->

## Checklist

- [ ] The pull request title is a [Conventional Commit](https://www.conventionalcommits.org/), such as `fix(helm): ...` or `docs: ...`
- [ ] `helm lint --strict .` and `ruby tests/render.rb --schemas` pass
- [ ] New or changed values are described in `values.schema.json`
- [ ] Storage, upgrade or routing changes were tested on a disposable cluster
