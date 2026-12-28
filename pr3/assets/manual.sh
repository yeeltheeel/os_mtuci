# vm1

# ip -br a -> ens33
export VM1_IP=192.168.153.131 VM2_IP=192.168.153.132
sudo -E bash vm1-setup.sh

# generate trafic 
ab -n 2000 -c 10 http://localhost/  
ab -n 500  -c 5  http://localhost:8080/ 
for i in $(seq 1 50); do curl -s "http://localhost/server-$((RANDOM % 3 + 1))" >/dev/null; done
# apache balancer 
for i in $(seq 1 9); do curl -s http://localhost/; echo; done
# apache direct
for p in 8081 8082 8083; do printf "%s -> " "$p"; curl -s "http://localhost:$p/"; echo; done
# docker nginx
for i in $(seq 1 3); do curl -s http://localhost:8080/; echo; done
# stub_status nginx
curl -s http://127.0.0.1/stub_status
# apache server-status
curl -s 'http://127.0.0.1:8081/server-status?auto'
# exporters
curl -s -o /dev/null -w 'node_exporter   %{http_code}\n' http://localhost:9100/metrics
curl -s -o /dev/null -w 'nginx_exporter  %{http_code}\n' http://localhost:9113/metrics
curl -s -o /dev/null -w 'apache_exporter %{http_code}\n' http://localhost:9117/metrics
curl -s http://localhost:9113/metrics | grep -E '^nginx_up|^nginx_http_requests_total' | head
curl -s http://localhost:9117/metrics | grep -E '^apache_up|^apache_accesses_total'   | head
# nginx json logs
tail -n 3 /var/log/nginx/access_json.log | jq .
# key service status
systemctl is-active apache2 nginx prometheus-node-exporter \
  nginx-prometheus-exporter apache_exporter filebeat
docker ps --filter name=nginx-lb

# vm2

export VM1_IP=192.168.153.131 VM2_IP=192.168.153.132
sudo -E bash vm2-setup.sh

# prometheus 
curl -s http://localhost:9090/-/healthy; echo
curl -s http://localhost:9090/api/v1/targets \
  | jq -r '.data.activeTargets[] | "\(.labels.job)\t\(.health)"'
# job metrics
curl -s 'http://localhost:9090/api/v1/query?query=up' \
  | jq -r '.data.result[] | "\(.metric.job)\t\(.value[1])"'
# elk
curl -s 'http://localhost:9200/_cluster/health?pretty'
curl -s 'http://localhost:9200/_cat/indices/nginx-*?v'
curl -s 'http://localhost:9200/nginx-*/_count?pretty'
curl -s 'http://localhost:9200/nginx-*/_search?pretty&size=1'
# docker
docker compose -f /opt/elk/docker-compose.yml ps
docker logs --tail 50 logstash
docker logs --tail 50 filebeat 2>/dev/null || true
# grafana: add prometheus data source
curl -s -X POST http://admin:admin@localhost:3000/api/datasources \
  -H 'Content-Type: application/json' \
  -d '{
    "name": "Prometheus",
    "type": "prometheus",
    "url": "http://127.0.0.1:9090",
    "access": "proxy",
    "isDefault": true
  }' | jq .
# grafana: ready dashboards
for id in 1860 12708 3894; do
  curl -s -X POST http://admin:admin@localhost:3000/api/dashboards/import \
    -H 'Content-Type: application/json' \
    -d "{\"dashboard\":{\"id\":null},\"overwrite\":true,\"inputs\":[],\"folderId\":0,\"dashboard_id\":${id},\"pluginId\":\"prometheus\"}" \
    | jq -r '.imported // .message'
done
# kibana: index pattern (nginx-*)
curl -s -X POST http://localhost:5601/api/saved_objects/index-pattern/nginx-* \
  -H 'kbn-xsrf: true' \
  -H 'Content-Type: application/json' \
  -d '{"attributes":{"title":"nginx-*","timeFieldName":"@timestamp"}}' | jq .
# kibana: top-10 URI (data table / saved search)
curl -s -X POST http://localhost:5601/api/saved_objects/search/nginx-top-uri \
  -H 'kbn-xsrf: true' -H 'Content-Type: application/json' -d '{
    "attributes": {
      "title": "Nginx — top 10 URI",
      "columns": ["uri.keyword", "status"],
      "sort": [["@timestamp", "desc"]],
      "kibanaSavedObjectMeta": {
        "searchSourceJSON": "{\"query\":{\"query\":\"\",\"language\":\"kuery\"},\"indexRefName\":\"kibanaSavedObjectMeta.searchSourceJSON.index\",\"filter\":[]}"
      }
    },
    "references": [{
      "name": "kibanaSavedObjectMeta.searchSourceJSON.index",
      "type": "index-pattern",
      "id": "nginx-*"
    }]
  }' | jq -r '.id // .message'

# >>>>>>>>>>>>>>>>>>>>>>>>>>>>>>> UI URLs <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<

# Prometheus:   http://192.168.56.12:9090/targets
# Grafana:      http://192.168.56.12:3000        (admin / admin)
# Kibana:       http://192.168.56.12:5601
# Elasticsearch http://192.168.56.12:9200

# >>>>>>>>>>>>>>>>>>>>>>>>> Troubleshooting <<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<<

# VM1 - services and logs
# systemctl status apache2 nginx nginx-prometheus-exporter apache_exporter filebeat
# journalctl -u nginx-prometheus-exporter -n 50 --no-pager
# journalctl -u apache_exporter        -n 50 --no-pager
# journalctl -u filebeat               -n 50 --no-pager
# sudo ss -ltnp | grep -E ':(80|8080|8081|8082|8083|9100|9113|9117)\b'

# VM2 - services and logs
# systemctl status prometheus grafana-server
# docker compose -f /opt/elk/docker-compose.yml logs --tail 100
# sudo ss -ltnp | grep -E ':(3000|5044|5601|9090|9200)\b'

# if Filebeat could not reach Logstash on VM2 (5044/tcp):
# VM2: sudo ufw allow 5044/tcp
# VM1: sudo filebeat test output -c /etc/filebeat/filebeat.yml
#      sudo systemctl restart filebeat

# if Prometheus targets DOWN - exporter not answering:
# VM2: curl http://192.168.56.11:9100/metrics -I
# VM1: sudo ss -ltnp | grep ':9100 '
#      sudo systemctl restart prometheus-node-exporter

sudo apt install util-linux-extra
sudo usermod -aG docker $USER
newgrp docker
