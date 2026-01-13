#!/bin/bash
# LMS Persistence Script - Creates a backup of the entire setup

echo "=== LMS Persistence Backup Script ==="

# Create backup directory
mkdir -p ./backups/$(date +%Y%m%d_%H%M%S)
BACKUP_DIR="./backups/$(date +%Y%m%d_%H%M%S)"

echo "Creating backup in: $BACKUP_DIR"

# 1. Backup Database
echo "📦 Backing up database..."
docker compose exec mariadb mysqldump -u root -p123 --all-databases > "$BACKUP_DIR/database.sql"

# 2. Backup Site Data
echo "📦 Backing up site data..."
docker compose exec frappe tar -czf /tmp/sites.tar.gz -C /home/frappe/frappe-bench sites/
docker cp lms-frappe-1:/tmp/sites.tar.gz "$BACKUP_DIR/sites.tar.gz"

# 3. Backup Apps
echo "📦 Backing up apps..."
docker compose exec frappe tar -czf /tmp/apps.tar.gz -C /home/frappe/frappe-bench apps/
docker cp lms-frappe-1:/tmp/apps.tar.gz "$BACKUP_DIR/apps.tar.gz"

# 4. Create restore script
cat > "$BACKUP_DIR/restore.sh" << 'EOF'
#!/bin/bash
echo "=== Restoring LMS Setup ==="

# Restore database
echo "🔄 Restoring database..."
docker compose exec -T mariadb mysql -u root -p123 < database.sql

# Restore sites
echo "🔄 Restoring sites..."
docker cp sites.tar.gz lms-frappe-1:/tmp/sites.tar.gz
docker compose exec frappe tar -xzf /tmp/sites.tar.gz -C /home/frappe/frappe-bench

# Restore apps  
echo "🔄 Restoring apps..."
docker cp apps.tar.gz lms-frappe-1:/tmp/apps.tar.gz
docker compose exec frappe tar -xzf /tmp/apps.tar.gz -C /home/frappe/frappe-bench

# Restart services
echo "🔄 Restarting services..."
docker compose restart frappe

echo "✅ Restore completed!"
EOF

chmod +x "$BACKUP_DIR/restore.sh"

echo "✅ Backup completed in: $BACKUP_DIR"
echo "📋 To restore, run: cd $BACKUP_DIR && ./restore.sh"