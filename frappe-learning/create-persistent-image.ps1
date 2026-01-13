# Create Persistent LMS Image
# This creates a Docker image with your current LMS setup

Write-Host "=== Creating Persistent LMS Image ===" -ForegroundColor Green

$imageName = "my-lms-persistent"
$timestamp = Get-Date -Format "yyyyMMdd-HHmmss"
$tag = "$imageName`:$timestamp"

Write-Host "Creating image: $tag" -ForegroundColor Yellow

# Wait for application to be fully ready
Write-Host "Waiting for application to be ready..." -ForegroundColor Cyan
Start-Sleep 30

# Create image from current container
docker commit lms-frappe-1 $tag

if ($LASTEXITCODE -eq 0) {
    Write-Host "✅ Image created successfully: $tag" -ForegroundColor Green
    
    # Create docker-compose file for the new image
    $persistentCompose = @"
version: "3.7"
name: lms-persistent
services:
  mariadb:
    image: mariadb:10.8
    command:
      - --character-set-server=utf8mb4
      - --collation-server=utf8mb4_unicode_ci
      - --skip-character-set-client-handshake
      - --skip-innodb-read-only-compressed
    environment:
      MYSQL_ROOT_PASSWORD: 123
    volumes:
      - mariadb-data:/var/lib/mysql
    restart: unless-stopped

  redis:
    image: redis:alpine
    restart: unless-stopped

  frappe:
    image: $tag
    command: bash -c "cd /home/frappe/frappe-bench && bench start"
    environment:
      - SHELL=/bin/bash
    working_dir: /home/frappe
    ports:
      - "8000:8000"
      - "9000:9000"
    depends_on:
      - mariadb
      - redis
    restart: unless-stopped

volumes:
  mariadb-data:
"@
    
    $persistentCompose | Out-File -FilePath "docker-compose.persistent-image.yml" -Encoding UTF8
    
    Write-Host "" -ForegroundColor White
    Write-Host "🚀 To use the persistent image:" -ForegroundColor White
    Write-Host "   1. Stop current setup: docker compose down" -ForegroundColor Gray
    Write-Host "   2. Start persistent: docker compose -f docker-compose.persistent-image.yml up -d" -ForegroundColor Gray
    Write-Host "" -ForegroundColor White
    Write-Host "📋 Your LMS setup is now fully persistent!" -ForegroundColor Green
} else {
    Write-Host "❌ Failed to create image" -ForegroundColor Red
}