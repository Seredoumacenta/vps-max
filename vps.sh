#!/bin/bash
# ============================================================================
# 🐲 VPS-MX ULTIMATE SYSTEM v6.0
# Système complet avec terminal admin, génération auto payloads, SNI, et services
# ============================================================================

set -e
exec 2>&1

# Configuration globale
VERSION="6.0"
BANNER="serziam technologie"
AUTHOR="Serziam Tech Team"
OS_NAME=$(lsb_release -ds 2>/dev/null || echo "Ubuntu 20.04")
HOSTNAME=$(hostname)
PUBLIC_IP=$(curl -s ifconfig.me || hostname -I | awk '{print $1}')
SERVER_DOMAIN="vps-mx.serziam.tech"
ADMIN_EMAIL="admin@serziam.tech"

# Répertoires
BASE_DIR="/etc/vps-mx"
CONFIG_DIR="$BASE_DIR/config"
DATABASE_DIR="$BASE_DIR/database"
LOG_DIR="/var/log/vps-mx"
BACKUP_DIR="/root/vps-mx-backup"
SSL_DIR="/etc/ssl/serziam"
PAYLOADS_DIR="$BASE_DIR/payloads"
SNI_DIR="$BASE_DIR/sni"
CLIENTS_DIR="$BASE_DIR/clients"
SCRIPTS_DIR="$BASE_DIR/scripts"

# Ports par défaut
declare -A PORTS=(
    ["SSH"]="22"
    ["DROPBEAR"]="2222"
    ["SSL"]="443"
    ["WEBSOCKET"]="80"
    ["WEBSOCKET_SSL"]="443"
    ["OPENVPN"]="1194"
    ["OPENVPN_TCP"]="1195"
    ["SQUID"]="3128"
    ["SHADOWSOCKS"]="8388"
    ["V2RAY"]="8443"
    ["TROJAN"]="4433"
    ["WIREGUARD"]="51820"
    ["BADVPN"]="7300"
    ["SOCKS5"]="1080"
    ["SLOWDNS"]="53"
    ["XRAY"]="8444"
    ["MT_PROTO"]="443"
    ["SSH_WS"]="2082"
    ["SSH_SSL"]="443"
    ["SSH_WSS"]="443"
)

# Couleurs
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
PURPLE='\033[0;35m'
CYAN='\033[0;36m'
WHITE='\033[1;37m'
NC='\033[0m'
BOLD='\033[1m'

# Styles
LINE="${BLUE}══════════════════════════════════════════════════════════════════${NC}"
LINE2="${CYAN}──────────────────────────────────────────────────────────────────${NC}"

# ==================== FONCTIONS UTILITAIRES ====================
print_banner() {
    clear
    echo -e "${PURPLE}"
    cat << "EOF"
    ___    ____  ____    __    ____  ______   ___      ___   ___
   /   |  / __ \/ __ \  / /   / __ \/ ____/  /   |    /   | /   |
  / /| | / /_/ / /_/ / / /   / / / / __/    / /| |   / /| |/ /| |
 / ___ |/ ____/ ____/ / /___/ /_/ / /___   / ___ |  / ___ / ___ |
/_/  |_/_/   /_/     /_____/\____/_____/  /_/  |_| /_/  |_/_/  |_|

EOF
    echo -e "${NC}"
    echo -e "${CYAN}$LINE${NC}"
    echo -e "${WHITE}        🚀 $BANNER - VPS MX ULTIMATE SYSTEM v$VERSION${NC}"
    echo -e "${CYAN}$LINE${NC}"
    echo ""
}

print_status() { echo -e "${GREEN}[✓]${NC} $1"; }
print_error() { echo -e "${RED}[✗]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[!]${NC} $1"; }
print_info() { echo -e "${CYAN}[i]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCÈS]${NC} $1"; }
print_menu() { echo -e "${WHITE}[ $1 ]${NC} $2"; }

check_root() {
    if [ "$EUID" -ne 0 ]; then
        print_error "Ce script nécessite les privilèges root"
        exit 1
    fi
}

init_system() {
    print_banner
    print_info "Initialisation du système..."
    
    # Création des répertoires
    mkdir -p {$BASE_DIR,$CONFIG_DIR,$DATABASE_DIR,$LOG_DIR,$BACKUP_DIR,$SSL_DIR,$PAYLOADS_DIR,$SNI_DIR,$CLIENTS_DIR,$SCRIPTS_DIR}
    
    # Mise à jour système
    apt-get update > /dev/null 2>&1
    apt-get upgrade -y > /dev/null 2>&1
    
    # Installation des dépendances
    apt-get install -y \
        curl wget git build-essential net-tools dnsutils \
        jq bc python3 python3-pip openssl ufw fail2ban \
        htop iftop nload screen tmux zip unzip > /dev/null 2>&1
    
    # Configuration du hostname
    echo "$BANNER-VPS" > /etc/hostname
    hostnamectl set-hostname "$BANNER-VPS"
    
    # Configuration du banner
    cat > /etc/motd << EOF
╔══════════════════════════════════════════════════════╗
║                $BANNER - VPS MX SYSTEM               ║
║                 Administration Terminal              ║
║                Version: $VERSION                     ║
║                IP: $PUBLIC_IP                        ║
║                Date: $(date)                         ║
╚══════════════════════════════════════════════════════╝
EOF
    
    # Configuration SSH
    cat > /etc/ssh/sshd_config << EOF
Port 22
Protocol 2
PermitRootLogin yes
PasswordAuthentication yes
PermitEmptyPasswords no
ChallengeResponseAuthentication no
UsePAM yes
X11Forwarding no
PrintMotd yes
PrintLastLog yes
TCPKeepAlive yes
ClientAliveInterval 300
ClientAliveCountMax 2
MaxAuthTries 3
MaxSessions 10
AllowTcpForwarding yes
GatewayPorts yes
Subsystem sftp /usr/lib/openssh/sftp-server
Banner /etc/motd
EOF
    
    systemctl restart sshd
    
    # Configuration du pare-feu
    configure_firewall
    
    # Création de la base de données
    init_database
    
    print_success "Système initialisé avec succès"
    sleep 2
}

