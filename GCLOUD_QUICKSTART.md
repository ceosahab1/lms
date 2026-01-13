# Google Cloud Frappe LMS - Quick Start Guide

## Pre-Deployment Checklist

- [ ] Google Cloud Account created (sign up at https://cloud.google.com/free)
- [ ] gcloud CLI installed (https://cloud.google.com/sdk/docs/install)
- [ ] Domain name purchased (or will use free Cloud Run URL initially)
- [ ] SSH key configured (gcloud will set up automatically)

---

## 5-Minute Setup (Automated)

### Step 1: Run Deployment Script

```bash
# On your local machine (Windows PowerShell, macOS, or Linux terminal)

# Clone the LMS repo
git clone https://github.com/frappe/lms.git
cd lms

# Run automated setup
bash gcloud-deploy.sh
```

**This script will:**
1. Create a GCP project
2. Set up Cloud SQL (MariaDB) with automatic backups
3. Create an e2-micro VM (always-free)
4. Reserve a static IP
5. Configure firewall rules
6. Output connection details

**Expected time:** 10–15 minutes

---

### Step 2: SSH into VM & Deploy LMS

```bash
# From the script output, copy the SSH command:
gcloud compute ssh frappe-lms-vm --zone=us-central1-a

# Inside the VM, clone and deploy:
cd /opt
sudo git clone https://github.com/frappe/lms.git frappe-lms
cd frappe-lms/lms/frappe-learning

# Set environment variables (from gcloud-deploy.sh output)
export DB_HOST=<CLOUD-SQL-IP>
export DB_USER=lms-user
export DB_PASSWORD=<PASSWORD-FROM-OUTPUT>

# Create .env file
cat > .env << EOF
DB_HOST=$DB_HOST
DB_PORT=3306
DB_USER=$DB_USER
DB_PASSWORD=$DB_PASSWORD
DB_NAME=lms
SITE_NAME=lms.localhost
FRAPPE_USER_PASSWORD=admin
DOMAIN=<your-domain.com>
EOF

# Deploy with Docker Compose
docker-compose -f docker-compose.gcloud.yml up -d
```

**Expected time:** 5–10 minutes (Docker pulls & builds)

---

## Access Your LMS

### Before Configuring Domain (Testing)

```
http://<YOUR-VM-IP>:8000
```

### After Pointing Domain (Production)

1. **Point your domain DNS:**
   - In your registrar (GoDaddy, Namecheap, etc.)
   - Create **A record**: `@` → `<YOUR-VM-IP>`
   - Wait 5–30 minutes for propagation

2. **Enable HTTPS with Caddy:**
   ```bash
   # Inside VM
   cd /opt/frappe-lms/lms/frappe-learning
   
   # Copy Caddyfile
   cp Caddyfile.gcloud Caddyfile
   
   # Edit with your domain
   sed -i 's/{$DOMAIN}/lms.yourdomain.com/g' Caddyfile
   
   # Start Caddy
   docker-compose -f docker-compose.gcloud.yml up -d caddy
   ```

3. **Access via HTTPS:**
   ```
   https://lms.yourdomain.com
   ```

---

## Login Credentials

After deployment:

- **Admin Username:** Administrator
- **Admin Password:** `admin` (change this immediately!)
- **Site:** lms.localhost

To change admin password:

```bash
# Inside VM
docker exec lms-frappe \
  bench --site lms.localhost set-admin-password \
  --new-password="YourNewPassword123"
```

---

## Cost Breakdown

### Always-Free Tier (Forever)

| Service | Monthly Cost | Limit |
|---------|--------------|-------|
| e2-micro VM | $0 | 1 instance, 24/7 |
| Cloud SQL (f1-micro) | $0 | 10GB SSD, daily backups |
| Cloud Storage | $0 | 5GB/month |
| Network (egress) | $0 | 1GB/month |
| **Total** | **~$1–3/month** | domain only |

### If You Exceed Limits

| Service | Overage | How to Avoid |
|---------|---------|-------------|
| Storage | $0.02/GB | Archive old data to Cloud Storage |
| Egress | $0.12/GB | Use Cloudflare CDN (free), compress responses |
| CPU/RAM | ~$10–25/month | Upgrade VM (rare for <500 users) |

---

## Daily Operations

### Check LMS Health

```bash
# SSH into VM
gcloud compute ssh frappe-lms-vm --zone=us-central1-a

# View running containers
docker ps

# View logs
docker logs -f lms-frappe

# Check disk space
df -h
```

### Monitor Costs

1. Open Google Cloud Console: https://console.cloud.google.com
2. Go to **Billing** → **Reports**
3. Set date range to **This month**
4. Check if you're within free tier limits

### Backup Database

```bash
# Inside VM
docker exec lms-mariadb-1 mysqldump \
  --all-databases \
  -u root \
  -pYOUR_ROOT_PASSWORD > backup-$(date +%Y%m%d).sql

# Upload to Cloud Storage
gsutil cp backup-*.sql gs://frappe-lms-backups/
```

---

## Troubleshooting

### LMS not starting

```bash
# Check logs
docker logs lms-frappe

# Common issue: Cloud SQL connection
# Verify DB_HOST in .env matches Cloud SQL IP

gcloud sql instances describe frappe-lms-db \
  --format='value(ipAddresses[0].ipAddress)'
```

### HTTPS certificate not working

```bash
# Check Caddy logs
docker logs -f lms-caddy

# Verify domain points to correct IP
nslookup lms.yourdomain.com
# Should return your VM's external IP
```

### Running out of storage

```bash
# Check usage
du -sh /opt/frappe-lms/*

# Clean Docker images
docker system prune -a

# Archive courses to Cloud Storage (move old data)
```

---

## Scaling Up (Later)

If you hit limits (>500 concurrent users, need more storage):

### Upgrade VM

```bash
# Change to e2-small ($10.65/month)
gcloud compute instances stop frappe-lms-vm --zone=us-central1-a
gcloud compute instances set-machine-type frappe-lms-vm \
  --machine-type=e2-small \
  --zone=us-central1-a
gcloud compute instances start frappe-lms-vm --zone=us-central1-a
```

### Upgrade Database

```bash
# Change to larger Cloud SQL tier
gcloud sql instances patch frappe-lms-db \
  --tier=db-n1-standard-1
```

### Add CDN for Static Assets

```bash
# Use Cloudflare (free tier, reduces egress)
# 1. Sign up at https://cloudflare.com
# 2. Point nameservers to Cloudflare
# 3. Enable "Caching Everything" rule (free tier)
```

---

## Security Checklist

- [ ] Change admin password
- [ ] Enable database backups (already automatic)
- [ ] Restrict SSH to your IP only:
  ```bash
  gcloud compute firewall-rules update lms-allow-ssh-restricted \
    --source-ranges=YOUR_IP/32
  ```
- [ ] Enable Cloud SQL SSL:
  ```bash
  gcloud sql instances patch frappe-lms-db --require-ssl
  ```
- [ ] Use strong database passwords (saved in `gcloud-deploy.sh` output)
- [ ] Set up regular backups (already done automatically)

---

## Next Steps

1. ✅ Deploy with `gcloud-deploy.sh`
2. ✅ SSH and start Docker Compose
3. ✅ Point domain to static IP
4. ✅ Enable HTTPS with Caddy
5. 📧 Configure SMTP (for emails) — see GOOGLE_CLOUD_DEPLOYMENT.md
6. 📊 Set up monitoring & alerts (optional)

---

## Support & Resources

- **Frappe Framework:** https://frappeframework.com/docs
- **LMS Documentation:** https://github.com/frappe/lms
- **Google Cloud Free Tier:** https://cloud.google.com/free
- **Caddy HTTPS:** https://caddyserver.com/docs
- **Troubleshooting:** See `GOOGLE_CLOUD_DEPLOYMENT.md` for detailed guide

---

**Cost is ~$1–3/month forever.** Start today! 🚀
