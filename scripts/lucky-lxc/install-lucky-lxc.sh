#!/usr/bin/env bash
set -Eeuo pipefail

# Safe Lucky LXC updater: replaces only the executable; never edits Lucky data/config.
HERE="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
NEW_BIN="$HERE/lucky"
[[ -x "$NEW_BIN" ]] || { echo "ERROR: package executable not found: $NEW_BIN" >&2; exit 1; }

TARGET="$(command -v lucky || true)"
if [[ -z "$TARGET" ]]; then
  for candidate in /usr/bin/lucky /usr/local/bin/lucky /opt/lucky/lucky; do
    if [[ -x "$candidate" ]]; then TARGET="$candidate"; break; fi
  done
fi
[[ -n "$TARGET" && -x "$TARGET" ]] || {
  echo "ERROR: existing Lucky executable was not found. Refusing to guess an install path." >&2
  exit 1
}
TARGET="$(readlink -f "$TARGET")"
BACKUP_DIR="/var/backups/lucky-lxc"
STAMP="$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP_DIR"
BACKUP="$BACKUP_DIR/lucky.$STAMP"

MANAGER=""
if command -v systemctl >/dev/null 2>&1 && systemctl cat lucky.service >/dev/null 2>&1; then
  MANAGER="systemd"
elif [[ -x /etc/init.d/lucky ]]; then
  MANAGER="init"
fi

echo "Lucky target: $TARGET"
echo "Backup: $BACKUP"
echo "Configuration files will not be changed."

if [[ "$MANAGER" == "systemd" ]]; then
  systemctl stop lucky.service
elif [[ "$MANAGER" == "init" ]]; then
  /etc/init.d/lucky stop
fi

cp -a "$TARGET" "$BACKUP"
install -m 0755 "$NEW_BIN" "$TARGET"

# -h is only a smoke test; accept normal help exit codes, but never accept a crash.
set +e
timeout 10 "$TARGET" -h >/tmp/lucky-lxc-smoke.log 2>&1
SMOKE_RC=$?
set -e
if [[ "$SMOKE_RC" -eq 139 || "$SMOKE_RC" -eq 124 || "$SMOKE_RC" -gt 2 ]]; then
  echo "ERROR: new Lucky binary failed smoke test (exit=$SMOKE_RC); rolling back." >&2
  cp -a "$BACKUP" "$TARGET"
  if [[ "$MANAGER" == "systemd" ]]; then systemctl start lucky.service || true
  elif [[ "$MANAGER" == "init" ]]; then /etc/init.d/lucky start || true
  fi
  cat /tmp/lucky-lxc-smoke.log >&2 || true
  exit 1
fi

if [[ "$MANAGER" == "systemd" ]]; then
  systemctl start lucky.service
  sleep 2
  if ! systemctl is-active --quiet lucky.service; then
    echo "ERROR: Lucky service did not become active; rolling back." >&2
    systemctl stop lucky.service || true
    cp -a "$BACKUP" "$TARGET"
    systemctl start lucky.service || true
    exit 1
  fi
elif [[ "$MANAGER" == "init" ]]; then
  /etc/init.d/lucky start
  sleep 2
  if ! pgrep -x lucky >/dev/null 2>&1; then
    echo "ERROR: Lucky process did not start; rolling back." >&2
    /etc/init.d/lucky stop || true
    cp -a "$BACKUP" "$TARGET"
    /etc/init.d/lucky start || true
    exit 1
  fi
else
  echo "NOTICE: Binary replaced and smoke-tested, but no known lucky.service or /etc/init.d/lucky was found."
  echo "No service definition was invented; inspect the existing container startup method."
fi

echo "Installed version:"
"$TARGET" -h 2>&1 | head -n 12 || true
echo "Listening ports (if ss is installed):"
if command -v ss >/dev/null 2>&1; then ss -lntup | grep -E '(:16601|lucky)' || true; fi
echo "SUCCESS: Lucky executable updated. Previous binary: $BACKUP"
