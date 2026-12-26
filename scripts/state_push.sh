#!/usr/bin/env bash
# Save state as ONE encrypted archive, split into 45 MiB parts, in the orphan 'state' branch
# (force-pushed: no history growth). Parts stay under GitHub's 50 MB warning and 100 MB hard file limit.
# Never stores plaintext.
set -euo pipefail
: "${STATE_KEY:?STATE_KEY secret is not set}"
test -f data/articles.db || { echo "no db - nothing to save"; exit 0; }
trap 'rm -rf /tmp/state.tar.gz /tmp/state.tar.gz.enc /tmp/statebr' EXIT
python3 -c "import sqlite3;c=sqlite3.connect('data/articles.db');c.execute('PRAGMA wal_checkpoint(TRUNCATE)');c.close()"
files=$(while read -r f; do [ -n "$f" ] && [ -e "$f" ] && echo "$f"; done < scripts/state_files.txt)
tar -czf /tmp/state.tar.gz $files
openssl enc -aes-256-cbc -pbkdf2 -iter 200000 -salt -pass env:STATE_KEY -in /tmp/state.tar.gz -out /tmp/state.tar.gz.enc
rm -rf /tmp/statebr && mkdir /tmp/statebr && cd /tmp/statebr
split -b 45m -d -a 3 /tmp/state.tar.gz.enc state.tar.gz.enc.part.
parts=$(LC_ALL=C ls state.tar.gz.enc.part.* | wc -l)
git init -q -b state && git add state.tar.gz.enc.part.*
git -c user.name=bot -c user.email=bot@users.noreply.github.com commit -qm "state $(date -u +%FT%TZ)"
git push -q -f "https://x-access-token:${GITHUB_TOKEN}@github.com/${GITHUB_REPOSITORY}.git" state
echo "state saved ($(stat -c %s /tmp/state.tar.gz.enc) bytes, $parts parts)"
