#!/usr/bin/env bash
# The checks that must pass before a PR. Works from a fresh clone.
#   bash scripts/check.sh
# Runs every step, prints output only for failures, ends with a list of what
# failed, and exits nonzero if anything did.
# Left to CI: the production build.
set -u
cd "$(dirname "${BASH_SOURCE[0]}")/.." || exit 1
ROOT=$PWD
log=$(mktemp)
trap 'rm -f "$log"' EXIT
failed=()

# step <label> <dir> <command...>
step() {
  local label=$1 dir=$2
  shift 2
  if (cd "$ROOT/$dir" && "$@") >"$log" 2>&1; then
    echo "ok    $label"
  else
    echo "FAIL  $label"
    tail -n 60 "$log"
    failed+=("$label")
  fi
}

# Reinstall only when node_modules is missing or older than the lockfile.
install() {
  if [ ! -f "$ROOT/$1/node_modules/.package-lock.json" ] ||
    [ "$ROOT/$1/package-lock.json" -nt "$ROOT/$1/node_modules/.package-lock.json" ]; then
    step "install $1" "$1" npm ci --no-audit --no-fund
  fi
}

# Cloud machines ship with Postgres, but it is not running when a session starts.
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ] && ! pg_isready -q -h localhost; then
  service postgresql start >/dev/null 2>&1
  for _ in 1 2 3 4 5 6 7 8 9 10; do pg_isready -q -h localhost && break; sleep 1; done
  su postgres -c "psql -qc \"ALTER USER postgres PASSWORD 'postgres'\"" >/dev/null 2>&1
  su postgres -c "createdb ultros_test" >/dev/null 2>&1
fi
if [ "${CLAUDE_CODE_REMOTE:-}" = "true" ]; then
  export TEST_DATABASE_URL="${TEST_DATABASE_URL:-postgresql://postgres@localhost:5432/ultros_test}"
  export DB_PASSWORD="${DB_PASSWORD:-postgres}"
fi

install .
step "prisma generate" . npx prisma generate
step "lint" . npm run lint
step "typecheck" . npm run typecheck
step "unit tests and coverage floor" . npm run test:coverage
# Needs a local Postgres with an ultros_test database. The suite truncates every
# table and refuses any host but localhost.
step "integration tests" . npm run test:integration

if [ ${#failed[@]} -gt 0 ]; then
  echo
  echo "Failed:"
  printf '  - %s\n' "${failed[@]}"
  exit 1
fi
echo "All checks passed."
