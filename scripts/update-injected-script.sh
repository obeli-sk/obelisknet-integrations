#!/usr/bin/env bash
# Vendors Playwright's injected script (Apache-2.0), which the browser service installs in
# each page for locators and actionability checks.
set -euo pipefail
cd "$(dirname "$0")/.."

version=${1:-$(cat crates/browser/service/src/injected/VERSION)}
out=crates/browser/service/src/injected
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

curl -fsSL "https://registry.npmjs.org/playwright-core/-/playwright-core-$version.tgz" | tar -xz -C "$work"
# The bundle assigns the generated source as one string literal.
node -e '
const fs = require("fs");
const bundle = fs.readFileSync(process.argv[1], "utf8");
const start = bundle.indexOf("// packages/playwright-core/src/generated/injectedScriptSource.ts");
const match = /source\d* = (\x27(?:[^\x27\\]|\\.)*\x27);/.exec(bundle.slice(start));
if (start < 0 || !match) throw new Error("Injected script source not found");
process.stdout.write(eval(match[1]));
' "$work/package/lib/coreBundle.js" > "$out/injectedScriptSource.js"
cp "$work/package/LICENSE" "$work/package/NOTICE" "$out/"
echo "$version" > "$out/VERSION"
