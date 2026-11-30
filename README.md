# Cluebert

To start your Phoenix server:

* Run `mix setup` to install and setup dependencies
* Start Phoenix endpoint with `mix phx.server` or inside IEx with `iex -S mix phx.server`

Now you can visit [`localhost:4000`](http://localhost:4000) from your browser.

## Continuous integration

The *CI* workflow runs on every pull request and every push to main. It
runs the same checks as `mix precommit` against Postgres, checks for
retired Hex packages, lints and renders the Helm chart, and builds the
release image without pushing it. It reads the Elixir and OTP versions from
the `Dockerfile`, so changing them there changes them for CI too.

## Releasing

App and chart share one version, in `mix.exs` and `Chart.yaml` (ADR 12).
To release, bump it in a PR and merge it, then tag main and push the tag:

```bash
git switch main && git pull
git tag -a v1.2.3 -m "Cluebert 1.2.3"
git push origin v1.2.3
```

The *Release* workflow checks that the tag matches the version, runs CI,
pushes the image tagged `1.2.3`, and creates a GitHub Release with notes,
the image digest and the chart packaged with that digest.

## Deploying

Cluebert runs as a single pod in Kubernetes, from the Helm chart in
[`charts/cluebert`](charts/cluebert/README.md); see ADR 11. The image is
built from the `Dockerfile` by the *Build image* workflow when a PR is
merged into main, and for each release.

## Learn more

* Official website: https://www.phoenixframework.org/
* Guides: https://phoenix.hexdocs.pm/overview.html
* Docs: https://phoenix.hexdocs.pm
* Forum: https://elixirforum.com/c/phoenix-forum
* Source: https://github.com/phoenixframework/phoenix
