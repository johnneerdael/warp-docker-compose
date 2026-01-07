#!/bin/bash

if ! warp-cli --accept-tos status | grep -q "Connected"; then
    echo "WARP not connected"
    exit 1
fi

if ! curl -fsS --proxy "socks5h://127.0.0.1:$WARP_LOCAL_PROXY_PORT" https://www.cloudflare.com/cdn-cgi/trace | grep -q "warp=on"; then
    echo "Proxy traffic not routed through WARP"
    exit 1
fi

exit 0
