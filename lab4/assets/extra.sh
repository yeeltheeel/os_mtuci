#!/bin/bash

if [[ $# > 0 && -d $1 ]]; then
	dir=$1
	echo "$dir is a directory"
	total=0
	cnt=0
	for file in $dir/*; do
		size=$(stat -c%s "$file")
		total=$(( total+=size ))
		cnt=$(( cnt++ ))
	done
	if [[ "$cnt" > 0 ]]; then
		avg=$(( total/cnt ))
	else
		avg=0
	fi
	echo "avg_size=$avg"
	exit 0
else
	echo "error: not a directory"
	exit 2
fi
