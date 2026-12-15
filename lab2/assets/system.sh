# !/bin/bash +x

trap 'printf "\e[32m%s@%s\e[0m:~$ %s\n" "$USER" "$HOSTNAME" "$BASH_COMMAND"' DEBUG

# task 1
pwd

cd /
ls -l
ls -l /bin
ls -l /sbin
ls -l /etc
ls -l /dev
ls -l /proc
ls -l /home
ls -l /var
ls -l /usr
ls -l /tmp
ls -l /lib
file /bin/ls
man hier

echo $$
ls -l /proc/1234/
cat /proc/1234/status
cat /proc/1234/cmdline

# task 2
cd ~

mkdir elanskaya
cd elanskaya
mkdir practice_1
cd practice_1
mkdir catalog1 catalog2
echo "elanskaya $(date)" > file1
cd catalog2
touch file2 file3
mkdir catalog3
cd catalog3
man ls > file4
cd ../..

ln file1 hard_link_file1
ln -s catalog2 hard_link_catalog2

cd ~/elanskaya/practice_1
ln -s catalog2/catalog3/file4 s_link

cd ~/elanskaya/practice_1
tree -a
cat file1
cat catalog2/catalog3/file4
ls -l s_link
cat s_link
ls -li file1 hard_link_file1

# extra 1
sudo du -ah /var/log | sort -rh | head -n 5

ls -lS /var/log | head -n 6

find /var/log -type f -mtime -2 -ls

grep -Ei "error|fail" /var/log/syslog

# extra 2
find /etc -maxdepth 1 -type f \( -name "*.conf" -o -name "*network*" \) -exec ls -l {} \;

grep -m1 "model name" /proc/cpuinfo
grep -c "^processor" /proc/cpuinfo

grep -E "MemTotal|MemFree|MemAvailable" /proc/meminfo

# extra 3
comm -12 <(ls /bin | sort) <(ls /usr/bin | sort)

for cmd in $(comm -12 <(ls /bin | sort) <(ls /usr/bin | sort)); do
  ls -l /bin/$cmd /usr/bin/$cmd 2>/dev/null
done | head -n 40

ls -l /bin/ls /usr/bin/ls

find /bin /usr/bin -maxdepth 1 -type l -ls

comm -12 <(ls /lib | sort) <(ls /usr/lib | sort) | head -n 30

ls /lib | wc -l
ls /usr/lib | wc -l
file /lib/* | head
