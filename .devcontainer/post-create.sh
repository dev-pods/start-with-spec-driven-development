#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT_DIR"

PNPM_VERSION="$(node -e '
  const packageManager = require("./package.json").packageManager ?? "";
  const match = /^pnpm@(\d+\.\d+\.\d+)$/.exec(packageManager);
  if (!match) {
    console.error(`[post-create] Expected an exact pnpm version in packageManager, got: ${packageManager || "(missing)"}`);
    process.exit(1);
  }
  console.log(match[1]);
')"

CURRENT_PNPM_VERSION=""
if command -v pnpm >/dev/null 2>&1; then
  CURRENT_PNPM_VERSION="$(pnpm --version)"
fi

if [[ "$CURRENT_PNPM_VERSION" != "$PNPM_VERSION" ]]; then
  echo "[post-create] Installing the project-pinned pnpm version ($PNPM_VERSION)..."
  npm install --global "pnpm@${PNPM_VERSION}"
fi

if [[ "$(pnpm --version)" != "$PNPM_VERSION" ]]; then
  echo "[post-create] Error: expected pnpm $PNPM_VERSION from packageManager." >&2
  exit 1
fi

echo "[post-create] Using Node $(node --version) and pnpm $(pnpm --version)."
echo "[post-create] Installing project dependencies..."
pnpm install --frozen-lockfile

echo "[post-create] Installing Playwright browser (Chromium) and system dependencies..."
if ! pnpm exec playwright install --with-deps chromium; then
  echo "[post-create] Error: Playwright could not install Chromium or its system dependencies. Review the error above, then rebuild the Codespace after resolving the reported cause." >&2
  exit 1
fi

echo "[post-create] Verifying that Chromium launches..."
if ! node --input-type=module <<'NODE'
import { chromium } from "@playwright/test";

const browser = await chromium.launch();
try {
  const page = await browser.newPage();
  await page.setContent("<p>Chromium ready</p>");
  if ((await page.textContent("p")) !== "Chromium ready") {
    throw new Error("Chromium smoke test did not read the expected page content.");
  }
} finally {
  await browser.close();
}

console.log("[post-create] Chromium smoke test passed.");
NODE
then
  echo "[post-create] Error: Chromium was installed but failed its launch smoke test. Review the error above, then rebuild the Codespace after resolving the reported cause." >&2
  exit 1
fi

echo "[post-create] Setup complete."
