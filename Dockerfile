FROM ghcr.io/techarohq/anubis:latest AS anubis

FROM nginx:1.27-alpine

RUN apk add --no-cache bash curl

COPY --from=anubis /usr/local/bin/anubis /usr/local/bin/anubis
COPY index.html /usr/share/nginx/html/index.html

RUN cat > /etc/nginx/nginx.conf <<'EOF'
worker_processes auto;

events {
  worker_connections 1024;
}

http {
  include       /etc/nginx/mime.types;
  default_type  application/octet-stream;
  sendfile      on;
  keepalive_timeout 65;

  server {
    listen 80;
    server_name _;

    root /usr/share/nginx/html;
    index index.html;

    location / {
      try_files $uri $uri/ =404;
    }

    location /site/ {
      proxy_pass http://127.0.0.1:3000/;
      proxy_http_version 1.1;
      proxy_set_header Host $host;
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_set_header Connection "";
      proxy_buffering off;
    }
  }
}
EOF

RUN cat > /entrypoint.sh <<'EOF'
#!/bin/sh
set -eu

: "${TARGET:=https://example.com}"
: "${BIND:=:3000}"
: "${METRICS_BIND:=:9090}"
: "${DIFFICULTY:=4}"

anubis \
  --bind "${BIND}" \
  --metrics-bind "${METRICS_BIND}" \
  --target "${TARGET}" \
  --difficulty "${DIFFICULTY}" \
  >/tmp/anubis.log 2>&1 &

ANUBIS_PID="$!"

cleanup() {
  kill "$ANUBIS_PID" 2>/dev/null || true
}
trap cleanup INT TERM EXIT

nginx -g 'daemon off;'
EOF

RUN chmod +x /entrypoint.sh

EXPOSE 80 3000 9090

CMD ["/entrypoint.sh"]