init_database() {
    cat > "$DATABASE_DIR/users.db" << EOF
# VPS-MX Users Database
# Format: username|password|expiry|limit|connections|status|created|last_login|bandwidth|protocols|payload|sni|port
EOF
    
    cat > "$DATABASE_DIR/services.db" << EOF
# Services Status Database
# Format: service|status|port|pid|config
EOF
    
    cat > "$DATABASE_DIR/payloads.db" << EOF
# Payloads Database
# Format: name|type|content|active|created
EOF
    
    cat > "$DATABASE_DIR/config.db" << EOF
# System Configuration
# Format: key|value
SERVER_IP|$PUBLIC_IP
SERVER_DOMAIN|$SERVER_DOMAIN
ADMIN_EMAIL|$ADMIN_EMAIL
VERSION|$VERSION
BANNER|$BANNER
EOF
}

configure_firewall() {
    print_info "Configuration du pare-feu..."
    
    ufw --force disable
    ufw --force reset
    
    ufw default deny incoming
    ufw default allow outgoing
    
    # Ouvrir les ports essentiels
    for port in 22 80 443 1194 2222 3128 8388 8443 4433 51820 7300 1080 53; do
        ufw allow $port/tcp
        ufw allow $port/udp 2>/dev/null || true
    done
    
    ufw --force enable
    
    print_success "Pare-feu configuré"
}

# ==================== SERVICES INSTALLATION ====================
install_all_services() {
    print_banner
    print_info "Installation de tous les services..."
    
    # Liste des services à installer
    services=(
        "install_openssh"
        "install_dropbear"
        "install_openvpn"
        "install_stunnel"
        "install_squid"
        "install_shadowsocks"
        "install_v2ray"
        "install_trojan"
        "install_wireguard"
        "install_badvpn"
        "install_websocket"
        "install_xray"
        "install_mtproto"
        "install_slowdns"
        "install_socks5"
    )
    
    for service in "${services[@]}"; do
        $service
        sleep 1
    done
    
    print_success "Tous les services ont été installés"
    sleep 2
}

install_openssh() {
    print_info "Installation d'OpenSSH..."
    
    apt-get install -y openssh-server
    
    # Configuration avancée
    cat >> /etc/ssh/sshd_config << EOF
# Configuration VPS-MX
AllowUsers root
ClientAliveInterval 60
ClientAliveCountMax 3
TCPKeepAlive yes
Compression yes
Ciphers chacha20-poly1305@openssh.com,aes256-gcm@openssh.com,aes128-gcm@openssh.com
MACs hmac-sha2-512-etm@openssh.com,hmac-sha2-256-etm@openssh.com
KexAlgorithms curve25519-sha256@libssh.org
HostKeyAlgorithms ssh-ed25519,ssh-rsa
EOF
    
    systemctl restart sshd
    update_service_db "OpenSSH" "active" "22" "$(pidof sshd)"
    
    print_success "OpenSSH installé sur le port 22"
}

install_stunnel() {
    print_info "Installation de Stunnel (SSL/TLS)..."
    
    apt-get install -y stunnel4
    
    # Génération des certificats
    mkdir -p /etc/stunnel
    openssl req -new -newkey rsa:4096 -days 3650 -nodes -x509 \
        -subj "/C=FR/ST=Paris/L=Paris/O=$BANNER/CN=$SERVER_DOMAIN" \
        -keyout /etc/stunnel/stunnel.key \
        -out /etc/stunnel/stunnel.crt
    
    cat > /etc/stunnel/stunnel.conf << EOF
cert = /etc/stunnel/stunnel.crt
key = /etc/stunnel/stunnel.key
socket = l:TCP_NODELAY=1
socket = r:TCP_NODELAY=1
verify = 2
CAfile = /etc/stunnel/stunnel.crt
TIMEOUTclose = 0

[ssh-ssl]
accept = 443
connect = 127.0.0.1:22
protocol = socks

[openvpn-ssl]
accept = 4443
connect = 127.0.0.1:1194

[dropbear-ssl]
accept = 4444
connect = 127.0.0.1:2222

[websocket-ssl]
accept = 4445
connect = 127.0.0.1:80
EOF
    
    systemctl restart stunnel4
    update_service_db "Stunnel" "active" "443,4443,4444,4445" "$(pidof stunnel4)"
    
    print_success "Stunnel installé sur les ports 443, 4443, 4444, 4445"
}

install_websocket() {
    print_info "Installation du serveur WebSocket..."
    
    # Installer Node.js
    curl -fsSL https://deb.nodesource.com/setup_18.x | bash -
    apt-get install -y nodejs
    
    # Créer le serveur WebSocket
    mkdir -p /opt/websocket-server
    cat > /opt/websocket-server/server.js << 'EOF'
const WebSocket = require('ws');
const http = require('http');
const net = require('net');
const fs = require('fs');

const server = http.createServer((req, res) => {
    res.writeHead(200, { 'Content-Type': 'text/plain' });
    res.end('VPS-MX WebSocket Server\n');
});

const wss = new WebSocket.Server({ server, path: '/ws' });

wss.on('connection', (ws, req) => {
    console.log('New WebSocket connection:', req.socket.remoteAddress);
    
    const sshSocket = net.connect(22, '127.0.0.1', () => {
        console.log('Connected to SSH server');
    });
    
    ws.on('message', (message) => {
        sshSocket.write(message);
    });
    
    sshSocket.on('data', (data) => {
        ws.send(data);
    });
    
    ws.on('close', () => {
        sshSocket.end();
    });
    
    sshSocket.on('close', () => {
        ws.close();
    });
    
    ws.on('error', (err) => {
        console.error('WebSocket error:', err);
        sshSocket.end();
    });
    
    sshSocket.on('error', (err) => {
        console.error('SSH socket error:', err);
        ws.close();
    });
});

server.listen(80, () => {
    console.log('WebSocket server listening on port 80');
});

console.log('VPS-MX WebSocket Server started');
EOF
    
    # Démarrer le service
    cat > /etc/systemd/system/websocket.service << EOF
[Unit]
Description=VPS-MX WebSocket Server
After=network.target

[Service]
Type=simple
User=root
WorkingDirectory=/opt/websocket-server
ExecStart=/usr/bin/node /opt/websocket-server/server.js
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF
    
    cd /opt/websocket-server
    npm init -y > /dev/null 2>&1
    npm install ws > /dev/null 2>&1
    
    systemctl daemon-reload
    systemctl enable websocket
    systemctl start websocket
    
    update_service_db "WebSocket" "active" "80" "$(pidof node)"
    
    print_success "Serveur WebSocket installé sur le port 80"
}

