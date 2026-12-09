#!/bin/bash
set -e 
mkdir -p logs
./setup-server/setup-mariadb-current.sh bb-13.2-MDEV-40012-refactored-input3 |  tee logs/setup-mariadb

./mariadb-tpcds-tooling2/01-generate-dataset.sh | tee logs/generate-dataset
./mariadb-tpcds-tooling2/10-prepare-queries.sh  | tee logs/prepare-queries

# TODO: also convert other "streams" ?
perl ./mariadb-tpcds-tooling2/make-queries-analyze.pl  queries-for-mysql/query_0.sql

./mariadb-tpcds-tooling2/02-load-dataset.sh | tee logs/load-dataset
./mariadb-tpcds-tooling2/20-run-queries.sh | tee logs/run-queries

./mariadb-tpcds-tooling2/split-analyze-json.pl  benchmark-output-raw.txt analyze-outputs


