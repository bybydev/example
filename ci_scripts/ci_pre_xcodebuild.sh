#!/bin/bash
set -euo pipefail

REPO_ROOT="${CI_PRIMARY_REPOSITORY_PATH:-$(cd "$(dirname "$0")/.." && pwd)}"

PLISTS=(
  "$REPO_ROOT/BYOKchat/Resources/Info.plist"
  "$REPO_ROOT/BYOKmac/Resources/Info.plist"
)

inject_plist_string() {
  local key="$1"
  local value="$2"
  local plist_path="$3"

  if [[ ! -f "$plist_path" ]]; then
    echo "error: expected Info.plist not found at $plist_path" >&2
    exit 1
  fi

  /usr/bin/plutil -replace "$key" -string "$value" "$plist_path"
}

RAW_KEY="${AI_PROXY_APP_KEY_BYOKCHAT:-}"
TRIMMED_KEY="$(printf '%s' "$RAW_KEY" | /usr/bin/sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"

if [[ -z "$TRIMMED_KEY" ]]; then
  echo "AI_PROXY_APP_KEY_BYOKCHAT is not set; Starter Preview will be disabled in this Xcode Cloud build."
  exit 0
fi

if (( ${#TRIMMED_KEY} < 16 )); then
  echo "error: AI_PROXY_APP_KEY_BYOKCHAT must be at least 16 characters (got ${#TRIMMED_KEY})." >&2
  exit 1
fi

for plist_path in "${PLISTS[@]}"; do
  inject_plist_string "BYOKStarterAppKey" "$TRIMMED_KEY" "$plist_path"

  if [[ -n "${BYOK_STARTER_PROXY_URL:-}" ]]; then
    inject_plist_string "BYOKStarterProxyBaseURL" "$BYOK_STARTER_PROXY_URL" "$plist_path"
  fi

  if [[ -n "${BYOK_STARTER_APP_ID:-}" ]]; then
    inject_plist_string "BYOKStarterAppID" "$BYOK_STARTER_APP_ID" "$plist_path"
  fi
done

echo "Injected BYOKStarterAppKey into iOS (BYOKchat) and macOS (BYOKmac) Info.plist files."
