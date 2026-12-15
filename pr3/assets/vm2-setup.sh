#!/usr/bin/env bash

set -euo pipefail

VM1_IP="${VM1_IP:-192.168.56.11}"
VM2_IP="${VM2_IP:-192.168.56.12}"

ES_VERSION="8.15.0"
ES_HEAP="512m"
LS_HEAP="256m"
KIBANA_HEAP="256m"

log() { printf '\033[1;32m[VM2]\033[0m %s\n' "$*"; }
err() { printf '\033[1;31m[VM2]\033[0m %s\n' "$*" >&2; }

[[ $EUID -eq 0 ]] || { err "run with sudo"; exit 1; }

# packages
log "updating packages..."
export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y curl wget ca-certificates gnupg lsb-release ufw

# prometheus
log "installing prometheus..."
apt-get install -y prometheus
systemctl enable --now prometheus

cat > /etc/prometheus/prometheus.yml <<EOF
global:
  scrape_interval: 15s
  evaluation_interval: 15s

scrape_configs:
  - job_name: 'prometheus'
    static_configs:
      - targets: ['localhost:9090']

  - job_name: 'node'
    static_configs:
      - targets: ['${VM1_IP}:9100']

  - job_name: 'nginx'
    static_configs:
      - targets: ['${VM1_IP}:9113']

  - job_name: 'apache'
    static_configs:
      - targets: ['${VM1_IP}:9117']
EOF

promtool check config /etc/prometheus/prometheus.yml
systemctl restart prometheus

# grafana
log "installing grafana..."
install -m 0755 -d /etc/apt/keyrings
curl -fsSL https://apt.grafana.com/gpg.key \
  | gpg --dearmor -o /etc/apt/keyrings/grafana.gpg
echo "deb [signed-by=/etc/apt/keyrings/grafana.gpg] https://apt.grafana.com stable main" \
  > /etc/apt/sources.list.d/grafana.list
apt-get update -y
apt-get install -y grafana
systemctl enable --now grafana-server

# docker + docker compose plugin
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

# elk stack via docker compose
log "setting up elk ${ES_VERSION}..."
sysctl -w vm.max_map_count=262144 >/dev/null
echo 'vm.max_map_count=262144' > /etc/sysctl.d/99-elasticsearch.conf

mkdir -p /opt/elk/logstash/pipeline
cd /opt/elk

cat > docker-compose.yml <<EOF
services:
  elasticsearch:
    image: docker.elastic.co/elasticsearch/elasticsearch:${ES_VERSION}
    container_name: elasticsearch
    restart: unless-stopped
    environment:
      - discovery.type=single-node
      - xpack.security.enabled=false
      - xpack.security.http.ssl.enabled=false
      - ES_JAVA_OPTS=-Xms${ES_HEAP} -Xmx${ES_HEAP}
    ports:
      - "9200:9200"
    volumes:
      - esdata:/usr/share/elasticsearch/data
    networks: [elk]

  logstash:
    image: docker.elastic.co/logstash/logstash:${ES_VERSION}
    container_name: logstash
    restart: unless-stopped
    environment:
      - LS_JAVA_OPTS=-Xms${LS_HEAP} -Xmx${LS_HEAP}
    volumes:
      - ./logstash/pipeline:/usr/share/logstash/pipeline:ro
    ports:
      - "5044:5044"
    depends_on: [elasticsearch]
    networks: [elk]

  kibana:
    image: docker.elastic.co/kibana/kibana:${ES_VERSION}
    container_name: kibana
    restart: unless-stopped
    environment:
      - ELASTICSEARCH_HOSTS=http://elasticsearch:9200
      - NODE_OPTIONS=--max-old-space-size=${KIBANA_HEAP}
    ports:
      - "5601:5601"
    depends_on: [elasticsearch]
    networks: [elk]

volumes:
  esdata:

networks:
  elk:
    driver: bridge
EOF

cat > logstash/pipeline/nginx.conf <<'EOF'
input {
  beats {
    port => 5044
  }
}

filter {
  if [log_type] == "nginx" {
    if [message] and ![uri] {
      json { source => "message" }
    }
    date {
      match => ["time", "ISO8601"]
      target => "@timestamp"
    }
    mutate {
      remove_field => ["time"]
    }
  }
}

output {
  elasticsearch {
    hosts => ["http://elasticsearch:9200"]
    index => "nginx-%{+YYYY.MM.dd}"
  }
}
EOF

docker compose pull
docker compose up -d

# elasticsearch and kibana
log "waiting for  elasticsearch..."
for i in $(seq 1 60); do
  if curl -fsS http://localhost:9200/_cluster/health >/dev/null 2>&1; then
    break
  fi
  sleep 3
done

log "waiting for kibana..."
for i in $(seq 1 60); do
  if curl -fsS http://localhost:5601/api/status 2>/dev/null | grep -q '"overall":{"level":"available"'; then
    break
  fi
  sleep 3
done

# firewall (if ufw is active)
if ufw status 2>/dev/null | grep -q "status: active"; then
  log "opeing ports in ufw..."
  ufw allow 22/tcp     >/dev/null
  ufw allow 3000/tcp   >/dev/null
  ufw allow 5601/tcp   >/dev/null
  ufw allow 9090/tcp   >/dev/null
  ufw allow 9200/tcp   >/dev/null
  ufw allow 5044/tcp   >/dev/null
fi

# result
cat <<EOF

vm2 is ready.

interfaces:
  prometheus:  http://${VM2_IP}:9090
  targets:     http://${VM2_IP}:9090/targets  (all must be up)
  grafana:     http://${VM2_IP}:3000          (admin / admin)
  kibana:      http://${VM2_IP}:5601
  elasticsearch: http://${VM2_IP}:9200

check prometheus:
  curl -s http://localhost:9090/-/healthy
  (enter: up -- must be 1 for node, nginx, apache)

next manual steps:
  1) grafana -> data sources -> prometheus -> http://127.0.0.1:9090
  2) import dashboards: 1860 (node), 12708 (nginx), 3894 (apache)
  3) kibana -> index pattern: nginx-* , time field @timestamp
  4) visualization (count per hour, top uri, status pie)
  5) generate trafic on vm1: ab -n 1000 -c 10 http://${VM1_IP}/
EOF
