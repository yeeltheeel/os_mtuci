#!/bin/bash

if (( $# == 0 )); then
    echo "error: missing directory argument" >&2
    exit 2
fi

dir=$1

if [[ ! -d $dir ]]; then
    echo "error: not a directory" >&2
    exit 2
fi

if [[ ! -r $dir ]]; then
    echo "error: directory is not readable" >&2
    exit 2
fi

echo "$dir is a directory"

total=0
cnt=0
for file in $dir/*; do
	size=$(stat -c%s "$file")
	total=$(( total+=size ))
	cnt=$(( cnt++ ))
done

if (( cnt > 0 )); then
	avg=$(( total/cnt ))
else
	avg=0
fi
echo "avg_size=$avg"

exit 0
