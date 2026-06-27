#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

[ "$(uname)" = "Darwin" ] || {
  echo "limit_hacks currently installs launchd agents on macOS only."
  echo "On other systems, run window-keeper/keeper.sh and limit-queue/watch.sh from your scheduler."
  exit 1
}

"$DIR/window-keeper/install.sh"
"$DIR/limit-queue/install.sh"

cat <<EOF

Installed limit_hacks.

Try:
  lq status

If your shell cannot find lq, add this to your shell profile:
  export PATH="\$HOME/.local/bin:\$PATH"
EOF
