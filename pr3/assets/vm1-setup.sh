#!/usr/bin/env bash

set -euo pipefail

VM1_IP="${VM1_IP:-192.168.56.11}"
VM2_IP="${VM2_IP:-192.168.56.12}"

NGINX_EXPORTER_VERSION="1.4.2"
APACHE_EXPORTER_VERSION="1.0.10"
ARCH="amd64"

APACHE_PORTS=(8081 8082 8083)

log() { printf '\033[1;32m[VM1]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[VM1]\033[0m %s\n' "$*" >&2; }

[[ $EUID -eq 0 ]] || { err "run with sudo"; exit 1; }

# packages
log "package upgrade and base install..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y \
  nginx apache2 curl wget ca-certificates gnupg lsb-release \
  prometheus-node-exporter apache2-utils ufw

# apache (8081:8083)
log "setup apache (ports ${APACHE_PORTS[*]})..."
cp -n /etc/apache2/ports.conf /etc/apache2/ports.conf.bak || true
cat > /etc/apache2/ports.conf <<EOF
Listen 8081
Listen 8082
Listen 8083
EOF

for i in 1 2 3; do
  mkdir -p "/var/www/server${i}"
  echo "Server ${i}" > "/var/www/server${i}/index.html"
done

# global mod_status
a2enmod status >/dev/null
cat > /etc/apache2/conf-available/server-status-extended.conf <<'EOF'
ExtendedStatus On
EOF
a2enconf server-status-extended >/dev/null

cat > /etc/apache2/sites-available/balance.conf <<'EOF'
<VirtualHost *:8081>
    DocumentRoot /var/www/server1
    <Directory /var/www/server1>
        Require all granted
    </Directory>
</VirtualHost>

<VirtualHost *:8082>
    DocumentRoot /var/www/server2
    <Directory /var/www/server2>
        Require all granted
    </Directory>
</VirtualHost>

<VirtualHost *:8083>
    DocumentRoot /var/www/server3
    <Directory /var/www/server3>
        Require all granted
    </Directory>
</VirtualHost>
EOF

a2dissite 000-default >/dev/null 2>&1 || true
a2ensite balance >/dev/null

apache2ctl configtest
systemctl restart apache2
systemctl enable apache2 >/dev/null

# nginx (80) + json-logs + stub_status
log "setup nginx-balancer (port 80)..."
cat > /etc/nginx/sites-available/loadbalancer.conf <<'EOF'
upstream apache_backend {
    server 127.0.0.1:8081;
    server 127.0.0.1:8082;
    server 127.0.0.1:8083;
}

log_format json_combined escape=json
'{"time":"$time_iso8601",'
 '"remote_addr":"$remote_addr",'
 '"request_method":"$request_method",'
 '"uri":"$request_uri",'
 '"status":$status,'
 '"body_bytes_sent":$body_bytes_sent,'
 '"request_time":$request_time,'
 '"upstream_addr":"$upstream_addr",'
 '"upstream_status":"$upstream_status",'
 '"http_referer":"$http_referer",'
 '"http_user_agent":"$http_user_agent",'
 '"host":"$host"}';

server {
    listen 80 default_server;
    listen [::]:80 default_server;
    server_name _;

    access_log /var/log/nginx/access_json.log json_combined;

    location = /stub_status {
        stub_status;
        access_log off;
        allow 127.0.0.1;
        deny all;
    }

    location / {
        proxy_pass http://apache_backend;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;
    }
}
EOF

rm -f /etc/nginx/sites-enabled/default
ln -sf /etc/nginx/sites-available/loadbalancer.conf /etc/nginx/sites-enabled/loadbalancer.conf
nginx -t
systemctl restart nginx
systemctl enable nginx >/dev/null

# node_exporter
log "node_exporter..."
systemctl enable --now prometheus-node-exporter >/dev/null

# nginx-prometheus-exporter
log "nginx-prometheus-exporter v${NGINX_EXPORTER_VERSION}..."
cd /tmp
curl -fsSLO "https://github.com/nginx/nginx-prometheus-exporter/releases/download/v${NGINX_EXPORTER_VERSION}/nginx-prometheus-exporter_${NGINX_EXPORTER_VERSION}_linux_${ARCH}.tar.gz"
tar xzf "nginx-prometheus-exporter_${NGINX_EXPORTER_VERSION}_linux_${ARCH}.tar.gz" nginx-prometheus-exporter
install -m 0755 nginx-prometheus-exporter /usr/local/bin/
rm -f nginx-prometheus-exporter*

cat > /etc/systemd/system/nginx-prometheus-exporter.service <<'EOF'
[Unit]
Description=NGINX Prometheus Exporter
After=network.target nginx.service

[Service]
Type=simple
ExecStart=/usr/local/bin/nginx-prometheus-exporter \
  --nginx.scrape-uri=http://127.0.0.1/stub_status \
  --web.listen-address=:9113
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now nginx-prometheus-exporter

