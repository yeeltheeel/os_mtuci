#!/bin/bash

echo "input 2-5 numbers"
if [[ ($# >= 2) && ($# <= 5) ]]; then
	total=0
	for arg in "$@"; do
		if [[ ! "$arg" =~ ^-?[0-9]+([.][0-9]+)?$ ]]; then
	        echo "error: $arg is not a number"
	        exit 2
	    fi
	    total-$(( total + arg ))
	done
	echo "sum=$total"
	exit 0
else
	echo "error: invalid number of arguments"
	exit 1
fi