install_v2ray() {
    print_info "Installation de V2Ray..."
    
    bash <(curl -L https://raw.githubusercontent.com/v2fly/fhs-install-v2ray/master/install-release.sh) > /dev/null 2>&1
    
    # Génération UUID
    UUID=$(cat /proc/sys/kernel/random/uuid)
    
    # Configuration V2Ray
    cat > /usr/local/etc/v2ray/config.json << EOF
{
  "log": {
    "access": "/var/log/v2ray/access.log",
    "error": "/var/log/v2ray/error.log",
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": 8443,
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "$UUID",
            "alterId": 64,
            "security": "auto"
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": {
          "path": "/v2ray"
        },
        "security": "tls",
        "tlsSettings": {
          "certificates": [
            {
              "certificateFile": "/etc/ssl/serziam/cert.pem",
              "keyFile": "/etc/ssl/serziam/key.pem"
            }
          ]
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    }
  ]
}
EOF
    
    systemctl enable v2ray
    systemctl start v2ray
    
    update_service_db "V2Ray" "active" "8443" "$(pidof v2ray)"
    
    print_success "V2Ray installé sur le port 8443 (UUID: $UUID)"
}

install_xray() {
    print_info "Installation de XRay..."
    
    bash -c "$(curl -L https://github.com/XTLS/Xray-install/raw/main/install-release.sh)" @ install > /dev/null 2>&1
    
    # Génération UUID
    XRAY_UUID=$(cat /proc/sys/kernel/random/uuid)
    
    cat > /usr/local/etc/xray/config.json << EOF
{
  "log": {
    "loglevel": "warning"
  },
  "inbounds": [
    {
      "port": 8444,
      "protocol": "vless",
      "settings": {
        "clients": [
          {
            "id": "$XRAY_UUID",
            "flow": "xtls-rprx-direct"
          }
        ],
        "decryption": "none"
      },
      "streamSettings": {
        "network": "tcp",
        "security": "xtls",
        "xtlsSettings": {
          "certificates": [
            {
              "certificateFile": "/etc/ssl/serziam/cert.pem",
              "keyFile": "/etc/ssl/serziam/key.pem"
            }
          ]
        }
      }
    },
    {
      "port": 8080,
      "protocol": "vmess",
      "settings": {
        "clients": [
          {
            "id": "$XRAY_UUID"
          }
        ]
      },
      "streamSettings": {
        "network": "ws",
        "wsSettings": {
          "path": "/xray"
        }
      }
    }
  ],
  "outbounds": [
    {
      "protocol": "freedom",
      "settings": {}
    }
  ]
}
EOF
    
    systemctl enable xray
    systemctl start xray
    
    update_service_db "XRay" "active" "8444,8080" "$(pidof xray)"
    
    print_success "XRay installé (VLESS: 8444, VMess: 8080)"
}

