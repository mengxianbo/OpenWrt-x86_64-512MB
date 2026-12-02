#!/usr/bin/env bash
set -u
echo "===== OS / architecture ====="
cat /etc/os-release 2>/dev/null | sed -n '1,8p' || true
uname -a
echo "===== Lucky binary ====="
BIN="$(command -v lucky 2>/dev/null || true)"
if [[ -n "$BIN" ]]; then
  ls -l "$BIN"
  file "$BIN" 2>/dev/null || true
  sha256sum "$BIN" 2>/dev/null || true
  ldd "$BIN" 2>&1 | head -n 30 || true
else
  echo "Lucky executable not found in PATH"
fi
echo "===== Service ====="
if command -v systemctl >/dev/null 2>&1; then
  systemctl status lucky.service --no-pager -l 2>&1 | head -n 35 || true
  systemctl cat lucky.service 2>&1 | head -n 60 || true
fi
if [[ -x /etc/init.d/lucky ]]; then /etc/init.d/lucky status 2>&1 || true; fi
echo "===== Process / port ====="
pgrep -a lucky || true
if command -v ss >/dev/null 2>&1; then ss -lntup | grep -E '(:16601|lucky)' || true; fi
echo "===== Recent Lucky service errors (no config files are printed) ====="
if command -v journalctl >/dev/null 2>&1; then journalctl -u lucky.service -n 40 --no-pager 2>&1 || true; fi
