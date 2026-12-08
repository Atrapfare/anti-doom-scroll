#!/usr/bin/env bash
# Reicht xcodebuild-Ausgabe 1:1 durch. Läuft das Script in GitHub Actions,
# werden Compiler- und Testfehler zusätzlich als "::error"-Annotationen
# ausgegeben, damit sie direkt im Actions-UI (und per API) sichtbar sind.
# Benutzung:  xcodebuild ... 2>&1 | scripts/xcode-annotate.sh
set -uo pipefail

if [[ "${GITHUB_ACTIONS:-}" != "true" ]]; then
  exec cat
fi

re_col='^(/[^:]+):([0-9]+):([0-9]+): error: (.*)$'
re_line='^(/[^:]+):([0-9]+): error: (.*)$'

while IFS= read -r line; do
  printf '%s\n' "$line"
  if [[ "$line" =~ $re_col ]]; then
    file="${BASH_REMATCH[1]#"$PWD/"}"
    printf '::error file=%s,line=%s,col=%s::%s\n' "$file" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}" "${BASH_REMATCH[4]}"
  elif [[ "$line" =~ $re_line ]]; then
    file="${BASH_REMATCH[1]#"$PWD/"}"
    printf '::error file=%s,line=%s::%s\n' "$file" "${BASH_REMATCH[2]}" "${BASH_REMATCH[3]}"
  elif [[ "$line" == *"** BUILD FAILED **"* || "$line" == *"** TEST FAILED **"* || "$line" == *"** ARCHIVE FAILED **"* ]]; then
    printf '::error::%s\n' "$line"
  fi
done
