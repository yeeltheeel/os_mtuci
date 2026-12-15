FROM nginx:stable

# balancer config (upstream -> host.docker.internal:8081-8083)
COPY loadbalancer.conf /etc/nginx/conf.d/default.conf

# remove default config (no conflict at listen 80)
RUN rm -f /etc/nginx/conf.d/default.conf.bak || true

EXPOSE 80