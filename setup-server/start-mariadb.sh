#!/bin/bash

#set -e

if [ "x${1}y" == "xy" ] ; then 
  echo "Usage: $0 BRANCH_NAME"
  exit 1
fi


BRANCH="${1}"
HOMEDIR=`pwd`

if [ ! -d "$BRANCH" ]; then
  SERVER_DIR=mariadb-$BRANCH
else
  SERVER_DIR=$BRANCH
fi

if [ ! -d "$BRANCH" ]; then
  echo "Server directory $BRANCH doesnt exist"
  exit 1
fi

start_server(){
echo "Starting server"
(
cd $HOMEDIR/$SERVER_DIR/sql
./mariadbd --defaults-file=$HOMEDIR/my-$SERVER_DIR.cnf &
)
}

start_server

bash ./setup-server/wait_for_start.sh
