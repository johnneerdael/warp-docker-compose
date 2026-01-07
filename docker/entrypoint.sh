#!/bin/bash

mkdir -p /run/dbus
dbus-daemon --system --fork

warp-svc --accept-tos &

sleep 2

until warp-cli --accept-tos status &> /dev/null; do
    echo "Waiting for warp-svc to start..."
    sleep 2
done

if [ ! -f /var/lib/cloudflare-warp/reg.json ]; then
    echo "Registering WARP..."
    until warp-cli --accept-tos registration new; do
        echo "Registration failed, retrying in 2 seconds..."
        sleep 2
    done
fi

if [ -n "$WARP_LICENSE_KEY" ]; then
    echo "Applying license key..."
    warp-cli --accept-tos registration license "$WARP_LICENSE_KEY"
fi

warp-cli --accept-tos mode proxy
warp-cli --accept-tos proxy port "$WARP_LOCAL_PROXY_PORT"
warp-cli --accept-tos enable-always-on

echo "Connecting to WARP..."
warp-cli --accept-tos connect

until warp-cli --accept-tos status | grep -q "Connected"; do
    echo "Waiting for WARP to connect..."
    sleep 2
done

echo "WARP connected. Starting gost proxy..."
echo "Exposing HTTP proxy on port $HTTP_PORT"
echo "Exposing SOCKS5 proxy on port $SOCKS_PORT"

exec gost -L "http://0.0.0.0:$HTTP_PORT" -L "socks5://0.0.0.0:$SOCKS_PORT" -F "socks5://127.0.0.1:$WARP_LOCAL_PROXY_PORT"
