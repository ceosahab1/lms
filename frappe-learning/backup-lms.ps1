# LMS Persistence PowerShell Script
# Creates a backup of the entire LMS setup for Windows users

Write-Host "=== LMS Persistence Backup Script ===" -ForegroundColor Green

# Create backup directory
$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$backupDir = ".\backups\$timestamp"
New-Item -ItemType Directory -Path $backupDir -Force | Out-Null

Write-Host "Creating backup in: $backupDir" -ForegroundColor Yellow

# 1. Backup Database
Write-Host "📦 Backing up database..." -ForegroundColor Cyan
docker compose exec mariadb mysqldump -u root -p123 --all-databases | Out-File -FilePath "$backupDir\database.sql" -Encoding UTF8

# 2. Backup Site Data
Write-Host "📦 Backing up site data..." -ForegroundColor Cyan
docker compose exec frappe tar -czf /tmp/sites.tar.gz -C /home/frappe/frappe-bench sites/
docker cp lms-frappe-1:/tmp/sites.tar.gz "$backupDir\sites.tar.gz"

# 3. Backup Apps
Write-Host "📦 Backing up apps..." -ForegroundColor Cyan
docker compose exec frappe tar -czf /tmp/apps.tar.gz -C /home/frappe/frappe-bench apps/
docker cp lms-frappe-1:/tmp/apps.tar.gz "$backupDir\apps.tar.gz"

# 4. Create restore script
$restoreScript = @"
# LMS Restore Script
Write-Host "=== Restoring LMS Setup ===" -ForegroundColor Green

# Wait for containers to be ready
Write-Host "🔄 Waiting for containers..." -ForegroundColor Yellow
Start-Sleep 30

# Restore database
Write-Host "🔄 Restoring database..." -ForegroundColor Cyan
Get-Content database.sql | docker compose exec -T mariadb mysql -u root -p123

# Restore sites
Write-Host "🔄 Restoring sites..." -ForegroundColor Cyan
docker cp sites.tar.gz lms-frappe-1:/tmp/sites.tar.gz
docker compose exec frappe tar -xzf /tmp/sites.tar.gz -C /home/frappe/frappe-bench

# Restore apps  
Write-Host "🔄 Restoring apps..." -ForegroundColor Cyan
docker cp apps.tar.gz lms-frappe-1:/tmp/apps.tar.gz
docker compose exec frappe tar -xzf /tmp/apps.tar.gz -C /home/frappe/frappe-bench

# Restart services
Write-Host "🔄 Restarting services..." -ForegroundColor Cyan
docker compose restart frappe

Write-Host "✅ Restore completed!" -ForegroundColor Green
"@

$restoreScript | Out-File -FilePath "$backupDir\restore.ps1" -Encoding UTF8

Write-Host "✅ Backup completed in: $backupDir" -ForegroundColor Green
Write-Host "📋 To restore:" -ForegroundColor White
Write-Host "   1. Start containers: docker compose up -d" -ForegroundColor Gray
Write-Host "   2. Run restore: cd $backupDir && .\restore.ps1" -ForegroundColor Gray