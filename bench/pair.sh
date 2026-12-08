#!/usr/bin/env bash
# runs a server in the background, then a client, and stops the server: pair.sh "server" "client"
bash -c "$1" > /dev/null 2>&1 &
server=$!
sleep 0.5
bash -c "$2"
status=$?
pkill -P "$server" 2> /dev/null
kill "$server" 2> /dev/null
wait "$server" 2> /dev/null
exit "$status"
