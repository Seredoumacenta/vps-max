#!/bin/bash
# auto-payload-generator.sh
# Génération automatique de payloads efficaces

PAYLOAD_DIR="/etc/vps-mx/payloads"
SERVER_IP=$(curl -s ifconfig.me)
DATE=$(date +%Y%m%d)

# Payloads pour contournement ISP
generate_isp_payloads() {
    cat > "$PAYLOAD_DIR/isp-bypass.txt" << EOF
# Payloads pour contournement ISP - Généré le $DATE
# Server: $SERVER_IP

[CONNECTION]
Host: [host]
User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36
X-Forwarded-For: [host]
X-Forwarded-Host: [host]
X-Online-Host: [host]
Forwarded: for=[host];host=[host]
Via: 1.1 [host]
Connection: keep-alive, Upgrade
Upgrade: websocket

[SPLIT]
GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]

[RAW]
CONNECT [host_port]@HTTP/1.1 200 OK[crlf][crlf]GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]Connection: Keep-Alive[crlf]User-Agent: [ua][crlf][crlf]

[SSL]
CONNECT [host_port] HTTP/1.1[crlf]Host: [host][crlf]X-Forwarded-For: [host][crlf]X-Forwarded-Proto: https[crlf]X-Forwarded-Port: 443[crlf]Connection: keep-alive[crlf][crlf]
EOF
}

# Payloads spécifiques aux applications
generate_app_payloads() {
    # Netflix
    cat > "$PAYLOAD_DIR/netflix.txt" << EOF
[NETFLIX PAYLOADS]
GET http://[host_port]/ HTTP/1.1[crlf]
Host: www.netflix.com[crlf]
X-Online-Host: www.netflix.com[crlf]
X-Forward-Host: www.netflix.com[crlf]
Forward-Host: www.netflix.com[crlf]
Connection: keep-alive[crlf]
User-Agent: Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36[crlf]
Accept: */*[crlf]
Accept-Language: en-US,en;q=0.9[crlf]
Accept-Encoding: gzip, deflate[crlf]
[crlf]
EOF

    # YouTube
    cat > "$PAYLOAD_DIR/youtube.txt" << EOF
[YOUTUBE PAYLOADS]
GET http://[host_port]/ HTTP/1.1[crlf]
Host: www.youtube.com[crlf]
X-Online-Host: www.youtube.com[crlf]
X-Forward-Host: www.youtube.com[crlf]
Connection: Upgrade[crlf]
Upgrade: websocket[crlf]
User-Agent: Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36[crlf]
[crlf]
EOF

    # Facebook
    cat > "$PAYLOAD_DIR/facebook.txt" << EOF
[FACEBOOK PAYLOADS]
GET http://[host_port]/ HTTP/1.1[crlf]
Host: m.facebook.com[crlf]
X-Online-Host: m.facebook.com[crlf]
Connection: keep-alive[crlf]
User-Agent: Mozilla/5.0 (iPhone; CPU iPhone OS 14_0 like Mac OS X) AppleWebKit/605.1.15[crlf]
Accept: text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8[crlf]
Accept-Language: en-us[crlf]
[crlf]
EOF
}

# Payloads pour applications mobiles
generate_mobile_payloads() {
    # HTTP Injector
    cat > "$PAYLOAD_DIR/http-injector.hpi" << EOF
[CONFIG]
remote_host=$SERVER_IP
remote_port=443
http_method=GET
http_protocol=HTTPS
inject=yes
keep_alive=yes
split=yes
split_position=0

[PAYLOADS]
CONNECT [host_port] HTTP/1.1[crlf][crlf]GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]Connection: Keep-Alive[crlf]User-Agent: [ua][crlf][crlf]

GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]
EOF

    # KPN Tunnel
    cat > "$PAYLOAD_DIR/kpn-tunnel.kpn" << EOF
[KPN TUNNEL]
SERVER=$SERVER_IP
PORT=443
PROTOCOL=SSL

[PAYLOAD 1]
CONNECT [host_port] HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]Connection: keep-alive[crlf][crlf]

[PAYLOAD 2]
GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]
EOF
}

# Payloads avancés avec SNI
generate_sni_payloads() {
    cat > "$PAYLOAD_DIR/sni-payloads.txt" << EOF
# Payloads avec SNI Injection - $DATE

[SNI BASIC]
GET / HTTP/1.1[crlf]
Host: [host][crlf]
X-Forwarded-Host: [host][crlf]
X-Host: [host][crlf]
X-Forwarded-For: [host][crlf]
Connection: keep-alive[crlf]
SNI: [host][crlf]
[crlf]

[SNI WEBSOCKET]
GET ws://[host_port]/ HTTP/1.1[crlf]
Host: [host][crlf]
Upgrade: websocket[crlf]
Connection: Upgrade[crlf]
Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==[crlf]
Sec-WebSocket-Version: 13[crlf]
SNI: [host][crlf]
[crlf]

[SNI SSL]
CONNECT [host_port] HTTP/1.1[crlf]
Host: [host][crlf]
Proxy-Connection: keep-alive[crlf]
SNI: [host][crlf]
[crlf]
EOF
}

# Payloads externes (téléchargement)
download_external_payloads() {
    echo "📥 Téléchargement des payloads externes..."
    
    # Télécharger depuis GitHub
    wget -q -O "$PAYLOAD_DIR/external-1.txt" \
        https://raw.githubusercontent.com/payloadbox/ssh-brute-force-payloads/master/payloads.txt
    
    wget -q -O "$PAYLOAD_DIR/external-2.txt" \
        https://raw.githubusercontent.com/danielmiessler/SecLists/master/Discovery/Web-Content/burp-parameter-names.txt
    
    # Télécharger les payloads de contournement
    wget -q -O "$PAYLOAD_DIR/bypass.txt" \
        https://raw.githubusercontent.com/cujanovic/SSRF-Testing/master/payloads.txt
}

# Génération principale
main() {
    echo "🚀 Génération des payloads..."
    
    generate_isp_payloads
    generate_app_payloads
    generate_mobile_payloads
    generate_sni_payloads
    download_external_payloads
    
    # Compresser les payloads
    cd "$PAYLOAD_DIR"
    zip -r "payloads-$DATE.zip" *.txt *.hpi *.kpn 2>/dev/null
    
    echo "✅ Payloads générés dans: $PAYLOAD_DIR/"
    echo "📦 Archive: $PAYLOAD_DIR/payloads-$DATE.zip"
}

main