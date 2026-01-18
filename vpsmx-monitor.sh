#!/bin/bash
# vpsmx-monitor.sh
# Surveillance complète du système en temps réel

LOG_FILE="/var/log/vpsmx/monitor.log"
ALERT_FILE="/var/log/vpsmx/alerts.log"
STATUS_FILE="/tmp/vpsmx-status.json"

# Fonctions de monitoring
monitor_services() {
    echo "[$(date)] Services Status:" >> "$LOG_FILE"
    systemctl list-units --type=service --state=failed | grep failed >> "$LOG_FILE"
    
    # Vérifier les services critiques
    critical_services=("sshd" "openvpn" "stunnel4" "v2ray" "nginx")
    for service in "${critical_services[@]}"; do
        if ! systemctl is-active --quiet "$service"; then
            echo "ALERT: Service $service is down!" >> "$ALERT_FILE"
            systemctl restart "$service"
        fi
    done
}

monitor_resources() {
    # CPU
    cpu_usage=$(top -bn1 | grep "Cpu(s)" | awk '{print $2}' | cut -d'%' -f1)
    if (( $(echo "$cpu_usage > 80" | bc -l) )); then
        echo "ALERT: High CPU usage: ${cpu_usage}%" >> "$ALERT_FILE"
    fi
    
    # Mémoire
    mem_usage=$(free | grep Mem | awk '{print $3/$2 * 100.0}')
    if (( $(echo "$mem_usage > 85" | bc -l) )); then
        echo "ALERT: High memory usage: ${mem_usage}%" >> "$ALERT_FILE"
    fi
    
    # Disque
    disk_usage=$(df -h / | awk 'NR==2{print $5}' | sed 's/%//')
    if [ "$disk_usage" -gt 90 ]; then
        echo "ALERT: High disk usage: ${disk_usage}%" >> "$ALERT_FILE"
    fi
}

monitor_network() {
    # Connexions
    connections=$(ss -tun | grep -c ESTAB)
    if [ "$connections" -gt 1000 ]; then
        echo "ALERT: High number of connections: $connections" >> "$ALERT_FILE"
    fi
    
    # Bandwidth (nécessite iftop ou vnstat)
    if command -v vnstat &> /dev/null; then
        bandwidth=$(vnstat --oneline | cut -d';' -f11)
        echo "[$(date)] Bandwidth: $bandwidth" >> "$LOG_FILE"
    fi
}

monitor_users() {
    # Utilisateurs connectés
    users=$(who | wc -l)
    echo "[$(date)] Connected users: $users" >> "$LOG_FILE"
    
    # Vérifier les utilisateurs expirés
    if [ -f "/etc/vps-mx/database/users.db" ]; then
        expired=$(awk -F'|' -v now=$(date +%s) '
            $3 != "never" && $3 != "expiry_date" {
                exp=$(date -d $3 +%s);
                if (exp < now) print $1
            }' /etc/vps-mx/database/users.db | wc -l)
        
        if [ "$expired" -gt 0 ]; then
            echo "ALERT: $expired expired accounts" >> "$ALERT_FILE"
        fi
    fi
}

monitor_security() {
    # Tentatives de connexion SSH
    failed_ssh=$(grep "Failed password" /var/log/auth.log | wc -l)
    if [ "$failed_ssh" -gt 10 ]; then
        echo "ALERT: $failed_ssh failed SSH attempts" >> "$ALERT_FILE"
    fi
    
    # Ports ouverts non autorisés
    authorized_ports=("22" "80" "443" "1194" "2222" "3128" "8388" "8443" "4433")
    open_ports=$(ss -tuln | grep LISTEN | awk '{print $5}' | cut -d: -f2 | sort -u)
    
    for port in $open_ports; do
        if [[ ! " ${authorized_ports[@]} " =~ " ${port} " ]]; then
            echo "ALERT: Unauthorized port open: $port" >> "$ALERT_FILE"
        fi
    done
}

# Générer rapport JSON
generate_status_json() {
    cat > "$STATUS_FILE" << EOF
{
  "timestamp": "$(date -Iseconds)",
  "system": {
    "cpu_usage": "$cpu_usage%",
    "memory_usage": "$mem_usage%",
    "disk_usage": "$disk_usage%",
    "uptime": "$(uptime -p)",
    "load_average": "$(uptime | awk -F'load average:' '{print $2}')"
  },
  "network": {
    "connections": $connections,
    "public_ip": "$PUBLIC_IP",
    "bandwidth": "$bandwidth"
  },
  "users": {
    "connected": $users,
    "total": $(cat /etc/vps-mx/database/users.db 2>/dev/null | grep -v "^#" | wc -l),
    "expired": $expired
  },
  "services": {
    "total": $(systemctl list-units --type=service --state=running | wc -l),
    "failed": $(systemctl list-units --type=service --state=failed | wc -l)
  },
  "security": {
    "failed_ssh": $failed_ssh,
    "alerts": $(wc -l < "$ALERT_FILE")
  }
}
EOF
}

# Boucle principale
main() {
    mkdir -p /var/log/vpsmx
    
    while true; do
        monitor_services
        monitor_resources
        monitor_network
        monitor_users
        monitor_security
        generate_status_json
        
        # Envoyer les alertes par email si configuré
        if [ -s "$ALERT_FILE" ] && [ -f "/etc/vps-mx/config/email.conf" ]; then
            mail -s "VPS-MX Alerts" admin@serziam.tech < "$ALERT_FILE"
            > "$ALERT_FILE"
        fi
        
        sleep 60  # Vérifier toutes les minutes
    done
}

main