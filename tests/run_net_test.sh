#!/bin/bash
# Usage: GODOT=/path/to/godot tests/run_net_test.sh
G=${GODOT:-godot}
$G --headless --path . -s res://tests/net_test.gd -- host > /tmp/host.log 2>&1 &
sleep 1
$G --headless --path . -s res://tests/net_test.gd -- client > /tmp/client.log 2>&1
wait
cat /tmp/host.log /tmp/client.log | grep -E "PASS|FAIL|ERROR"
