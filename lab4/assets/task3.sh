#!/bin/bash

if [[ $# -eq 0 ]]; then
	echo "error: no file provided"
	exit 1
else 
	# check if exists
	if [[ -f $1 ]]; then
		echo "file $1 exists"
	else
		read -p "file $1 does not exist. create it? (y/n) " choice
		case "$choice" in
			"y")
				touch "$1"
				echo "file created"
				;;
			"Y")
				touch "$1"
				echo "file created"
				;;
			"n")
				echo "file creation aborted"
				;;
			"N")
				echo "file creation aborted"
				;;
			*)
				echo "error: invalid option"
				;;
		esac
	fi
	exit 0
fi

