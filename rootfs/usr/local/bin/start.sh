#!/bin/sh
# Neutral-named components: core / edge / refresh.
# Secrets derive from APP_SEED (see prepare_render.py for the same scheme).
set -eu
: "${APP_SEED:?APP_SEED env var is required}"
PORT="${PORT:-8080}"
HOST="${SPACE_HOST:-${RENDER_EXTERNAL_HOSTNAME:-localhost}}"
COUNTRIES="JP KR US CA VN TH MX UA RU"

hash() { printf '%s' "$APP_SEED:$1" | sha256sum | cut -d' ' -f1; }
UH=$(hash uuid)
UUID="$(printf '%s' "$UH" | cut -c1-8)-$(printf '%s' "$UH" | cut -c9-12)-4$(printf '%s' "$UH" | cut -c14-16)-a$(printf '%s' "$UH" | cut -c18-20)-$(printf '%s' "$UH" | cut -c21-32)"
FEED_TOKEN=$(hash feed | cut -c1-32)
FEED_PATH="/$(hash feedpath | cut -c1-4)/$FEED_TOKEN"

mkdir -p /tmp/lists /tmp/feed
for f in /etc/app/seeds/*.yaml; do
  b=$(basename "$f")
  [ -f "/tmp/lists/$b" ] || cp "$f" "/tmp/lists/$b"
done

# Render configs with derived secrets + platform port.
sed -e "s|__UUID__|$UUID|g" /etc/app/core.yaml > /tmp/core.yaml
sed -e "s|__FEED_PATH__|$FEED_PATH|g" -e "s|^:8080 {|:$PORT {|" /etc/app/edge.conf > /tmp/edge.conf
rm -f /tmp/feed/plain.txt
for cc in JP KR US CA VN TH MX AR AE EC HU UA RU; do
  PH=$(hash "path:$cc")
  P="/$(printf '%s' "$PH" | cut -c1-4)/$(printf '%s' "$PH" | cut -c5-16)"
  sed -i "s|__PATH_${cc}__|$P|g" /tmp/core.yaml /tmp/edge.conf
done
for cc in $COUNTRIES; do
  PH=$(hash "path:$cc")
  P="/$(printf '%s' "$PH" | cut -c1-4)/$(printf '%s' "$PH" | cut -c5-16)"
  # Combined feed link for this country.
  ENC=$(printf '%s' "$P" | sed 's|/|%2F|g')
  printf 'vless://%s@%s:443?encryption=none&security=tls&sni=%s&fp=chrome&type=ws&host=%s&path=%s#%s-Home\n' \
    "$UUID" "$HOST" "$HOST" "$HOST" "$ENC" "$cc" >> /tmp/feed/plain.txt
done
base64 /tmp/feed/plain.txt | tr -d '\n' > /tmp/feed/list.txt

GOMEMLIMIT=1GiB /usr/local/bin/core -d /tmp -f /tmp/core.yaml &
GOMEMLIMIT=48MiB /usr/local/bin/refresh &
exec env GOMEMLIMIT=64MiB /usr/local/bin/edge run --config /tmp/edge.conf --adapter caddyfile
