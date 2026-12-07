# Finis sync

`openapi.yaml` is the contract between the Finis app, the future sync server and the Finis Focus
browser extension. **The server is not implemented yet.** It will be written in Go; the extension's
client (`extension/src/sync.js`) already speaks this contract and fails gracefully until it exists.

## Flow

```
 Finis app                       sync server                      extension
 ─────────                       ───────────                      ─────────
 POST /v1/devices/pair  ───────▶ create account + app device
                        ◀─────── app token + code "K7QM-4TZX"
 shows the code                                                   user types the code
                                 consume code, add device ◀────── POST /v1/devices/redeem
                                                         ───────▶ device token

 session starts:
 PUT /v1/focus/state    ───────▶ store, bump revision/ETag
   {active, endsAt, deepFocus}   wake long-polls ───────────────▶ GET /v1/focus/state?wait=25
                                                                  (If-None-Match) → 200, block sites
 session ends:
 PUT /v1/focus/state {active:false} ────────────────────────────▶ 200 → stop blocking

 lists edited anywhere:
 PUT /v1/deep-focus/websites (If-Match) ◀──────────────────────▶ GET (If-None-Match) / PUT (If-Match)
```

- The app owns sessions. The extension also offers local manual sessions; those are not reported
  to the server.
- `endsAt` is authoritative offline: clients stop blocking at `endsAt` even if they never hear
  that the session ended.
- `deepFocus` in the focus state is a snapshot of the filter for that session. When it is `null`,
  clients use their stored lists from `/v1/deep-focus/websites`.
- Website lists use optimistic concurrency. On `412` the extension adopts the server copy.
- On first pairing the extension pulls the account's lists rather than pushing its own.

## Building the server later

Small and boring is the goal: a single Go binary with `net/http`, one table per resource
(accounts, devices, pairing codes, focus state, websites) and an in-process broadcaster per account
to release long-polls. Store only token hashes. Rate limits, error codes and versioning rules are in
the `info.description` of `openapi.yaml`.
