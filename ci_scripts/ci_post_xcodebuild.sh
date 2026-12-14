#!/bin/bash
set -euo pipefail

if [[ "${CI_XCODEBUILD_EXIT_CODE:-0}" != "0" ]]; then
  exit 0
fi

if [[ "${CI_XCODEBUILD_ACTION:-}" != "archive" ]]; then
  exit 0
fi

RAW_KEY="${AI_PROXY_APP_KEY_BYOKCHAT:-}"
TRIMMED_KEY="$(printf '%s' "$RAW_KEY" | /usr/bin/sed 's/^[[:space:]]*//;s/[[:space:]]*$//')"

if [[ -z "$TRIMMED_KEY" ]]; then
  echo "AI_PROXY_APP_KEY_BYOKCHAT was not set; skipping archive BYOKStarterAppKey verification."
  exit 0
fi

if [[ -z "${CI_ARCHIVE_PATH:-}" || ! -d "$CI_ARCHIVE_PATH/Products/Applications" ]]; then
  echo "error: expected archive Applications directory not found at '${CI_ARCHIVE_PATH:-}'" >&2
  exit 1
fi

APP_PATH="$(/usr/bin/find "$CI_ARCHIVE_PATH/Products/Applications" -maxdepth 1 -type d -name '*.app' -print -quit)"
if [[ -z "$APP_PATH" ]]; then
  echo "error: no .app bundle found inside $CI_ARCHIVE_PATH/Products/Applications" >&2
  exit 1
fi

if [[ -f "$APP_PATH/Contents/Info.plist" ]]; then
  APP_INFO_PLIST="$APP_PATH/Contents/Info.plist"
elif [[ -f "$APP_PATH/Info.plist" ]]; then
  APP_INFO_PLIST="$APP_PATH/Info.plist"
else
  echo "error: Info.plist not found inside archived app $APP_PATH" >&2
  exit 1
fi

PLIST_KEY="$(/usr/libexec/PlistBuddy -c 'Print :BYOKStarterAppKey' "$APP_INFO_PLIST" 2>/dev/null || true)"
if [[ -z "$PLIST_KEY" || "$PLIST_KEY" == *'$('* || ${#PLIST_KEY} -lt 16 ]]; then
  echo "error: BYOKStarterAppKey was not properly embedded in $APP_INFO_PLIST" >&2
  exit 1
fi

echo "Verified BYOKStarterAppKey is embedded in archived app Info.plist."
