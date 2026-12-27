#!/bin/bash +x
set -e

check_root() {
    if [ "$EUID" -ne 0 ]; then
        echo "run with sudo"
        exit 1
    fi
}

task1_strace() {
    if ! command -v strace &> /dev/null; then
        apt-get update && apt-get install -y strace
    else
        strace -V
    fi

    read -p "enter variant number 1-30: " variant

    declare -A commands=(
        [1]="ls" [2]="echo" [3]="man" [4]="pwd" [5]="file"
        [6]="date" [7]="clear" [8]="whoami" [9]="uname" [10]="free"
        [11]="find" [12]="cat" [13]="hostname" [14]="du -V" [15]="strace"
        [16]="lastb" [17]="lsattr" [18]="nproc" [19]="head" [20]="tail"
        [21]="id" [22]="lscpu" [23]="lslocks" [24]="lsusb" [25]="sleep"
        [26]="file" [27]="getconf" [28]="getfacl" [29]="grep" [30]="last"
    )

    cmd="${commands[$variant]}"
    if [ -z "$cmd" ]; then
        echo "invalid variant, using ls"
        cmd="ls"
    fi

    echo "command: $cmd"
    read -p "enter arguments or leave empty: " args

    strace $cmd $args 2>&1 | tee /tmp/strace_output.txt || true

    strace $cmd $args > ~/log 2>&1 || true
    echo "log saved to ~/log, lines: $(wc -l < ~/log)"

    strace -c $cmd $args 2>&1 | tee ~/strace_stats.txt || true

    echo "enter pid of running process for attach:"
    read -r pid
    if [ -n "$pid" ] && [ -d "/proc/$pid" ]; then
        timeout 5 strace -p "$pid" 2>&1 | tee ~/strace_pid.txt || true
    else
        echo "pid not found, skipping"
    fi
}

task2_kmodule() {
    check_root

    apt-get update
    apt-get install -y gcc make "linux-headers-$(uname -r)"

    mkdir -p ~/kmod-hello_world
    cd ~/kmod-hello_world

    cat > mhello.c << 'EOF'
#define MODULE
#include <linux/module.h>
#include <linux/init.h>
#include <linux/kernel.h>
MODULE_LICENSE("GPLv3");
int init_module(void){
    printk("<1> Hello,World\n");
    return 0;
}
void cleanup_module(void){
    printk("<1> Goodbye.\n");
}
EOF

    cat > Makefile << 'EOF'
obj-m += mhello.o
hello-objs := mhello.c
all:
	make -C /lib/modules/$(shell uname -r)/build/ M=$(PWD) modules
clean:
	make -C /lib/modules/$(shell uname -r)/build/ M=$(PWD) clean
EOF

    make all

    ls -la *.ko 2>/dev/null || echo "ko file not found"

    insmod mhello.ko

    lsmod | grep mhello || echo "module not in lsmod"

    dmesg | tail -20

    rmmod mhello

    lsmod | grep mhello && echo "still loaded" || echo "module unloaded"

    dmesg | tail -10
}

task3_extra() {
    cat > ~/long_program.sh << 'EOF'
#!/bin/bash
echo "start: $(date)"
for i in $(seq 1 65); do
    sleep 1
    date > /dev/null
    echo "iter $i" > /dev/null
done
echo "end: $(date)"
EOF
    chmod +x ~/long_program.sh

    strace -c ~/long_program.sh 2>&1 | tee ~/strace_long_stats.txt || true
}

while true; do
    echo "1 - task1 strace"
    echo "2 - task2 kmodule"
    echo "3 - extra task"
    echo "4 - all"
    echo "0 - exit"
    read -p "choice: " choice

    case $choice in
        1) task1_strace ;;
        2) task2_kmodule ;;
        3) task3_extra ;;
        4) task1_strace; task2_kmodule; task3_extra ;;
        0) exit 0 ;;
        *) echo "invalid choice" ;;
    esac
done
