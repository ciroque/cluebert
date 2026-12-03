# 13. A shared password for the host's pages

Date: 2026-12-01

## Status

Accepted. Amends ADR 10. Amended by ADR 15 (limiting wrong passwords).
Implemented in `CluebertWeb.HostAuth` and the router.

## Context

ADR 10 left Cluebert open to anyone who can reach it, and named when to
revisit that. The app is now on the internet at `cluebert.stochastica.xyz`
and will be used by more than one host, so strangers and crawlers can reach
every page.

What an open app exposes today:

- `/boards` and below: anyone can change or delete any board.
- `/` and the host screen: anyone can start a game on any board, and the
  host screen shows every clue's **response**. Protecting `/boards` alone
  would still let anyone read the answers.

Accounts (`phx.gen.auth` with scopes) would give each person their own
boards. They also need an email provider, sign-in pages, a users table and
decisions about who may sign up. None of that is needed yet: the hosts
trust each other with the boards.

## Decision

**One shared username and password protects every page a host uses**:
`/` (New game), `/boards` and below, and `/games/:id/host`. Everything else
stays open: the player screen `/games/:id`, so a TV needs no password, the
manual `/manual`, and `/health`.

- `CluebertWeb.HostAuth` is a plug that asks for the credentials with HTTP
  basic auth (`Plug.BasicAuth`), and compares them in constant time.
- The host's pages are their own `live_session`, with
  `HostAuth`'s `on_mount` check. LiveView navigates within a
  `live_session` over the websocket, without new HTTP requests, so the
  check matters. Between `live_session`s, navigation is a full page load
  that goes through the plug.
- The session stores an HMAC of the credentials, keyed with the secret key
  base. Changing the password makes browsers that knew the old one ask
  again.
- Production reads `HOST_AUTH_USERNAME` and `HOST_AUTH_PASSWORD`, and won't
  start without them or with a password shorter than 12 characters. The
  Helm chart takes them as `app.hostAuth.username` (default `host`) and
  `app.hostAuth.password` (required) and puts them in its Secret.

There are still no accounts, and nothing about people is stored (ADR 10).

## Consequences

- Strangers can no longer read responses, start games, or change boards.
- Hosts enter the password once per browser session. Basic auth has no
  sign-out: the browser forgets it when it is closed.
- Everyone with the password shares one board library and can change or
  delete any board. Soft deletes (ADR 14) make deletions recoverable.
- Anyone with the password and a game's host address can judge that game.
- Changing the password is a `helm upgrade`, and everyone needs the new one.
  There is no way to remove one person's access alone.
- Basic auth has no rate limiting of its own. ADR 15 adds a limit. The
  password must still be long and random, which the 12-character minimum
  encourages but can't guarantee.
- Moving to accounts later keeps the `live_session` split: its `on_mount`
  check becomes "signed in", and the test helper that adds credentials
  becomes one that signs in. The plug, two environment variables and two
  chart values go away.
