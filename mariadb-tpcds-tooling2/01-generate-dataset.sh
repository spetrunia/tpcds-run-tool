#!/bin/bash

RNGSEED_DATASET=10

set -e

if [ -d data-for-mysql ] ; then
  echo "Dataset is already there? Remove data-for-mysql directory "
  exit 1
fi

set -e
if [ ! -d v2.8.0rc4 ] ; then
  if [ ! -f tpc-ds-tool.zip ] ; then
    wget http://s.petrunia.net/scratch/tpc-ds-tool.zip
  fi
  unzip tpc-ds-tool.zip
fi

if [ ! -x v2.8.0rc4/tools/dsdgen ] ; then
# Modify the toolkit to produce MySQL dialect and compile it
  (
    cd v2.8.0rc4/tools
    # Keep the original makefile if an earlier build failed after patching
    [ -f makefile.original ] || mv makefile makefile.original
    sed  's/^\(CFLAGS.*\)$/\1 -D_MYSQL -fcommon/' < makefile.original > makefile
    make
  )
fi

# Generate the dataset
(
  cd v2.8.0rc4/tools
  mkdir -p ../../data-for-mysql
  ./dsdgen -scale 1 -rngseed $RNGSEED_DATASET -dir ../../data-for-mysql
  du -sh ../../data-for-mysql
)

cat > data-for-mysql.txt <<END
RNGSEED_DATASET=$RNGSEED_DATASET
END

