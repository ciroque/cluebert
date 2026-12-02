# 12. Versioned releases from tags

Date: 2026-11-30

## Status

Accepted. Implemented in `.github/workflows/release.yml`, with
`ci.yml` and `build-image.yml`.

## Context

Every PR merged into main builds an image tagged `latest`, the run number
and the commit SHA, and it is deployed by digest (ADR 11). That works, but
nothing says which merges are meant to be deployed, a digest says nothing
about what changed, and finding the digest means opening a workflow run.

The app has a version, `0.1.0` in `mix.exs`, and so does the chart, in
`Chart.yaml`, but nothing keeps them in step or uses them.

A *CI* workflow now checks every PR and every push to main: the
`mix precommit` checks, the Helm chart, and an image build.

## Decision

**One version for the app and its chart.** `mix.exs` `version` and
`Chart.yaml` `version` and `appVersion` are always the same, in
[Semantic Versioning](https://semver.org) form. CI fails when they differ.
The chart only deploys this app, so a separate chart version would only
add a second number to keep track of.

**A release is a pushed tag `vX.Y.Z` on main.** To release:

1. In a PR, set the new version in `mix.exs` and both fields of
   `Chart.yaml`, and merge it. `mix cluebert.version patch` (or `minor`,
   `major`, or `X.Y.Z`) changes all three at once.
2. Tag the merge commit on main and push the tag:
   `git tag -a v1.2.3 -m "Cluebert 1.2.3" && git push origin v1.2.3`.

The *Release* workflow then:

1. checks that the tag is on main and matches the version in `mix.exs` and
   `Chart.yaml`;
2. runs the whole CI workflow;
3. builds and pushes the image, tagged `1.2.3`, `1.2` and the commit SHA;
4. creates a GitHub Release with notes generated from the merged PRs, the
   image digest, and the chart packaged with that digest already set, as
   `cluebert-1.2.3.tgz`.

Nothing is published unless steps 1 and 2 pass. A tag with a suffix, such
as `v1.2.3-rc.1`, makes a prerelease. It needs the same suffix in
`mix.exs` and `Chart.yaml`, and its image is tagged only `1.2.3-rc.1` and
the SHA.

**Merges still build `latest`.** The image built when a PR is merged is
unchanged, and a release never moves `latest`. Deploys are still by digest
(ADR 11), either from a release's chart package or with `--set
image.digest`.

## Consequences

- A release says what it contains (the generated notes) and how to deploy
  it (the chart package), without looking up a workflow run.
- Releasing takes a version-bump PR before the tag. Forgetting to bump
  fails the release before anything is published, with a message saying
  what to change.
- The release builds its own image instead of reusing the one built when
  the commit was merged. The two images come from the same commit but have
  different digests. The release's image is the one that passed CI in that
  release run.
- A release can't be redone under the same tag without deleting the GitHub
  Release and the tag first. Pushing the same tag again would also
  overwrite the image's `X.Y.Z` tag, though digests already deployed keep
  working.
- Rolling back is deploying an earlier release's chart package. As with any
  rollback, migrations are not undone (ADR 11).
