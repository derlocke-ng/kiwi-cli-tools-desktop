# Changelog

Releases before 1.2.2 are described by their commits.

## 1.2.3 — unreleased

- **Pictures** in Kiwi Apps, on the app's page.

## 1.2.2 — 2026-12-22

- **pweb** answers several clients at once. One that connected and said
  nothing stopped it for everybody. The certificate is made again when it has
  expired, and its key is private from the first moment.
- **torlink:** `revoke` takes only a peer's name. `revoke ../auth` deleted the
  keys of every saved peer.
- Releases are signed. kiwi checks every later release against the same key.
