# obelisknet-lightpanda

The browser integration's HTTP service: Lightpanda sessions driven by step batches, for Obelisk
components that cannot speak CDP.

- `crates/policy`: what the service enforces: resolved settings, `allowed_host` entries, user
  agents and the `Obelisk-Int-Execution-Id` check. No runtime, so it builds for WASM.
- `crates/app-toml`: the app.toml browser table, resolved into settings. Hosts read app.toml
  through it; the service never does. A debug entry starts with the `public_env` variable declared
  as the `debug` server's `http-server-url`, which resolves to the host's debug port.
- `crates/service`: the session API, CDP over the browser's unix socket, request interception,
  session logs and denial system events.

The service never starts a browser itself. Each consumer implements `Launcher`, `Spawner` and
`Process`, and decides how the browser runs and what confines it.

The service uses the root execution ID from Obelisk's reserved header to scope session status,
steps, and logs, including retained logs after a session closes. A workflow can open a session
in one activity and use it in another. Callers from other roots can list open sessions and
delete them for cleanup.

## Browser diagnostics

Read `GET /v1/sessions/{id}/log` for timestamped page diagnostics, including events that
arrive between step batches. Pass `?after={seq}` to read entries after the last sequence number.

- `kind: "page_error"` carries the exception `message`, an `unhandled_rejection` boolean,
  and the source `url`, `line` and `column` when available. Line and column start at one.
- `kind: "console"` carries a `level` and a text `message` built from the console arguments.
  Sessions capture `warn` and `error` by default. Send `{"verbose_console":true}` when creating
  a session with `POST /v1/sessions` to include `info`, `log` and `debug`.

Page diagnostics can accompany a successful step. A directly thrown `evaluate` exception is
reported in that step's `results[].error`. Diagnostic messages are limited to 4096 bytes and
use the session's sensitive-fill redaction. Sessions retain the latest 100 console messages
and the latest 500 other entries. Both share the same sequence numbers and eviction count.

The flake pins the Lightpanda release as `packages.lightpanda`. Its dev shell sets `LIGHTPANDA`
for the ignored end-to-end test:

```sh
nix develop -c cargo test -- --include-ignored
```

`scripts/update-injected-script.sh [version]` vendors Playwright's injected script (Apache-2.0),
which locators and actionability checks run in each page.

## License

MIT, see [LICENSE](LICENSE). Lightpanda is AGPL-3.0 and runs as a separate process, never linked.
Playwright's injected script is Apache-2.0, with its license and notice in
`crates/service/src/injected/`.
