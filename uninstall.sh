#!/bin/bash
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

"$DIR/limit-queue/uninstall.sh"
"$DIR/window-keeper/uninstall.sh"

echo "Removed limit_hacks LaunchAgents. Runtime state and logs were kept."
