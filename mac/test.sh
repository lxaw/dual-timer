#!/bin/bash
set -euo pipefail
SOURCE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
cd "$SOURCE_DIR"
/System/Library/Frameworks/JavaScriptCore.framework/Versions/A/Helpers/jsc tests/timer-tests.js
