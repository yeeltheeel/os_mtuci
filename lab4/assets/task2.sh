#!/bin/bash

echo "0 < N <= +inf"
while true; do
    read -r -p "N=" num
    if [[ "$num" =~ ^-?[0-9]+$ ]]; then
        break
    fi
    echo "error: not a valid number" >&2
    exit 2
done

if (( $num <= 0 )); then
	echo "error: must be > 0"
	exit 1
fi

for (( i = 1; i < $num; i+=2 )); do
	echo "$i "
done
exit 0
