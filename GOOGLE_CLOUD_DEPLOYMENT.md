# Google Cloud Free-Tier Deployment Guide for Frappe LMS

> **Cost Estimate:** $0–15/month (always-free tier forever if you stay within limits)

## Table of Contents
1. [Free-Tier Limits & Cost Breakdown](#free-tier-limits--cost-breakdown)
2. [Setup Prerequisites](#setup-prerequisites)
3. [Step-by-Step Deployment](#step-by-step-deployment)
4. [Cost Optimization Tips](#cost-optimization-tips)
5. [Monitoring & Scaling](#monitoring--scaling)
6. [Backup Strategy](#backup-strategy)
7. [Troubleshooting](#troubleshooting)

---

## Free-Tier Limits & Cost Breakdown

### Google Cloud Always-Free Resources

| Resource | Free Tier Limit | Overage Cost | LMS Usage |
|----------|-----------------|--------------|-----------|
| **Compute Engine (e2-micro)** | 1 instance, 1 vCPU, 0.25–2GB RAM | $0.0261/hour | ✅ Included |
| **Cloud Storage** | 5GB/month | $0.020/GB | ✅ Included (backups) |
| **Cloud SQL (Postgres)** | 1 db.f1-micro instance, 10GB | $0.10/GB overage | ✅ Included |
| **Network Egress** | 1GB/month free | $0.12/GB | ✅ Included (minimal) |
| **Cloud NAT** | No free tier | $45/month + egress | ❌ Avoid (use metadata server) |

### 12-Month Free Trial (Additional)

| Resource | Free Tier | Overage | Status |
|----------|-----------|---------|--------|
| **Cloud Storage (Standard)** | 5GB | $0.020/GB | Always free |
| **Compute Engine disk** | 30GB/month | $0.05/GB/month | ✅ First 12 months |
| **Firestore** | 1GB storage | $0.06/GB | Not needed for LMS |

### Expected Monthly Cost (Always-Free Tier)

```
VM Instance (e2-micro):        $0
Database (Cloud SQL micro):    $0
Storage (first 5GB):           $0
Egress (first 1GB):            $0
Domain name (.com):            ~$1/month
-----------------------------------------
TOTAL:                         ~$1/month
```

**If you exceed limits:**
- Each additional GB storage: +$0.02/month
- Each additional GB egress: +$0.12/month
- Typical overage (for small LMS): $0–5/month

---

## Setup Prerequisites

### What You Need

1. **Google Account** (free)
2. **Credit card** (for billing, but won't be charged if within free tier)
3. **Domain name** (optional; use free Cloud Run URL initially)
4. **SSH client** (Windows: use PuTTY, WSL, or PowerShell)
5. **gcloud CLI** (installed locally)

### Install gcloud CLI (Windows)

```powershell
# Download & run installer from: https://cloud.google.com/sdk/docs/install
# OR use chocolatey:
choco install google-cloud-sdk -y

# Verify installation
gcloud --version
```

---

## Step-by-Step Deployment

### Phase 1: Create Google Cloud Project & Enable APIs

#### 1.1 Create a new GCP project

```bash
# Set project variables
export PROJECT_ID="frappe-lms-$(date +%s)"
export PROJECT_NAME="Frappe LMS"
export REGION="us-central1"
export ZONE="us-central1-a"

# Create project
gcloud projects create $PROJECT_ID --name=$PROJECT_NAME --set-as-default

# Enable required APIs
gcloud services enable compute.googleapis.com
gcloud services enable sqladmin.googleapis.com
gcloud services enable servicemanagement.googleapis.com
gcloud services enable serviceusage.googleapis.com
gcloud services enable cloudbuild.googleapis.com
```

#### 1.2 Create a service account (for automated deployments)

```bash
# Create service account
gcloud iam service-accounts create lms-deployer \
  --display-name="Frappe LMS Deployer"

# Grant permissions
gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:lms-deployer@$PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/compute.instanceAdmin"

gcloud projects add-iam-policy-binding $PROJECT_ID \
  --member="serviceAccount:lms-deployer@$PROJECT_ID.iam.gserviceaccount.com" \
  --role="roles/cloudsql.client"
```

---

### Phase 2: Create Cloud SQL Database (Always-Free)

#### 2.1 Create a Cloud SQL instance (MariaDB or PostgreSQL)

```bash
# Create Cloud SQL instance (MariaDB 10.8)
gcloud sql instances create frappe-lms-db \
  --database-version=MYSQL_8_0 \
  --tier=db-f1-micro \
  --region=$REGION \
  --storage-type=PD_SSD \
  --storage-size=10GB \
  --assign-ip \
  --enable-bin-log \
  --backup-location=$REGION

# Set root password
gcloud sql users set-password root \
  --instance=frappe-lms-db \
  --password='MySecureDBPass123!' \
  --host=%

# Create LMS database & user
gcloud sql databases create lms --instance=frappe-lms-db

gcloud sql users create lms-user \
  --instance=frappe-lms-db \
  --password='LmsUserPass456!'

# Get the public IP (note this for later)
gcloud sql instances describe frappe-lms-db --format='value(ipAddresses[0].ipAddress)'
```

#### 2.2 Enable public IP & authorize Compute Engine instance

```bash
# Get the internal IP of your VM (we'll create it next)
# For now, authorize all IPs during setup (we'll restrict later)

gcloud sql instances patch frappe-lms-db \
  --require-ssl=false \
  --enable-bin-log

# Get your local IP to restrict access
export MY_IP=$(curl -s https://api.ipify.org)
echo "Your IP: $MY_IP"
```

---

### Phase 3: Create Compute Engine VM (Always-Free e2-micro)

#### 3.1 Create VM instance

```bash
# Create e2-micro VM (always-free tier)
gcloud compute instances create frappe-lms-vm \
  --zone=$ZONE \
  --machine-type=e2-micro \
  --boot-disk-size=30GB \
  --boot-disk-type=pd-standard \
  --image-family=debian-11 \
  --image-project=debian-cloud \
  --create-disk=auto-delete=yes,boot=no,size=20GB,type=pd-standard \
  --scopes=https://www.googleapis.com/auth/cloud-platform \
  --tags=lms-server \
  --metadata=enable-oslogin=true

# Reserve a static external IP
gcloud compute addresses create frappe-lms-ip --region=$REGION

# Attach static IP to VM
gcloud compute instances add-access-config frappe-lms-vm \
  --zone=$ZONE \
  --address=frappe-lms-ip

# Get the external IP
export VM_IP=$(gcloud compute addresses describe frappe-lms-ip \
  --region=$REGION \
  --format='value(address)')
echo "VM External IP: $VM_IP"
```

#### 3.2 Configure firewall

```bash
# Create firewall rule to allow HTTP, HTTPS, SSH
gcloud compute firewall-rules create lms-allow-http-https-ssh \
  --allow=tcp:22,tcp:80,tcp:443 \
  --target-tags=lms-server \
  --source-ranges=0.0.0.0/0

# (Optional) Restrict SSH to your IP only
gcloud compute firewall-rules create lms-allow-ssh-restricted \
  --allow=tcp:22 \
  --target-tags=lms-server \
  --source-ranges=$MY_IP/32
```

---

### Phase 4: SSH into VM & Install Docker

#### 4.1 SSH into the instance

```bash
# SSH using gcloud (easiest)
gcloud compute ssh frappe-lms-vm --zone=$ZONE

# OR use external IP directly
ssh -i ~/.ssh/google_compute_engine $USER@$VM_IP
```

#### 4.2 Inside the VM: Install Docker & Docker Compose

```bash
# Update system
sudo apt update && sudo apt upgrade -y

# Install Docker
curl -fsSL https://get.docker.com -o get-docker.sh
sudo sh get-docker.sh

# Add user to docker group
sudo usermod -aG docker $USER
newgrp docker

# Install Docker Compose
sudo curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
sudo chmod +x /usr/local/bin/docker-compose

# Verify
docker --version
docker-compose --version
```

---

### Phase 5: Clone Repo & Deploy LMS

#### 5.1 Clone the LMS repository

```bash
# Clone repo
cd /opt
sudo git clone https://github.com/frappe/lms.git frappe-lms
cd frappe-lms/lms/frappe-learning

# Ensure we're on develop branch
git checkout develop

# Check out your branch if needed
# git checkout your-feature-branch
```

#### 5.2 Modify docker-compose for Cloud SQL

Create a `docker-compose.gcloud.yml` that connects to your Cloud SQL instance:

```bash
cat > /opt/frappe-lms/lms/frappe-learning/docker-compose.gcloud.yml << 'EOF'
version: "3.8"
name: lms

services:
  # Use Cloud SQL (external) instead of mariadb container
  redis:
    image: redis:alpine
    restart: unless-stopped
    volumes:
      - redis-data:/data

  frappe:
    image: frappe/bench:latest
    command: bash /workspace/init-gcloud.sh
    environment:
      - SHELL=/bin/bash
      - DB_HOST=${DB_HOST:-<YOUR-CLOUD-SQL-IP>}
      - DB_PORT=3306
      - DB_USER=lms-user
      - DB_PASSWORD=${DB_PASSWORD}
      - REDIS_HOST=redis
    working_dir: /home/frappe
    volumes:
      - .:/workspace
    ports:
      - 8000:8000
      - 9000:9000
    depends_on:
      - redis
    restart: unless-stopped

volumes:
  redis-data:
EOF
```

#### 5.3 Create an init script for Cloud SQL

```bash
cat > /opt/frappe-lms/lms/frappe-learning/init-gcloud.sh << 'EOF'
#!/bin/bash

# Modify this script to use Cloud SQL credentials
if [ -d "/home/frappe/frappe-bench/apps/frappe" ]; then
    echo "Bench already exists, skipping init"
    cd frappe-bench
    bench start
else
    echo "Creating new bench..."
fi

export PATH="${NVM_DIR}/versions/node/v${NODE_VERSION_DEVELOP}/bin/:${PATH}"

bench init --skip-redis-config-generation frappe-bench

cd frappe-bench

# Use containers/external services
bench set-mariadb-host ${DB_HOST}
bench set-redis-cache-host redis://redis:6379
bench set-redis-queue-host redis://redis:6379
bench set-redis-socketio-host redis://redis:6379

# Remove redis from Procfile
sed -i '/redis/d' ./Procfile
sed -i '/watch/d' ./Procfile

bench get-app lms

bench new-site lms.localhost \
--force \
--mariadb-root-password ${DB_PASSWORD} \
--admin-password admin \
--db-host ${DB_HOST} \
--db-port 3306

bench --site lms.localhost install-app lms
bench --site lms.localhost set-config developer_mode 1
bench --site lms.localhost clear-cache
bench use lms.localhost

bench start
EOF

chmod +x /opt/frappe-lms/lms/frappe-learning/init-gcloud.sh
```

#### 5.4 Set environment variables & deploy

```bash
# Get Cloud SQL IP (from earlier)
export DB_HOST=$(gcloud sql instances describe frappe-lms-db \
  --format='value(ipAddresses[0].ipAddress)' \
  --project=$PROJECT_ID)

export DB_PASSWORD='LmsUserPass456!'

# Create .env file for docker-compose
cat > /opt/frappe-lms/lms/frappe-learning/.env << EOF
DB_HOST=$DB_HOST
DB_PASSWORD=$DB_PASSWORD
EOF

# Start LMS with Cloud SQL
cd /opt/frappe-lms/lms/frappe-learning
sudo docker-compose -f docker-compose.gcloud.yml up -d
```

---

### Phase 6: Set Up Reverse Proxy with Caddy (Free HTTPS)

#### 6.1 Install Caddy on VM

```bash
# Install Caddy
sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https
curl -1sLf 'https://dl.caddy.community/api/github/oss/releases/download?filename=caddy.*linux.*amd64.deb' | sudo dpkg -i /dev/stdin

# Verify
caddy version
```

#### 6.2 Configure Caddy Caddyfile

```bash
# Create Caddyfile for your domain
sudo mkdir -p /etc/caddy
sudo tee /etc/caddy/Caddyfile > /dev/null << 'EOF'
# Replace with your domain
lms.yourdomain.com {
    reverse_proxy localhost:8000
    
    # Security headers
    header {
        Strict-Transport-Security "max-age=31536000; includeSubDomains"
        X-Content-Type-Options "nosniff"
        X-Frame-Options "SAMEORIGIN"
        Referrer-Policy "strict-origin-when-cross-origin"
    }
    
    # Compression
    encode gzip
    
    # Cache static assets
    @static {
        path /assets/*
    }
    handle @static {
        header Cache-Control "public, max-age=31536000"
    }
}

# Fallback for bare IP (redirect to domain or show status)
:80 {
    redir https://{host}{uri} permanent
}
EOF

# Test Caddyfile
sudo caddy validate --config /etc/caddy/Caddyfile
```

#### 6.3 Create Caddy systemd service

```bash
sudo tee /etc/systemd/system/caddy.service > /dev/null << 'EOF'
[Unit]
Description=Caddy Web Server
After=network.target

[Service]
Type=notify
ExecStart=/usr/bin/caddy run --config /etc/caddy/Caddyfile
ExecReload=/usr/bin/caddy reload --config /etc/caddy/Caddyfile
StandardOutput=journal
StandardError=journal
SyslogIdentifier=caddy
Restart=always
RestartSec=10s

User=caddy
Group=caddy
ProtectSystem=full
ProtectHome=yes
NoNewPrivileges=yes
PrivateTmp=yes
PrivateDevices=yes
ProtectClock=yes
ProtectHostname=yes
ProtectKernelLogs=yes
ProtectKernelTunables=yes
ProtectKernelModules=yes
ProtectControlGroups=yes
RestrictNamespaces=yes
RestrictRealtime=yes
RestrictSUIDSGID=yes
RemoveIPC=yes
ReadWritePaths=/var/lib/caddy /etc/caddy

[Install]
WantedBy=multi-user.target
EOF

# Create caddy user
sudo useradd --system --home /var/lib/caddy --shell /sbin/nologin --comment "Caddy web server" caddy 2>/dev/null || true

# Enable & start Caddy
sudo systemctl daemon-reload
sudo systemctl enable caddy
sudo systemctl start caddy

# Check status
sudo systemctl status caddy
```

---

### Phase 7: Point Your Domain to VM

#### 7.1 DNS Configuration

In your domain registrar (GoDaddy, Namecheap, etc.):

1. Create an **A record**:
   - **Name:** `@` (or subdomain, e.g., `lms`)
   - **Type:** `A`
   - **Value:** `$VM_IP` (the static IP from Phase 3)
   - **TTL:** 3600 (or lower for faster updates)

2. Wait for DNS to propagate (5–30 minutes)

3. Test:
   ```bash
   nslookup lms.yourdomain.com
   # Should return your VM_IP
   ```

#### 7.2 Test HTTPS

```bash
curl -I https://lms.yourdomain.com
# Should return 200 OK with SSL certificate
```

---

## Cost Optimization Tips

### 1. **Stay Within Always-Free Limits**

| Action | Savings |
|--------|---------|
| Keep e2-micro VM running 24/7 | $0/month (vs $9.50) |
| Use first 5GB storage only | $0/month (vs $0.10) |
| Limit egress to <1GB/month | $0/month (vs $0.12/GB) |
| Use Cloud SQL micro tier | $0/month (vs $25) |

**How to monitor:**
```bash
# Check GCP billing dashboard
# Project Settings > Billing > Reports

# Or use gcloud
gcloud billing accounts list
gcloud compute instances describe frappe-lms-vm --zone=$ZONE
```

### 2. **Reduce Egress (Network Traffic)**

Egress costs **$0.12/GB** outside free tier. To minimize:

- **Enable Cloud CDN** (cache static assets)
  ```bash
  gcloud compute backend-services create lms-backend \
    --enable-cdn \
    --global
  ```

- **Use Cloudflare** (free tier, caches images/CSS)
  - Sign up at cloudflare.com
  - Point DNS to Cloudflare nameservers
  - Enable page rules to cache all assets

- **Compress responses** (already done in Caddy config above)

### 3. **Database Optimization**

- **Enable automatic backups** (included, daily):
  ```bash
  gcloud sql instances patch frappe-lms-db \
    --backup-start-time=03:00 \
    --retained-backups-count=7
  ```

- **Use SSD (included)** — faster queries = less CPU time

- **Archive old data** — move course archives to Cloud Storage ($0.02/GB)

### 4. **Compute Optimization**

- **Keep on e2-micro** — sufficient for <500 concurrent users
- **Monitor CPU/RAM usage**:
  ```bash
  gcloud compute instances describe frappe-lms-vm \
    --zone=$ZONE \
    --format='table(name,cpuPlatform,machineType)'
  ```

- **Enable auto-shutdown for testing**:
  ```bash
  gcloud compute instances add-metadata frappe-lms-vm \
    --zone=$ZONE \
    --metadata=shutdown-script='sudo shutdown -h now'
  ```

### 5. **Storage Optimization**

- **Cloud Storage:** 5GB free (use for backups)
- **VM boot disk:** 30GB free (first 12 months), then $1.50/month
- **Clean up old Docker images**:
  ```bash
  sudo docker system prune -a --volumes
  ```

---

## Monitoring & Scaling

### 1. **Set Up Monitoring Alerts**

```bash
# View resource usage
gcloud compute instances describe frappe-lms-vm \
  --zone=$ZONE \
  --format='yaml'

# View logs
gcloud compute ssh frappe-lms-vm --zone=$ZONE -- \
  "journalctl -u caddy -f"
```

### 2. **Monitor LMS Health**

```bash
# SSH into VM
gcloud compute ssh frappe-lms-vm --zone=$ZONE

# Check Docker containers
docker ps
docker logs lms-frappe-1

# Check disk space
df -h

# Check database size
gcloud sql instances describe frappe-lms-db \
  --format='table(name,currentDiskSize)'
```

### 3. **Scaling if Needed (Later)**

**When to scale:** If you hit limits (>500 concurrent users, high disk usage):

- **Upgrade VM:** Change e2-micro to e2-small ($10.65/month)
  ```bash
  # Stop VM, change machine type, restart
  gcloud compute instances stop frappe-lms-vm --zone=$ZONE
  gcloud compute instances set-machine-type frappe-lms-vm \
    --machine-type=e2-small --zone=$ZONE
  gcloud compute instances start frappe-lms-vm --zone=$ZONE
  ```

- **Upgrade Database:** Change Cloud SQL to larger tier ($25–100/month)
- **Add Cloud CDN** for static assets (free, reduces egress)

---

## Backup Strategy

### 1. **Automatic Cloud SQL Backups**

Already enabled by default. View backups:

```bash
gcloud sql backups list --instance=frappe-lms-db
```

### 2. **Manual Database Backup to Cloud Storage**

```bash
# Create storage bucket (free within 5GB)
gsutil mb gs://frappe-lms-backups-$PROJECT_ID

# Backup database
gcloud sql backups create --instance=frappe-lms-db

# Export to Cloud Storage
gcloud sql export sql frappe-lms-db \
  gs://frappe-lms-backups-$PROJECT_ID/lms-$(date +%Y%m%d).sql \
  --database=lms
```

### 3. **Set Up Backup Script (Cron)**

```bash
cat > /opt/backup-lms.sh << 'EOF'
#!/bin/bash

BUCKET="gs://frappe-lms-backups-$PROJECT_ID"
DATE=$(date +%Y%m%d-%H%M%S)

# Backup database
gcloud sql export sql frappe-lms-db \
  $BUCKET/backup-$DATE.sql \
  --database=lms

# Keep only last 30 days of backups
gsutil ls -L $BUCKET/backup-*.sql | grep -oP 'gs://.*' | \
  while read f; do
    age=$((($(date +%s) - $(gcloud storage objects describe $f --format='value(time_created.timestamp().seconds())'))/86400))
    if [ $age -gt 30 ]; then
      gsutil rm $f
    fi
  done
EOF

chmod +x /opt/backup-lms.sh

# Add to crontab (run daily at 2 AM)
(crontab -l 2>/dev/null; echo "0 2 * * * /opt/backup-lms.sh") | crontab -
```

---

## Troubleshooting

### Issue: Cannot connect to Cloud SQL

```bash
# Check if Cloud SQL accepts connections from VM
gcloud sql instances describe frappe-lms-db \
  --format='value(settings.ipConfiguration.authorizedNetworks)'

# Authorize VM's IP
VM_INTERNAL_IP=$(gcloud compute instances describe frappe-lms-vm \
  --zone=$ZONE --format='value(networkInterfaces[0].networkIP)')

gcloud sql instances patch frappe-lms-db \
  --allowed-networks=$VM_INTERNAL_IP
```

### Issue: Caddy HTTPS certificate not renewing

```bash
# Check Caddy logs
sudo journalctl -u caddy -n 50

# Manually renew
sudo caddy reload --config /etc/caddy/Caddyfile

# Check certificate
sudo openssl s_client -connect lms.yourdomain.com:443 -servername lms.yourdomain.com
```

### Issue: LMS is slow or freezing

```bash
# Check resource usage
watch -n 1 'free -h && df -h'

# Check Docker logs
docker logs -f lms-frappe-1

# Check database connections
gcloud sql operations list --instance=frappe-lms-db
```

### Issue: Running out of storage

```bash
# Check disk usage
du -sh /opt/frappe-lms/*

# Clean Docker
sudo docker system prune -a --volumes

# Check Cloud Storage
gsutil du -s gs://frappe-lms-backups-$PROJECT_ID
```

---

## Summary

### Monthly Cost (Always-Free Tier)

```
Google Cloud VM (e2-micro):     $0
Cloud SQL (f1-micro):           $0
Storage (5GB included):         $0
Egress (1GB included):          $0
Domain name:                    ~$1
---------
TOTAL:                          ~$1/month
```

### What You Get

✅ Frappe LMS fully functional  
✅ Auto-renewing HTTPS certificate  
✅ Daily backups (30-day retention)  
✅ 99.5% uptime SLA (Google Cloud)  
✅ Scalable infrastructure  
✅ No maintenance (Google manages infrastructure)  

### Next Steps

1. Create GCP account: https://cloud.google.com/free
2. Follow Phase 1–7 above
3. Test at `https://lms.yourdomain.com`
4. Monitor billing dashboard weekly
5. Scale up only if needed (>1000 concurrent users)

---

**Questions?** Check GCP docs: https://cloud.google.com/docs  
**LMS Issues?** See: https://frappeframework.com/docs/user/en/introduction
