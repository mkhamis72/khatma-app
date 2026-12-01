#!/usr/bin/env bash
# Runs the schema tests against a throwaway database.
# Usage: supabase/tests/run.sh   (uses PG* env vars for the connection)
set -euo pipefail
cd "$(dirname "$0")/.."
DB=khatma_schema_test
psql -q -v ON_ERROR_STOP=1 -d postgres -c "drop database if exists $DB" -c "create database $DB"
psql -q -v ON_ERROR_STOP=1 -d $DB -f tests/supabase_stub.sql
for f in migrations/*.sql; do psql -q -v ON_ERROR_STOP=1 -d $DB -f "$f"; done
psql -q -t -v ON_ERROR_STOP=1 -d $DB -f tests/schema_test.sql 2>&1 | grep -v "^\s*$"
