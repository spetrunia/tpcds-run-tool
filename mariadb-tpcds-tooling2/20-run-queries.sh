#!/bin/bash

if [ ! -f mysql-vars.sh ] ; then
  echo "Cannot find mysql-vars.sh - did you setup the db?"
  exit 1;
fi

source mysql-vars.sh
echo "Running data using $MYSQL $MYSQL_ARGS";

# Collect the output of all streams. LOG_STREAM marks where each one
# starts (split-analyze-json.pl puts each stream into its own directory).
rm -f benchmark-output-raw.txt
FAILED=""
for a in queries-for-mysql/*.sql ; do
  stream=`basename $a .sql`
  echo "LOG_STREAM	stream_${stream#query_}" | tee -a benchmark-output-raw.txt
  # mysql stops at the first error: the rest of the file does not run
  $MYSQL $MYSQL_ARGS --raw tpcds < $a 2>&1 |  tee -a benchmark-output-raw.txt
  status=${PIPESTATUS[0]}
  if [ $status -ne 0 ] ; then
    echo "ERROR: $a stopped at an error (mysql exit code $status)" | tee -a benchmark-output-raw.txt
    FAILED="$FAILED $a"
  fi
done

($MYSQL $MYSQL_ARGS tpcds | tee mysql-result.txt) << END
select 
  query_stream, count(*), sum(query_time_ms) 
from
  my_tpcds_result
group by
  query_stream;
END

if [ -n "$FAILED" ] ; then
  echo "ERROR: not all queries ran, these files stopped at an error:$FAILED"
  exit 1
fi




#grep LOG_END benchmark-output-raw.txt | sort | awk '//{printf ("%s %s\n" , $2, $3) }'