# ==================== PAYLOADS & SNI MANAGEMENT ====================
generate_payloads() {
    print_info "Génération des payloads..."
    
    # Payloads HTTP
    cat > "$PAYLOADS_DIR/http.txt" << EOF
# Payloads HTTP pour contournement
# Generated by $BANNER - $(date)

[connection]
Host: m.facebook.com
User-Agent: Mozilla/5.0 (Linux; Android 10; SM-G973F) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/91.0.4472.120 Mobile Safari/537.36
Accept: text/html,application/xhtml+xml,application/xml;q=0.9,image/webp,*/*;q=0.8
Accept-Language: fr-FR,fr;q=0.9,en-US;q=0.8,en;q=0.7
Accept-Encoding: gzip, deflate, br
Connection: keep-alive
Upgrade-Insecure-Requests: 1
Cache-Control: max-age=0

[split]
GET http://[host_port] [protocol][crlf]Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]

[raw]
CONNECT [host_port] HTTP/1.1[crlf][crlf]GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]X-Forwarded-For: [host][crlf]Connection: Keep-Alive[crlf]User-Agent: [ua][crlf][crlf]

[netflix]
GET http://[host_port] HTTP/1.1[crlf]Host: netflix.com[crlf]X-Online-Host: netflix.com[crlf]X-Forward-Host: netflix.com[crlf]Connection: Keep-Alive[crlf][crlf]

[youtube]
GET http://[host_port] HTTP/1.1[crlf]Host: youtube.com[crlf]X-Online-Host: youtube.com[crlf]X-Forward-Host: youtube.com[crlf]Connection: Keep-Alive[crlf][crlf]
EOF
    
    # Payloads pour HTTP Injector
    cat > "$PAYLOADS_DIR/http-injector.txt" << EOF
# HTTP Injector Payloads
# Server: $PUBLIC_IP
# Date: $(date)

[CONFIG]
remote_host=$PUBLIC_IP
remote_port=443
http_method=GET
http_protocol=HTTPS
inject=yes
keep_alive=yes

[PAYLOADS]
CONNECT [host_port] HTTP/1.1[crlf][crlf]GET http://[host_port] HTTP/1.1[crlf]Host: m.facebook.com[crlf]X-Online-Host: m.facebook.com[crlf]X-Forward-Host: m.facebook.com[crlf]Connection: Keep-Alive[crlf]User-Agent: [ua][crlf][crlf]

GET http://[host_port] HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]

GET http://[host_port] HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]Forward-Host: [host][crlf]Connection: Keep-Alive[crlf]User-Agent: [ua][crlf][crlf]
EOF
    
    # Payloads pour KPN Tunnel
    cat > "$PAYLOADS_DIR/kpn-tunnel.txt" << EOF
[KPN TUNNEL PAYLOADS]
SERVER: $PUBLIC_IP
PORT: 443
METHOD: SSL/TLS

[PAYLOAD 1]
CONNECT [host_port]@HTTP/1.1 200 OK[crlf]GET http://[host_port]/ HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]Connection: Keep-Alive[crlf][crlf]

[PAYLOAD 2]
GET http://[host_port] HTTP/1.1[crlf]Host: [host][crlf]X-Online-Host: [host][crlf]X-Forward-Host: [host][crlf]Connection: Upgrade[crlf]Upgrade: websocket[crlf][crlf]

[PAYLOAD 3 - NETFLIX]
GET http://[host_port] HTTP/1.1[crlf]Host: www.netflix.com[crlf]X-Online-Host: www.netflix.com[crlf]X-Forward-Host: www.netflix.com[crlf]Connection: Keep-Alive[crlf][crlf]
EOF
    
    # Payloads pour OpenVPN
    cat > "$PAYLOADS_DIR/openvpn.txt" << EOF
# OpenVPN Config with Payload Injection
# Server: $PUBLIC_IP
# Port: 443

client
dev tun
proto tcp-client
remote $PUBLIC_IP 443
resolv-retry infinite
nobind
persist-key
persist-tun
auth-user-pass
comp-lzo
verb 3

# HTTP Proxy Payload
http-proxy $PUBLIC_IP 8080
http-proxy-option EXT1 "Host: [host]"
http-proxy-option EXT1 "X-Online-Host: [host]"
http-proxy-option EXT1 "X-Forward-Host: [host]"
http-proxy-option EXT1 "Connection: keep-alive"

<ca>
-----BEGIN CERTIFICATE-----
[YOUR CERTIFICATE HERE]
-----END CERTIFICATE-----
</ca>
EOF
    
    # Enregistrer dans la base de données
    echo "http|HTTP|$(cat $PAYLOADS_DIR/http.txt | base64 -w0)|active|$(date)" >> "$DATABASE_DIR/payloads.db"
    echo "http-injector|HTTP Injector|$(cat $PAYLOADS_DIR/http-injector.txt | base64 -w0)|active|$(date)" >> "$DATABASE_DIR/payloads.db"
    echo "kpn-tunnel|KPN Tunnel|$(cat $PAYLOADS_DIR/kpn-tunnel.txt | base64 -w0)|active|$(date)" >> "$DATABASE_DIR/payloads.db"
    echo "openvpn|OpenVPN|$(cat $PAYLOADS_DIR/openvpn.txt | base64 -w0)|active|$(date)" >> "$DATABASE_DIR/payloads.db"
    
    print_success "Payloads générés dans $PAYLOADS_DIR/"
}

generate_sni() {
    print_info "Génération des configurations SNI..."
    
    # Liste des SNI populaires
    SNI_LIST=(
        "www.netflix.com"
        "netflix.com"
        "www.youtube.com"
        "youtube.com"
        "www.facebook.com"
        "facebook.com"
        "www.google.com"
        "google.com"
        "www.instagram.com"
        "instagram.com"
        "www.whatsapp.com"
        "whatsapp.com"
        "www.tiktok.com"
        "tiktok.com"
        "www.amazon.com"
        "amazon.com"
        "www.twitter.com"
        "twitter.com"
        "www.microsoft.com"
        "microsoft.com"
        "www.apple.com"
        "apple.com"
        "www.cloudflare.com"
        "cloudflare.com"
        "www.akamai.com"
        "akamai.com"
        "www.fastly.com"
        "fastly.com"
    )
    
    # Générer fichier SNI pour HAProxy
    cat > "$SNI_DIR/haproxy-sni.cfg" << EOF
# HAProxy SNI Configuration
# Generated by $BANNER - $(date)

global
    daemon
    maxconn 2000

defaults
    mode tcp
    timeout connect 5s
    timeout client 30s
    timeout server 30s

frontend sni_frontend
    bind *:443
    mode tcp
    tcp-request inspect-delay 5s
    tcp-request content accept if { req_ssl_hello_type 1 }
    
    # SNI Routing
EOF
    
    for sni in "${SNI_LIST[@]}"; do
        echo "    use_backend ssl_backend if { req_ssl_sni -i $sni }" >> "$SNI_DIR/haproxy-sni.cfg"
    done
    
    cat >> "$SNI_DIR/haproxy-sni.cfg" << EOF

backend ssl_backend
    mode tcp
    server ssl_server 127.0.0.1:443 check
EOF
    
    # Générer fichier SNI pour Nginx
    cat > "$SNI_DIR/nginx-sni.conf" << EOF
# Nginx SNI Configuration
# Generated by $BANNER - $(date)

server {
    listen 443 ssl;
    server_name $SERVER_DOMAIN;
    
    ssl_certificate /etc/ssl/serziam/cert.pem;
    ssl_certificate_key /etc/ssl/serziam/key.pem;
    
    # SNI passthrough
    ssl_preread on;
    
    location / {
        proxy_pass https://127.0.0.1:443;
        proxy_ssl_name \$ssl_preread_server_name;
        proxy_ssl_server_name on;
    }
}

# Additional SNI hosts
EOF
    
    for sni in "${SNI_LIST[@]}"; do
        cat >> "$SNI_DIR/nginx-sni.conf" << EOF
server {
    listen 443 ssl;
    server_name $sni;
    ssl_certificate /etc/ssl/serziam/cert.pem;
    ssl_certificate_key /etc/ssl/serziam/key.pem;
    return 301 https://$SERVER_DOMAIN\$request_uri;
}
EOF
    done
    
    # Générer script d'application SNI
    cat > "$SCRIPTS_DIR/apply-sni.sh" << 'EOF'
#!/bin/bash
# Script d'application SNI

echo "Applying SNI configuration..."

# Backup original configs
cp /etc/haproxy/haproxy.cfg /etc/haproxy/haproxy.cfg.backup
cp /etc/nginx/nginx.conf /etc/nginx/nginx.conf.backup

# Apply HAProxy SNI
if [ -f /etc/vps-mx/sni/haproxy-sni.cfg ]; then
    cat /etc/vps-mx/sni/haproxy-sni.cfg >> /etc/haproxy/haproxy.cfg
    systemctl restart haproxy
    echo "HAProxy SNI configuration applied"
fi

# Apply Nginx SNI
if [ -f /etc/vps-mx/sni/nginx-sni.conf ]; then
    cp /etc/vps-mx/sni/nginx-sni.conf /etc/nginx/sites-available/sni.conf
    ln -sf /etc/nginx/sites-available/sni.conf /etc/nginx/sites-enabled/
    nginx -t && systemctl reload nginx
    echo "Nginx SNI configuration applied"
fi

echo "SNI configuration completed successfully"
EOF
    
    chmod +x "$SCRIPTS_DIR/apply-sni.sh"
    
    print_success "Configurations SNI générées dans $SNI_DIR/"
}

# ==================== USER MANAGEMENT ====================
create_user() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}👤 CRÉATION D'UTILISATEUR${NC}"
    echo -e "$LINE"
    echo ""
    
    read -p "Nom d'utilisateur: " username
    read -sp "Mot de passe (laisser vide pour générer): " password
    echo
    
    if [ -z "$password" ]; then
        password=$(tr -dc A-Za-z0-9 < /dev/urandom | head -c 12)
        echo -e "${GREEN}Mot de passe généré: $password${NC}"
    fi
    
    echo ""
    echo "Options d'expiration:"
    echo "  1. 1 jour"
    echo "  2. 7 jours"
    echo "  3. 30 jours"
    echo "  4. 90 jours"
    echo "  5. 365 jours"
    echo "  6. Jamais"
    read -p "Choisir [1-6]: " expiry_choice
    
    case $expiry_choice in
        1) expiry=$(date -d "+1 day" "+%Y-%m-%d") ;;
        2) expiry=$(date -d "+7 days" "+%Y-%m-%d") ;;
        3) expiry=$(date -d "+30 days" "+%Y-%m-%d") ;;
        4) expiry=$(date -d "+90 days" "+%Y-%m-%d") ;;
        5) expiry=$(date -d "+365 days" "+%Y-%m-%d") ;;
        6) expiry="never" ;;
        *) expiry=$(date -d "+30 days" "+%Y-%m-%d") ;;
    esac
    
    read -p "Limite de connexion [1-10]: " limit
    limit=${limit:-3}
    
    # Générer SNI personnalisé
    user_sni="${username}.${SERVER_DOMAIN}"
    
    # Générer payload personnalisé
    user_payload="custom-${username}-$(date +%s)"
    
    # Protocoles disponibles
    echo ""
    echo "Sélectionner les protocoles:"
    echo "  1. SSH (22)"
    echo "  2. SSL/TLS (443)"
    echo "  3. WebSocket (80)"
    echo "  4. OpenVPN (1194)"
    echo "  5. V2Ray (8443)"
    echo "  6. Trojan (4433)"
    echo "  7. Tous"
    read -p "Choisir [1-7]: " proto_choice
    
    case $proto_choice in
        1) protocols="ssh" ;;
        2) protocols="ssl" ;;
        3) protocols="websocket" ;;
        4) protocols="openvpn" ;;
        5) protocols="v2ray" ;;
        6) protocols="trojan" ;;
        7) protocols="ssh,ssl,websocket,openvpn,v2ray,trojan" ;;
        *) protocols="ssh,ssl" ;;
    esac
    
    # Créer l'utilisateur système
    useradd -m -s /bin/false "$username" 2>/dev/null || true
    echo "$username:$password" | chpasswd
    
    # Enregistrer dans la base de données
    created=$(date "+%Y-%m-%d %H:%M:%S")
    echo "$username|$password|$expiry|$limit|0|active|$created||0|$protocols|$user_payload|$user_sni|22,443,80" >> "$DATABASE_DIR/users.db"
    
    # Générer les configurations
    generate_user_config "$username" "$password" "$protocols" "$user_sni"
    
    # Afficher le résumé
    echo ""
    echo -e "$LINE"
    echo -e "${GREEN}✅ UTILISATEUR CRÉÉ AVEC SUCCÈS${NC}"
    echo -e "$LINE"
    echo -e "Utilisateur: $username"
    echo -e "Mot de passe: $password"
    echo -e "Expiration: $expiry"
    echo -e "SNI: $user_sni"
    echo -e "Protocoles: $protocols"
    echo -e "Configs: $CLIENTS_DIR/$username/"
    echo ""
    
    read -p "Appuyez sur Entrée pour continuer..."
}

generate_user_config() {
    local username=$1
    local password=$2
    local protocols=$3
    local sni=$4
    
    user_dir="$CLIENTS_DIR/$username"
    mkdir -p "$user_dir"
    
    # Fichier de configuration principal
    cat > "$user_dir/config.txt" << EOF
=== CONFIGURATION VPS-MX ===
Utilisateur: $username
Mot de passe: $password
Serveur: $PUBLIC_IP
SNI: $sni
Date: $(date)

=== PORTS ===
SSH: 22
SSL/TLS: 443
WebSocket: 80
OpenVPN: 1194
V2Ray: 8443
Trojan: 4433

=== APPLICATIONS RECOMMANDÉES ===
Android: HTTP Injector, V2RayNG
iOS: Shadowrocket, Streisand
Windows: OpenVPN, Nekoray
Linux: OpenVPN, WireGuard
EOF
    
    # Configuration SSH
    cat > "$user_dir/ssh.txt" << EOF
Host: $PUBLIC_IP
Port: 22
Username: $username
Password: $password

Commande:
ssh $username@$PUBLIC_IP
EOF
    
    # Configuration SSL/TLS
    cat > "$user_dir/ssl.txt" << EOF
[SSL/TLS Configuration]
Server: $PUBLIC_IP
Port: 443
Username: $username
Password: $password
SNI: $sni

[OpenVPN Config]
client
dev tun
proto tcp-client
remote $PUBLIC_IP 443
resolv-retry infinite
nobind
persist-key
persist-tun
remote-cert-tls server
auth-user-pass
comp-lzo
verb 3
EOF
    
    # Configuration WebSocket
    cat > "$user_dir/websocket.txt" << EOF
[WebSocket Configuration]
URL: ws://$PUBLIC_IP:80/ws
URL TLS: wss://$PUBLIC_IP:443/ws
Username: $username
Password: $password
SNI: $sni

[HTTP Injector]
CONFIG]
server: $PUBLIC_IP
port: 80
username: $username
password: $password
path: /ws
EOF
    
    # Script d'installation
    cat > "$user_dir/install.sh" << 'EOF'
#!/bin/bash
echo "=== VPS-MX Auto Installer ==="
echo "User: $1"
echo "Server: $2"

# Auto-detect OS and install
if [[ "$OSTYPE" == "linux-gnu"* ]]; then
    echo "Linux detected"
    # Install OpenVPN
    apt-get install openvpn -y
elif [[ "$OSTYPE" == "darwin"* ]]; then
    echo "macOS detected"
    # Install Tunnelblick
    brew install tunnelblick
fi
EOF
    chmod +x "$user_dir/install.sh"
    
    print_success "Configurations générées dans $user_dir/"
}

# ==================== ADMIN TERMINAL INTERFACE ====================
admin_terminal() {
    while true; do
        print_banner
        show_system_status
        
        echo -e "$LINE"
        echo -e "${WHITE}📱 TERMINAL ADMINISTRATION - $BANNER${NC}"
        echo -e "$LINE"
        echo ""
        
        # Menu principal
        echo -e "${CYAN}[ GESTION SYSTÈME ]${NC}"
        echo -e "   ${WHITE}1.${NC} Afficher statut services"
        echo -e "   ${WHITE}2.${NC} Redémarrer tous services"
        echo -e "   ${WHITE}3.${NC} Vérifier logs système"
        echo -e "   ${WHITE}4.${NC} Sauvegarder configuration"
        echo -e "   ${WHITE}5.${NC} Restaurer configuration"
        echo ""
        
        echo -e "${CYAN}[ GESTION UTILISATEURS ]${NC}"
        echo -e "   ${WHITE}6.${NC} Créer utilisateur"
        echo -e "   ${WHITE}7.${NC} Supprimer utilisateur"
        echo -e "   ${WHITE}8.${NC} Lister utilisateurs"
        echo -e "   ${WHITE}9.${NC} Modifier utilisateur"
        echo -e "   ${WHITE}10.${NC} Voir utilisateurs connectés"
        echo ""
        
        echo -e "${CYAN}[ SERVICES & PORTS ]${NC}"
        echo -e "   ${WHITE}11.${NC} Installer tous services"
        echo -e "   ${WHITE}12.${NC} Désinstaller service"
        echo -e "   ${WHITE}13.${NC} Ouvrir/fermer ports"
        echo -e "   ${WHITE}14.${NC} Configurer SNI"
        echo -e "   ${WHITE}15.${NC} Générer payloads"
        echo ""
        
        echo -e "${CYAN}[ RÉSEAU & SÉCURITÉ ]${NC}"
        echo -e "   ${WHITE}16.${NC} Configurer pare-feu"
        echo -e "   ${WHITE}17.${NC} Voir trafic réseau"
        echo -e "   ${WHITE}18.${NC} Optimiser réseau"
        echo -e "   ${WHITE}19.${NC} Scanner ports"
        echo -e "   ${WHITE}20.${NC} Tester connectivité"
        echo ""
        
        echo -e "${CYAN}[ MONITORING ]${NC}"
        echo -e "   ${WHITE}21.${NC} Surveillance temps réel"
        echo -e "   ${WHITE}22.${NC} Voir statistiques"
        echo -e "   ${WHITE}23.${NC} Générer rapport"
        echo -e "   ${WHITE}24.${NC} Alertes système"
        echo ""
        
        echo -e "${CYAN}[ AVANCÉ ]${NC}"
        echo -e "   ${WHITE}25.${NC} Éditer configuration"
        echo -e "   ${WHITE}26.${NC} Exécuter commande shell"
        echo -e "   ${WHITE}27.${NC} Mettre à jour système"
        echo -e "   ${WHITE}28.${NC} Redémarrer serveur"
        echo -e "   ${WHITE}29.${NC} Quitter"
        echo ""
        
        echo -e "$LINE"
        read -p "Votre choix [1-29]: " choice
        
        case $choice in
            1) show_services_status ;;
            2) restart_all_services ;;
            3) show_system_logs ;;
            4) backup_config ;;
            5) restore_config ;;
            6) create_user ;;
            7) delete_user ;;
            8) list_users ;;
            9) modify_user ;;
            10) show_connected_users ;;
            11) install_all_services ;;
            12) uninstall_service ;;
            13) manage_ports ;;
            14) configure_sni ;;
            15) generate_payloads ;;
            16) configure_firewall_menu ;;
            17) show_network_traffic ;;
            18) optimize_network ;;
            19) scan_ports ;;
            20) test_connectivity ;;
            21) realtime_monitor ;;
            22) show_statistics ;;
            23) generate_report ;;
            24) system_alerts ;;
            25) edit_config ;;
            26) shell_command ;;
            27) update_system ;;
            28) reboot_server ;;
            29) exit 0 ;;
            *) print_error "Choix invalide" ;;
        esac
        
        echo ""
        read -p "Appuyez sur Entrée pour continuer..."
    done
}

show_system_status() {
    echo -e "${WHITE}⚙️  STATUT SYSTÈME${NC}"
    echo -e "$LINE2"
    
    # CPU
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
    echo -e "CPU: ${cpu_usage}%"
    
    # Mémoire
    mem_total=$(free -m | awk '/^Mem:/{print $2}')
    mem_used=$(free -m | awk '/^Mem:/{print $3}')
    mem_percent=$((mem_used * 100 / mem_total))
    echo -e "RAM: ${mem_used}MB/${mem_total}MB (${mem_percent}%)"
    
    # Disque
    disk_usage=$(df -h / | awk 'NR==2{print $5}')
    echo -e "Disque: $disk_usage utilisés"
    
    # Uptime
    uptime=$(uptime -p | sed 's/up //')
    echo -e "Uptime: $uptime"
    
    # IP
    echo -e "IP: $PUBLIC_IP"
    
    # Utilisateurs connectés
    users_count=$(who | wc -l)
    echo -e "Utilisateurs: $users_count connectés"
    
    echo ""
}

show_services_status() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}🛠️  STATUT DES SERVICES${NC}"
    echo -e "$LINE"
    echo ""
    
    services=("sshd" "dropbear" "stunnel4" "openvpn" "squid" "v2ray" "xray" "websocket" "nginx" "haproxy")
    
    for service in "${services[@]}"; do
        if systemctl is-active --quiet "$service" 2>/dev/null; then
            status="${GREEN}ACTIF${NC}"
            pid=$(systemctl show -p MainPID "$service" 2>/dev/null | cut -d= -f2)
            port=$(ss -tulpn | grep "$pid" | awk '{print $5}' | cut -d: -f2 | head -1)
        else
            status="${RED}INACTIF${NC}"
            pid="N/A"
            port="N/A"
        fi
        
        printf "  %-15s %-20s %-10s %s\n" "$service" "$status" "PID: $pid" "Port: $port"
    done
    
    echo ""
    echo -e "$LINE2"
    echo -e "${WHITE}📊 STATISTIQUES:${NC}"
    echo -e "  Services actifs: $(systemctl list-units --type=service --state=running | wc -l)"
    echo -e "  Ports ouverts: $(ss -tuln | grep -c LISTEN)"
    echo -e "  Connexions: $(ss -tun | grep -c ESTAB)"
}

restart_all_services() {
    print_info "Redémarrage de tous les services..."
    
    services=("sshd" "dropbear" "stunnel4" "openvpn" "squid" "v2ray" "xray" "websocket" "nginx")
    
    for service in "${services[@]}"; do
        if systemctl is-enabled "$service" 2>/dev/null; then
            systemctl restart "$service" 2>/dev/null && \
            echo -e "  ${GREEN}✓${NC} $service redémarré" || \
            echo -e "  ${RED}✗${NC} $service échec"
        fi
    done
    
    print_success "Services redémarrés"
}

show_connected_users() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}👥 UTILISATEURS CONNECTÉS${NC}"
    echo -e "$LINE"
    echo ""
    
    echo -e "${CYAN}[SSH Connections]${NC}"
    echo -e "$LINE2"
    who | while read user line; do
        ip=$(echo $line | awk '{print $5}' | sed 's/(//;s/)//')
        time=$(echo $line | awk '{print $3, $4}')
        echo -e "  ${GREEN}●${NC} $user - $ip - $time"
    done
    
    echo ""
    echo -e "${CYAN}[OpenVPN Connections]${NC}"
    echo -e "$LINE2"
    if [ -f /etc/openvpn/server/openvpn-status.log ]; then
        grep CLIENT_LIST /etc/openvpn/server/openvpn-status.log | while read line; do
            user=$(echo $line | awk '{print $2}')
            ip=$(echo $line | awk '{print $3}')
            bytes=$(echo $line | awk '{print $5,$6}')
            echo -e "  ${GREEN}●${NC} $user - $ip - $bytes"
        done
    else
        echo "  Aucune connexion OpenVPN"
    fi
    
    echo ""
    echo -e "${CYAN}[Total]${NC}"
    echo -e "$LINE2"
    echo -e "  SSH: $(who | wc -l) utilisateurs"
    echo -e "  OpenVPN: $(grep -c CLIENT_LIST /etc/openvpn/server/openvpn-status.log 2>/dev/null || echo 0) utilisateurs"
    echo -e "  Total: $(( $(who | wc -l) + $(grep -c CLIENT_LIST /etc/openvpn/server/openvpn-status.log 2>/dev/null || echo 0) ))"
}

configure_sni() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}🔧 CONFIGURATION SNI${NC}"
    echo -e "$LINE"
    echo ""
    
    echo "Options SNI:"
    echo "  1. Générer nouvelles configurations SNI"
    echo "  2. Appliquer configuration SNI"
    echo "  3. Voir configuration actuelle"
    echo "  4. Ajouter SNI personnalisé"
    echo "  5. Supprimer SNI"
    echo ""
    
    read -p "Choix [1-5]: " choice
    
    case $choice in
        1)
            generate_sni
            print_success "Configurations SNI générées"
            ;;
        2)
            bash "$SCRIPTS_DIR/apply-sni.sh"
            ;;
        3)
            echo -e "${CYAN}[HAProxy SNI Config]${NC}"
            cat "$SNI_DIR/haproxy-sni.cfg" 2>/dev/null || echo "Fichier non trouvé"
            echo ""
            echo -e "${CYAN}[Nginx SNI Config]${NC}"
            cat "$SNI_DIR/nginx-sni.conf" 2>/dev/null | head -50
            ;;
        4)
            read -p "Entrez le SNI (ex: netflix.com): " custom_sni
            echo "$custom_sni" >> "$SNI_DIR/custom-sni.txt"
            print_success "SNI $custom_sni ajouté"
            ;;
        5)
            echo "SNI disponibles:"
            cat "$SNI_DIR/custom-sni.txt" 2>/dev/null || echo "Aucun SNI personnalisé"
            read -p "SNI à supprimer: " sni_to_delete
            sed -i "/^$sni_to_delete$/d" "$SNI_DIR/custom-sni.txt"
            print_success "SNI $sni_to_delete supprimé"
            ;;
    esac
}

manage_ports() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}🔌 GESTION DES PORTS${NC}"
    echo -e "$LINE"
    echo ""
    
    echo "Ports actuellement ouverts:"
    echo -e "$LINE2"
    ss -tulpn | grep LISTEN | while read line; do
        port=$(echo $line | awk '{print $5}' | rev | cut -d: -f1 | rev)
        service=$(echo $line | awk '{print $7}' | cut -d'"' -f2)
        echo -e "  ${GREEN}✓${NC} Port $port: $service"
    done
    
    echo ""
    echo "Actions:"
    echo "  1. Ouvrir un port"
    echo "  2. Fermer un port"
    echo "  3. Scanner les ports"
    echo "  4. Vérifier port spécifique"
    echo ""
    
    read -p "Choix [1-4]: " choice
    
    case $choice in
        1)
            read -p "Port à ouvrir: " port
            read -p "Protocole (tcp/udp): " proto
            ufw allow $port/$proto
            print_success "Port $port/$proto ouvert"
            ;;
        2)
            read -p "Port à fermer: " port
            ufw delete allow $port/tcp
            ufw delete allow $port/udp 2>/dev/null || true
            print_success "Port $port fermé"
            ;;
        3)
            read -p "Plage de ports (ex: 1-1000): " range
            print_info "Scan en cours..."
            nc -z -v $PUBLIC_IP $range 2>&1 | grep succeeded
            ;;
        4)
            read -p "Port à vérifier: " port
            if nc -z $PUBLIC_IP $port 2>/dev/null; then
                print_success "Port $port est ouvert"
            else
                print_error "Port $port est fermé"
            fi
            ;;
    esac
}

realtime_monitor() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}📊 SURVEILLANCE TEMPS RÉEL${NC}"
    echo -e "$LINE"
    echo ""
    
    echo "Options de surveillance:"
    echo "  1. Surveillance réseau (iftop)"
    echo "  2. Surveillance CPU/Mémoire (htop)"
    echo "  3. Surveillance trafic (nload)"
    echo "  4. Surveillance logs (tail -f)"
    echo "  5. Surveillance services"
    echo ""
    
    read -p "Choix [1-5]: " choice
    
    case $choice in
        1) iftop -i $(ip route | grep default | awk '{print $5}') ;;
        2) htop ;;
        3) nload ;;
        4) tail -f /var/log/vps-mx/*.log 2>/dev/null || tail -f /var/log/syslog ;;
        5) watch -n 1 "systemctl list-units --type=service --state=running | head -20" ;;
    esac
}

shell_command() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}💻 EXÉCUTER COMMANDE SHELL${NC}"
    echo -e "$LINE"
    echo ""
    
    echo "Commandes disponibles:"
    echo "  1. Vérifier espace disque"
    echo "  2. Vérifier mémoire"
    echo "  3. Vérifier processus"
    echo "  4. Vérifier connexions"
    echo "  5. Commande personnalisée"
    echo ""
    
    read -p "Choix [1-5]: " choice
    
    case $choice in
        1) df -h ;;
        2) free -h ;;
        3) ps aux --sort=-%mem | head -20 ;;
        4) ss -tun ;;
        5)
            read -p "Entrez votre commande: " cmd
            echo ""
            eval $cmd
            ;;
    esac
}

update_system() {
    print_banner
    echo -e "$LINE"
    echo -e "${WHITE}🔄 MISE À JOUR DU SYSTÈME${NC}"
    echo -e "$LINE"
    echo ""
    
    echo "Options de mise à jour:"
    echo "  1. Mettre à jour les paquets"
    echo "  2. Mettre à jour VPS-MX"
    echo "  3. Mettre à jour le noyau"
    echo "  4. Nettoyer le système"
    echo ""
    
    read -p "Choix [1-4]: " choice
    
    case $choice in
        1)
            apt-get update
            apt-get upgrade -y
            apt-get autoremove -y
            print_success "Système mis à jour"
            ;;
        2)
            cd /tmp
            wget -O vps-mx-update.sh https://raw.githubusercontent.com/serziam/vps-mx/main/install.sh 2>/dev/null
            if [ -f vps-mx-update.sh ]; then
                chmod +x vps-mx-update.sh
                ./vps-mx-update.sh
            else
                print_error "Impossible de télécharger la mise à jour"
            fi
            ;;
        3)
            apt-get install -y linux-image-generic
            print_warning "Redémarrage nécessaire pour appliquer le nouveau noyau"
            ;;
        4)
            apt-get autoclean
            apt-get clean
            journalctl --vacuum-time=3d
            print_success "Système nettoyé"
            ;;
    esac
}

# ==================== MAIN EXECUTION ====================
main() {
    check_root
    init_system
    
    # Générer les configurations initiales
    generate_payloads
    generate_sni
    
    # Démarrer le terminal admin
    admin_terminal
}

# Fonctions manquantes (stubs)
delete_user() { print_info "Fonction delete_user"; }
list_users() { print_info "Fonction list_users"; }
modify_user() { print_info "Fonction modify_user"; }
uninstall_service() { print_info "Fonction uninstall_service"; }
show_system_logs() { print_info "Fonction show_system_logs"; }
backup_config() { print_info "Fonction backup_config"; }
restore_config() { print_info "Fonction restore_config"; }
configure_firewall_menu() { print_info "Fonction configure_firewall_menu"; }
show_network_traffic() { print_info "Fonction show_network_traffic"; }
optimize_network() { print_info "Fonction optimize_network"; }
scan_ports() { print_info "Fonction scan_ports"; }
test_connectivity() { print_info "Fonction test_connectivity"; }
show_statistics() { print_info "Fonction show_statistics"; }
generate_report() { print_info "Fonction generate_report"; }
system_alerts() { print_info "Fonction system_alerts"; }
edit_config() { print_info "Fonction edit_config"; }
reboot_server() { reboot; }
update_service_db() { echo "$1|$2|$3|$4" >> "$DATABASE_DIR/services.db"; }

# Installations manquantes (stubs)
install_dropbear() { print_info "Installation Dropbear"; }
install_openvpn() { print_info "Installation OpenVPN"; }
install_squid() { print_info "Installation Squid"; }
install_shadowsocks() { print_info "Installation Shadowsocks"; }
install_trojan() { print_info "Installation Trojan"; }
install_wireguard() { print_info "Installation WireGuard"; }
install_badvpn() { print_info "Installation BadVPN"; }
install_mtproto() { print_info "Installation MTProto"; }
install_slowdns() { print_info "Installation SlowDNS"; }
install_socks5() { print_info "Installation SOCKS5"; }

# Démarrer le programme principal
main "$@"