# Terminal admin
vpsmx

# Démarrer en arrière-plan
systemctl start vpsmx

# Vérifier le statut
systemctl status vpsmx

# Voir les logs
journalctl -u vpsmx -f

# Mettre à jour
vpsmx --update