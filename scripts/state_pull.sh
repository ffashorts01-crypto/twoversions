#!/usr/bin/env bash
# Restore state (DB, cards, Telegram/dedup/hot_check state, cost log) from the encrypted archive in the orphan 'state' branch.
# Accepts both formats: parts state.tar.gz.enc.part.NNN (current) or the legacy single file state.tar.gz.enc.
set -euo pipefail
: "${STATE_KEY:?STATE_KEY secret is not set}"
if git ls-remote --exit-code --heads origin state >/dev/null 2>&1; then
  git fetch -q --depth 1 origin state
  tmp=$(mktemp -d /tmp/statepull.XXXXXX)
  trap 'rm -rf "$tmp" /tmp/state.enc /tmp/state.tar.gz.enc' EXIT
  git archive origin/state | tar -xf - -C "$tmp"
  parts=$(cd "$tmp" && { LC_ALL=C ls state.tar.gz.enc.part.* 2>/dev/null || true; } | LC_ALL=C sort)
  if [ -n "$parts" ]; then
    (cd "$tmp" && for p in $parts; do cat "$p"; done) > /tmp/state.tar.gz.enc
    fmt="parts: $(echo "$parts" | wc -l)"
  elif [ -f "$tmp/state.tar.gz.enc" ]; then
    cp "$tmp/state.tar.gz.enc" /tmp/state.tar.gz.enc
    fmt="legacy single file"
  else
    echo "state branch has neither state.tar.gz.enc.part.* nor state.tar.gz.enc"; exit 1
  fi
  openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 -pass env:STATE_KEY -in /tmp/state.tar.gz.enc | tar -xzf -
  mkdir -p logs; echo "state restored: $(stat -c %s data/articles.db) bytes db ($fmt)"
else
  echo "no 'state' branch - seed it first (deploy/make_repo.sh)"; exit 1
fi
