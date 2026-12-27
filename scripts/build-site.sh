#!/usr/bin/env bash
# Rebuild the Tailwind stylesheet used by the GitHub Pages landing page.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
npm install --no-audit --no-fund
npm run build:css
npm run build:js
