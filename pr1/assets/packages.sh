#!/bin/bash

# 1
apt show nano
dpkg -L nano 2>/dev/null | head -10 
snap list nano 2>/dev/null 
apt show ubuntu-minimal
dpkg -L ubuntu-minimal 2>/dev/null | head -10 
snap list ubuntu-minimal 2>/dev/null 
apt show firefox
dpkg -L firefox 2>/dev/null | head -10 
snap list firefox 2>/dev/null 
apt show core22
dpkg -L core22 2>/dev/null | head -10 
snap list core22 2>/dev/null 
apt show chromium
dpkg -L chromium 2>/dev/null | head -10 
snap list chromium 2>/dev/null 

# 2
apt-cache show $(dpkg-query -Wf '${Package}\n') | awk '$1 == "Package:" { pkg = $2 }; $1 
== "Section:" && $2 ~ /metapackage/ { print pkg }' # apt-cache search --names-only ".*" | grep -i "meta"

apt show ubuntu-standard 
apt-cache depends ubuntu-standard 
# LC_ALL=C
apt-cache show ubuntu-standard | grep Depends 
apt-cache show ubuntu-standard | grep Recommends 
apt-cache show ubuntu-standard | grep Suggests 

sudo apt install ubuntu-standard
dpkg -l ubuntu-standard 
dpkg -L ubuntu-standard 
apt-cache rdepends ubuntu-standard 
sudo apt install <recommended>  # sudo apt install sl 
apt-cache depends <recommended> 

sudo apt remove <recommended> 
sudo apt autoremove --dry-run 
sudo apt autoremove 

# 3
mkdir -p ~/elanskayafirstpackage/DEBIAN 
mkdir -p ~/elanskayafirstpackage/usr/local/bin 
mkdir -p ~/elanskayafirstpackage/etc/mypackage 

cat > ~/elanskayafirstpackage/usr/local/bin/myscript << 'EOF' 
#!/bin/bash 
echo "Мой первый пакет работает успешно!" 
echo "Текущая дата: $(date)"                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                                          
echo "Версия пакета: 1.0" 
EOF 

chmod +x ~/elanskayafirstpackage/usr/local/bin/myscript

cat > ~/elanskayafirstpackage/DEBIAN/control << EOF 
Package: elanskayafirstpackage 
Version: 1.0 
Section: utils 
Priority: optional 
Architecture: all 
Maintainer: yeel <github.com/yeeltheeel> 
Description: Мой первый тестовый пакет 
Это учебный пакет, созданный для освоения системы управления пакетами. 
EOF 

dpkg-deb --build ~/elanskayafirstpackage 
sudo dpkg -i elanskayafirstpackage.deb
dpkg -l | grep elanskayafirstpackage 
dpkg -L elanskayafirstpackage 
myscript

# 4
sudo apt install dpkg-dev 
mkdir -p ~/local-repo
cp elanskayafirstpackage.deb ~/local-repo/ 
cd ~/local-repo 
dpkg-scanpackages . /dev/null > Packages
# dpkg-scanpackages . /dev/null | gzip > Packages.gz
echo "deb [trusted=yes] file:$(pwd) ./" | sudo tee /etc/apt/sources.list.d/local-repo.list
sudo apt update 
apt policy elanskayafirstpackage
sudo apt install elanskayafirstpackage
# sudo apt remove elanskayafirstpackage
sudo rm /etc/apt/sources.list.d/local-repo.list 
sudo apt update 