# apache_exporter
log "apache_exporter v${APACHE_EXPORTER_VERSION}..."
cd /tmp
curl -fsSLO "https://github.com/Lusitaniae/apache_exporter/releases/download/v${APACHE_EXPORTER_VERSION}/apache_exporter-${APACHE_EXPORTER_VERSION}.linux-${ARCH}.tar.gz"
tar xzf "apache_exporter-${APACHE_EXPORTER_VERSION}.linux-${ARCH}.tar.gz"
install -m 0755 "apache_exporter-${APACHE_EXPORTER_VERSION}.linux-${ARCH}/apache_exporter" /usr/local/bin/
rm -rf "apache_exporter-${APACHE_EXPORTER_VERSION}.linux-${ARCH}" "apache_exporter-${APACHE_EXPORTER_VERSION}.linux-${ARCH}.tar.gz"

cat > /etc/systemd/system/apache_exporter.service <<'EOF'
[Unit]
Description=Apache Exporter
After=network.target apache2.service

[Service]
Type=simple
ExecStart=/usr/local/bin/apache_exporter \
  --scrape_uri='http://127.0.0.1:8081/server-status?auto' \
  --web.listen-address=:9117
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable --now apache_exporter

# docker + nginx (8080)
log "installing docker..."
if ! command -v docker >/dev/null 2>&1; then
  install -m 0755 -d /etc/apt/keyrings
  curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
  chmod a+r /etc/apt/keyrings/docker.asc
  . /etc/os-release
  echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] \
https://download.docker.com/linux/ubuntu ${VERSION_CODENAME} stable" \
    > /etc/apt/sources.list.d/docker.list
  apt-get update -y
  apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin
  usermod -aG docker "${SUDO_USER:-$USER}" || true
fi
systemctl enable --now docker

mkdir -p /opt/nginx-container
# in docker config 127.0.0.1 -> host.docker.internal
sed 's/127\.0\.0\.1:/host.docker.internal:/g' \
  /etc/nginx/sites-available/loadbalancer.conf \
  > /opt/nginx-container/loadbalancer.conf

cat > /opt/nginx-container/docker-compose.yml <<'EOF'
services:
  nginx-lb:
    image: nginx:stable
    container_name: nginx-lb
    restart: unless-stopped
    ports:
      - "8080:80"
    extra_hosts:
      - "host.docker.internal:host-gateway"
    volumes:
      - ./loadbalancer.conf:/etc/nginx/conf.d/default.conf:ro
EOF

cd /opt/nginx-container
docker compose pull
docker compose up -d

# cd /opt/nginx-container
# # replace 127.0.0.1 -> host.docker.internal (if not yet)
# sed 's/127\.0\.0\.1:/host.docker.internal:/g' \
#   /etc/nginx/sites-available/loadbalancer.conf > loadbalancer.conf

# docker build -t nginx-lb:local -f nginx-balancer.Dockerfile .
# docker run -d --name nginx-lb \
#   --add-host=host.docker.internal:host-gateway \
#   -p 8080:80 --restart unless-stopped nginx-lb:local

# filebeat -> logstash
log "install and setup filebeat (→ ${VM2_IP}:5044)..."
if ! command -v filebeat >/dev/null 2>&1; then
  curl -fsSL https://artifacts.elastic.co/GPG-KEY-elasticsearch \
    | gpg --dearmor -o /usr/share/keyrings/elastic-keyring.gpg
  echo "deb [signed-by=/usr/share/keyrings/elastic-keyring.gpg] \
https://artifacts.elastic.co/packages/8.x/apt stable main" \
    > /etc/apt/sources.list.d/elastic-8.x.list
  apt-get update -y
  apt-get install -y filebeat
fi

cat > /etc/filebeat/filebeat.yml <<EOF
filebeat.inputs:
  - type: filestream
    id: nginx-json
    enabled: true
    paths:
      - /var/log/nginx/access_json.log
    parsers:
      - ndjson:
          target: ""
          add_error_key: true
          overwrite_keys: true
    fields:
      log_type: nginx
    fields_under_root: true

output.logstash:
  hosts: ["${VM2_IP}:5044"]
  ssl.enabled: false

logging.level: info
EOF

systemctl enable --now filebeat

# firewall - optional (if ufw is active)
if ufw status 2>/dev/null | grep -q "status: active"; then
  log "opening ports in ufw..."
  ufw allow 80/tcp    >/dev/null
  ufw allow 8080/tcp  >/dev/null
  ufw allow 9100/tcp  >/dev/null
  ufw allow 9113/tcp  >/dev/null
  ufw allow 9117/tcp  >/dev/null
  ufw allow 22/tcp    >/dev/null
fi

# result
echo
log "=== check ==="
log "balance 80:";        for i in 1 2 3 4 5 6; do curl -s http://127.0.0.1/ ; echo; done
log "nginx in docker on 8080:";    for i in 1 2 3; do curl -s http://127.0.0.1:8080/ ; echo; done
log "metrics:"
echo "  node_exporter:  $(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:9100/metrics)"
echo "  nginx_exporter: $(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:9113/metrics)"
echo "  apache_exporter:$(curl -s -o /dev/null -w '%{http_code}' http://127.0.0.1:9117/metrics)"

cat <<EOF

vm1 is ready. next:
  1) run vm2-setup.sh using the same VM1_IP/VM2_IP
  2) generate logs queries:  ab -n 1000 -c 10 http://${VM1_IP}/
EOF
