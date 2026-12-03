# 15. Wrong passwords are limited for everyone at once

Date: 2026-12-02

## Status

Accepted. Amends ADR 13. Implemented in `CluebertWeb.HostAuth` and
`CluebertWeb.HostAuth.Throttle`.

## Context

ADR 13 protects the host's pages with one shared password over HTTP basic
auth, and noted that nothing limits how fast someone can guess it. The app
is on the internet, so anyone can try.

The usual answer is to limit attempts per client address. Cluebert can't:
the cluster's load balancer (Traefik's Service, `externalTrafficPolicy:
Cluster`) replaces the client's address with a cluster-internal one before
the request reaches Traefik. Traefik's access log shows every request to
Cluebert coming from the same address, and the `X-Forwarded-For` it adds
is that same address. A per-address limit would be one limit for everyone,
and a stranger could use it to lock the hosts out.

Preserving client addresses means changing the cluster's load balancer
(`externalTrafficPolicy: Local`, or the PROXY protocol between it and
Traefik). That affects every app on the cluster and is outside this repo.

## Decision

**One limit, shared by everyone, that never interrupts someone already
signed in.**

- After 10 wrong passwords within a calendar minute, from anyone, the host's
  pages answer `429 Too Many Requests`, with `Retry-After`, without checking
  any password, until the minute ends. The right password is refused too:
  otherwise the limit would only slow guessing down, not stop it.
- A request with no credentials, which is how every browser starts, isn't a
  wrong password and isn't counted.
- A browser whose session shows it signed in with the current credentials
  isn't asked again. The plug and the `on_mount` check both accept the
  session, so hosts mid-game, or editing boards, are never affected by the
  limit.
- The counts are in memory, in one ETS table. The app is one pod (ADR 11),
  so it sees every attempt; a restart forgets them, which is harmless.

## Consequences

- Guessing is limited to 10 passwords a minute, about 14,000 a day. A
  password from `openssl rand -base64 18` can't be guessed at that rate; a
  four-word passphrase from a small list would last decades, and a fifth
  word makes it much longer.
- Someone who keeps guessing can stop **new** sign-ins for as long as they
  keep at it. Hosts already signed in carry on. If that becomes a problem,
  the fix is to preserve client addresses at the load balancer and limit
  per address instead.
- A host who mistypes the password 10 times in a minute waits until the
  minute ends.
- Changing the password still signs everyone out (ADR 13): sessions hold a
  fingerprint of the old credentials, which no longer matches.
