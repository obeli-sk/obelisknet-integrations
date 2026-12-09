# obelisknet-integrations

The HTTP services behind ObeliskNet integrations, shared by the cloud (`obelisknet`) and the local
emulator (`obelisknet-local`). Both vendor `crates/`, so one pin covers every service and the
Lightpanda binary.

Each integration has a `policy` crate with no runtime, so Obelisk activities and workflows can build
it for WASM, and a `service` crate. Crate names keep their integration prefix.

## LLM

- `crates/llm/policy`: what the LLM integration forwards: the request fields each API allows, the
  API rules that add `obelisk_apis` to the model list (with the cloud's defaults) and the `default`
  model. The cloud's gateway and `obelisknet-local` both forward through it.

## Browser

The browser integration's HTTP service: Lightpanda sessions driven by step batches, for Obelisk
components that cannot speak CDP.

- `crates/browser/policy`: what the service enforces: resolved settings, `allowed_host` entries, user
  agents and the `Obelisk-Int-Execution-Id` check. No runtime, so it builds for WASM.
- `crates/browser/app-toml`: the app.toml browser table, resolved into settings. Hosts read app.toml
  through it; the service never does. A debug entry starts with the `public_env` variable declared
  as the `debug` server's `http-server-url`, which resolves to the host's debug port.
- `crates/browser/service`: the session API, CDP over the browser's unix socket, request interception,
  session logs and denial system events.

The service never starts a browser itself. Each consumer implements `Launcher`, `Spawner` and
`Process`, and decides how the browser runs and what confines it.

The service uses the root execution ID from Obelisk's reserved header to scope session status,
steps, and logs, including retained logs after a session closes. A workflow can open a session
in one activity and use it in another. Callers from other roots can list open sessions and
delete them for cleanup.

### Diagnostics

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

The flake pins the Lightpanda release as `packages.lightpanda`, for x86_64 and aarch64 Linux and
aarch64 macOS. Its dev shell sets `LIGHTPANDA` for the ignored end-to-end test:

```sh
nix develop -c cargo test -p obelisknet-lightpanda -- --include-ignored
```

`scripts/update-injected-script.sh [version]` vendors Playwright's injected script (Apache-2.0),
which locators and actionability checks run in each page.

## SQL

The SQL integration's HTTP service: one SQLite file served over Hrana with JSON, the protocol
libSQL clients speak over HTTP. `@libsql/client` uses v2 (`POST /v2/pipeline`). The Rust `libsql`
crate uses v3 (`POST /v3/pipeline`, and `POST /v3/cursor` for rows).

- `crates/sql/policy`: the app.toml `type = "sql"` settings, migration file names, checksums and
  the prefix rule for applied migrations. No runtime, so it builds for WASM.
- `crates/sql/service`: the Hrana server, the migration runner and the Studio at `/studio/`.

### Protocol

- Batons are refused: every pipeline runs in its own stream. Use `batch` with conditions for
  transactions. A pipeline that leaves a transaction open is rolled back and answered with 400.
- `store_sql` and `close_sql` work within one pipeline. `describe` prepares without running.
- A cursor runs its batch to completion before answering, then writes the entries as
  newline-delimited JSON. Protobuf (`/v3-protobuf`) and WebSockets are not served.
- Blob base64 may omit padding; responses pad it.
- Statements that only read run on `query_only` reader connections. Writes share one writer
  connection, and a write is answered after `Syncer::sync` returns. Concurrent writes share a sync.
- Each statement has a deadline (5 s by default, `SQLITE_INTERRUPT`). `max_page_count` caps the
  file size (`SQLITE_FULL`). Requests are capped at 4 MiB and responses at 16 MiB.
- The authorizer refuses `ATTACH`, `VACUUM`, pragmas outside an allowlist, and changes to
  `refinery_schema_history`.
- A trusted proxy sets `obelisknet-sql-access: read` for read-only callers. Their writes fail with
  `SQLITE_READONLY`. Responses echo the granted access.

### Migrations

Files named `V{version}__{name}.sql` are applied in order inside one transaction and recorded in
`refinery_schema_history` with refinery's checksum. A database may have applied newer versions
than the configuration knows, so a previous deployment still starts. An applied migration whose
content changed, or a gap among the known versions, is an error.

### Development

```sh
nix develop -c cargo test --workspace
nix develop -c cargo run --example serve -- /tmp/app.sqlite 9298
cd tests/sql/libsql-client && npm install && SQL_URL=http://127.0.0.1:9298 node --test
cd tests/sql/libsql-rust && SQL_URL=http://127.0.0.1:9298 nix develop -c cargo run
```

## License

MIT, see [LICENSE](LICENSE). Lightpanda is AGPL-3.0 and runs as a separate process, never linked.
Playwright's injected script is Apache-2.0, with its license and notice in
`crates/browser/service/src/injected/`.
