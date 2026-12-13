#!/bin/bash
set -e
set -o pipefail

usage() {
  echo "Usage: $0 [--analyze] BRANCH"
  echo "  BRANCH     MariaDB server branch to build and test, from"
  echo "             https://github.com/MariaDB/server"
  echo "  --analyze  run the queries with ANALYZE FORMAT=JSON and save the"
  echo "             output of each query to analyze-outputs/stream_N/"
}

ANALYZE=0
BRANCH=""
for arg in "$@" ; do
  case "$arg" in
    --analyze) ANALYZE=1 ;;
    -h|--help) usage ; exit 0 ;;
    -*) usage ; exit 1 ;;
    *)
      if [ -n "$BRANCH" ] ; then
        usage ; exit 1
      fi
      BRANCH="$arg" ;;
  esac
done

if [ -z "$BRANCH" ] ; then
  usage ; exit 1
fi

# Check before the long run: files left from an earlier run would look
# like results of this one
if [ $ANALYZE = 1 ] && [ -e analyze-outputs ] ; then
  echo "Directory analyze-outputs exists. Move it away"
  exit 1
fi

mkdir -p logs
./setup-server/setup-mariadb-current.sh "$BRANCH" |  tee logs/setup-mariadb

./mariadb-tpcds-tooling2/01-generate-dataset.sh | tee logs/generate-dataset
./mariadb-tpcds-tooling2/10-prepare-queries.sh  | tee logs/prepare-queries

# Run all query streams with ANALYZE FORMAT=JSON
if [ $ANALYZE = 1 ] ; then
  perl ./mariadb-tpcds-tooling2/make-queries-analyze.pl  queries-for-mysql/query_*.sql
fi

./mariadb-tpcds-tooling2/02-load-dataset.sh | tee logs/load-dataset
./mariadb-tpcds-tooling2/20-run-queries.sh | tee logs/run-queries

if [ $ANALYZE = 1 ] ; then
  ./mariadb-tpcds-tooling2/split-analyze-json.pl  benchmark-output-raw.txt analyze-outputs
fi


