# !/bin/bash

# task 1
cat /etc/passwd
sudo cat /etc/shadow
cat /etc/group

getent passwd "$USER"
id "$USER"
getent group "$(id -gn "$USER")"
sudo grep "^$USER:" /etc/shadow

# task 2
sudo adduser elanskaya1
sudo adduser elanskaya2

sudo useradd -m -s /bin/bash elanskaya1
sudo passwd elanskaya1
sudo useradd -m -s /bin/bash elanskaya2
sudo passwd elanskaya2

cd /root

ls -la /

# task 3
sudo mkdir -m 777 /home/temp1
sudo mkdir -m 1777 /home/temp2
ls -ld /home/temp1 /home/temp2

ls -ld /home/elanskaya1 /home/elanskaya2

cd /home/elanskaya1
mkdir -m 777 qu1
mkdir -m 404 qu2
mkdir -m 1333 qu3
mkdir -m 505 qu4
ls -ld qu1 qu2 qu3 qu4

umask 022
umask

cd /home/elanskaya1
umask 022
for d in qu1 qu2 qu3 qu4; do
	cal 1 "$(date +%Y)" > "$d/jan" 2>/dev/null
	cal 2 "$(date +%Y)" > "$d/feb" 2>/dev/null
	cal 3 "$(date +%Y)" > "$d/mar" 2>/dev/null
done

chmod 755 qu2 qu4
for d in qu2 qu4; do
  cal 1 "$(date +%Y)" > "$d/jan"
  cal 2 "$(date +%Y)" > "$d/feb"
  cal 3 "$(date +%Y)" > "$d/mar"
done
chmod 404 qu2
chmod 505 qu4

# task 4
cd /home/elanskaya1/qu1
ls -l feb mar
sudo chattr +i /home/elanskaya1/qu1/feb
sudo chattr +a /home/elanskaya1/qu1/mar
lsattr /home/elanskaya1/qu1/feb /home/elanskaya1/qu1/mar

echo finish >> /home/elanskaya1/qu1/feb
echo finish >> /home/elanskaya1/qu1/mar
lsattr /home/elanskaya1/qu1/mar
ls -l /home/elanskaya1/qu1/mar

# extra 1
sudo mkdir /home/shared_dir
sudo chmod g+s /home/shared_dir
ls -ld /home/shared_dir

su - elanskaya1
touch /home/shared_dir/file_user1
ls -l /home/shared_dir/file_user1

su - elanskaya2
touch /home/shared_dir/file_user2
ls -l /home/shared_dir/file_user2

# extra 2
sudo chmod +t /home/temp1
ls -ld /home/temp1

su - elanskaya1
touch /home/temp1/file_user1

su - elanskaya2
rm /home/temp1/file_user1

# extra 3
find / -type f -perm /6000 2>/dev/null

# find / -xdev -type f -perm /6000 -ls 2>/dev/null
# dpkg -S <file_path>
# sudo chmod u-s /bin/bash
# sudo chmod g-s <file_path>
