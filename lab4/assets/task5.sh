#!/bin/bash

read -p "a=" vara
read -p "b=" varb
read -p "op=" varop

case "$varop" in
	"+")
		varc=$(( vara+varb ))
		echo "$vara+$varb=$varc"
		;;
	"-")
		varc=$(( vara-varb ))
		echo "$vara-$varb==$varc"
		;;
	"*")
		varc=$(( vara*varb ))
		echo "$vara*$varb==$varc"
		;;
	"/")
		if [[ "$varb" -ne 0 ]]; then
			varc=$(( vara/varb ))
			echo "$vara/$varb==$varc"
		else
			echo "error: division by zero"
		fi
		;;
	*)
		echo "error: invalid operation"
		;;
esac