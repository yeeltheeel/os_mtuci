#!/bin/bash

while true; do
	echo "1 - user"
	echo "2 - current pid"
	echo "3 - host"
	echo "4 - current directory"
	echo "5 - home"
	echo "6 - shell interpreter"
	echo "7 - return code"
	echo "8 - parent pid"
	echo "0 - exit"
   	read -p "select: " choice

   	case "$choice" in
        1)
            echo "user=$USER"
            ;;
        2)
            echo "pid_current=$$"
            ;;
        3)
            echo "host=$HOSTNAME"
            ;;
        4)
            echo "dir_current=$PWD"
            ;;
        5)
            echo "home=$HOME"
            ;;
        6)
            echo "interpreter=$0"
            echo "shell_default=$SHELL"
            ;;
        7)
            echo "ret=$?"
            ;;
        8)
            echo "pid=$PPID"
            ;;
        0)
            echo "done"
            exit 0
            ;;
        *)
            echo "error: not a valid option"
            ;;
    esac

    read -p "press enter to continue..."
done
