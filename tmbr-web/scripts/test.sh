#!/bin/zsh
# Runs tmbr-web tests: `scripts/test.sh [swift test args]`, e.g. `scripts/test.sh --filter SessionTests`.
#
# Uses Xcode's toolchain when xcode-select points at the Command Line Tools: their swift-testing
# support is incomplete and VaporTesting fails with "plugin for module 'TestingMacros' not found".
# Permanent fix instead: `sudo xcode-select -s /Applications/Xcode.app`.
#
# Tests use TEST_DATABASE_NAME (default tmbr_test), never DATABASE_NAME.
# First time, or when the DB is in a bad state: scripts/test-database.sh reset
set -euo pipefail
cd "${0:A:h}/.."
if [[ "$(xcode-select -p)" == *CommandLineTools* && -d /Applications/Xcode.app ]]; then
  export DEVELOPER_DIR=/Applications/Xcode.app/Contents/Developer
fi
exec swift test "$@"
