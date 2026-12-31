#!/bin/zsh
# Browser tests (Tests/E2E) in Google Chrome: `scripts/e2e.sh [playwright test args]`.
#
# EndToEndTests starts the server on the test database, signs in an author and runs Playwright.
set -euo pipefail
cd "${0:A:h}/.."
[[ -d node_modules/@playwright/test ]] || npm install --no-package-lock
E2E_ARGUMENTS="$*" E2E=1 exec scripts/test.sh --filter EndToEndTests
