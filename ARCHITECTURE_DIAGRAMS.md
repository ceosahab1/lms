# 📊 Architecture & Setup Diagrams

## System Architecture (Google Cloud)

```
┌─────────────────────────────────────────────────────────────┐
│                    INTERNET (HTTPS)                         │
│                     https://lms.yourdomain.com              │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       │ (Port 443)
                       ▼
┌─────────────────────────────────────────────────────────────┐
│              GOOGLE CLOUD FIREWALL                          │
│  - Allow HTTPS (443), HTTP (80), SSH (22)                  │
│  - Drop all other traffic                                   │
└──────────────────────┬──────────────────────────────────────┘
                       │
                       ▼
┌──────────────────────────────────────────────────────────────┐
│           CADDY REVERSE PROXY (Container)                   │
│  - Auto-renewing HTTPS certificates                         │
│  - Compression (gzip)                                       │
│  - Security headers                                         │
│  - Routes requests to Frappe on :8000                       │
└──────────────────────┬───────────────────────────────────────┘
                       │
        ┌──────────────┼──────────────┐
        │              │              │
        ▼              ▼              ▼
    ┌────────┐    ┌─────────┐   ┌──────────┐
    │ Frappe │    │  Redis  │   │ Caddy    │
    │  App   │    │ Cache   │   │ Config   │
    │ (8000) │    │ (6379)  │   │ & Certs  │
    └────────┘    └─────────┘   └──────────┘
        │
        │ (DB Queries)
        ▼
┌──────────────────────────────────────────────────────────────┐
│           CLOUD SQL (MariaDB, External)                      │
│  - Managed by Google                                         │
│  - Daily automatic backups                                   │
│  - IP: <your-cloud-sql-ip>:3306                            │
│  - Database: lms                                             │
│  - User: lms-user                                            │
└──────────────────────────────────────────────────────────────┘

┌──────────────────────────────────────────────────────────────┐
│              PERSISTENT STORAGE (Volumes)                    │
│  - /home/frappe/frappe-bench/sites (LMS data)               │
│  - /home/frappe/frappe-bench/apps (Code)                    │
│  - /data (Redis data)                                        │
└──────────────────────────────────────────────────────────────┘
```

---

## Deployment Flow

```
START: You run gcloud-deploy.sh
│
├─ Phase 1: Create GCP Project
│  ├─ Create project
│  ├─ Enable APIs (Compute, SQL, etc.)
│  └─ Create service account
│
├─ Phase 2: Create Cloud SQL Database
│  ├─ Create MariaDB instance (f1-micro, always-free)
│  ├─ Set root password
│  ├─ Create database "lms"
│  ├─ Create user "lms-user"
│  └─ Get Cloud SQL IP address
│
├─ Phase 3: Create Compute Engine VM
│  ├─ Create e2-micro instance (always-free)
│  ├─ Attach 30GB boot disk
│  ├─ Add 20GB data disk
│  └─ Startup script (installs Docker)
│
├─ Phase 4: Configure Firewall
│  ├─ Allow port 22 (SSH)
│  ├─ Allow port 80 (HTTP → redirect to HTTPS)
│  └─ Allow port 443 (HTTPS)
│
├─ Phase 5: Authorize VM ↔ Cloud SQL
│  ├─ Get VM's internal IP
│  └─ Add to Cloud SQL allowed networks
│
└─ READY FOR DOCKER DEPLOYMENT
   │
   ├─ SSH into VM
   ├─ Clone LMS repo
   ├─ Set environment variables (.env)
   └─ Run docker-compose -f docker-compose.gcloud.yml up -d
      │
      ├─ Pull Redis image
      ├─ Pull Frappe/Bench image
      ├─ Pull Caddy image
      │
      ├─ Start Redis container
      ├─ Run init-gcloud.sh
      │  ├─ Wait for Cloud SQL connection
      │  ├─ Create bench environment
      │  ├─ Install LMS app
      │  └─ Create default site
      │
      ├─ Start Caddy container
      │  ├─ Read Caddyfile
      │  ├─ Request HTTPS cert from Let's Encrypt
      │  └─ Start reverse proxy
      │
      └─ LMS LIVE ✅
```

---

## Cost Flow (Google Cloud)

```
$0/month (Always-Free Tier)
│
├─ e2-micro VM
│  ├─ 0.25–2GB RAM
│  ├─ 1 vCPU
│  ├─ 30GB boot disk (free first 12 months, then $1.50/mo)
│  └─ Runs 24/7 (included in always-free)
│
├─ Cloud SQL (f1-micro)
│  ├─ 3.75GB RAM
│  ├─ 10GB SSD storage
│  ├─ Daily backups (automatic)
│  └─ $0/month forever (truly always-free)
│
├─ Cloud Storage
│  ├─ 5GB/month free
│  ├─ $0.02/GB over 5GB
│  └─ Use for backups
│
├─ Network Egress
│  ├─ 1GB/month free
│  ├─ $0.12/GB over 1GB
│  └─ Minimize with Cloudflare CDN (free)
│
└─ Domain
   └─ ~$1/month ($10–12/year)
      
TOTAL: $1–3/month FOREVER
```

---

## User Traffic Flow

```
1. User opens browser
   https://lms.yourdomain.com
   │
   │ (DNS lookup)
   ▼
2. Resolves to: <your-vm-ip>
   │
   │ (HTTPS request, port 443)
   ▼
3. Caddy reverse proxy
   ├─ Verifies HTTPS certificate (auto-renewed)
   ├─ Checks cache for response
   ├─ Compresses response (gzip)
   └─ Routes to Frappe app
   │
4. Frappe application
   ├─ Process request
   ├─ Query database (Cloud SQL)
   ├─ Get data from Redis cache
   └─ Render HTML/JSON
   │
5. Response back through Caddy
   │
6. Browser displays LMS
   ✅ User sees: Course list, student dashboard, etc.
```

---

## Deployment Timeline

```
Time  Action                          Result
────  ──────────────────────────────  ─────────────────────────
0     Start gcloud-deploy.sh          ✓ Script runs
5     GCP project created             ✓ Project ready
10    Cloud SQL created               ✓ Database running
15    Compute Engine VM created       ✓ VM running
20    Firewall rules configured       ✓ Network secure
25    SSH into VM                     ✓ Connected
30    Clone LMS repo                  ✓ Code ready
35    Set environment variables       ✓ Config ready
40    docker-compose up -d            ✓ Containers starting
50    Frappe initialization           ✓ Site created
60    Caddy HTTPS setup               ✓ Cert generated
70    Point domain to VM IP           ✓ DNS updated
75    Wait for DNS propagation        ✓ 5–30 minutes
90    Access https://lms.yourdomain  ✓ LIVE!
```

---

## File Organization

```
frappe-lms/
│
├── 📖 DEPLOYMENT_COMPLETE.md          ← Package summary (you are here)
├── 📖 GCLOUD_QUICKSTART.md            ← 5-minute quick start
├── 📖 GOOGLE_CLOUD_DEPLOYMENT.md      ← Complete reference
├── 💰 HOSTING_COST_ANALYSIS.md        ← Cost comparison
├── 📋 DEPLOYMENT_README.md            ← Overview & index
│
├── 🚀 gcloud-deploy.sh                ← Run this first!
│
├── frappe-learning/
│   ├── 🐳 docker-compose.gcloud.yml  ← Use for GCP deployment
│   ├── 🐳 docker-compose.yml         ← Use for local dev
│   ├── 🐳 docker-compose.persistent-image.yml
│   │
│   ├── 🔒 Caddyfile.gcloud           ← HTTPS config
│   ├── 🔒 Caddyfile                  ← Template (edit this)
│   │
│   ├── ⚙️  init-gcloud.sh            ← Cloud SQL init
│   ├── ⚙️  init.sh                   ← Local init
│   │
│   ├── .env                           ← Environment (create this)
│   ├── .env.example                   ← Reference
│   │
│   └── ... (LMS source code)
│
└── ... (Other LMS files)
```

---

## Decision Tree: Which File to Use

```
Do you want to deploy
on Google Cloud?
│
└─ YES
   │
   ├─ Do you want SPEED?
   │  └─ YES → Run gcloud-deploy.sh
   │  └─ NO  → Read GOOGLE_CLOUD_DEPLOYMENT.md
   │
   ├─ Do you want to understand COSTS?
   │  └─ YES → Read HOSTING_COST_ANALYSIS.md
   │  └─ NO  → Skip to deployment
   │
   ├─ What's your TIME budget?
   │  ├─ 5 min  → GCLOUD_QUICKSTART.md
   │  ├─ 30 min → GOOGLE_CLOUD_DEPLOYMENT.md (Phases 1–7)
   │  └─ 2 hrs  → Read everything!
   │
   └─ Are you ready to deploy?
      └─ YES → gcloud-deploy.sh + docker-compose.gcloud.yml
      └─ NO  → Read DEPLOYMENT_COMPLETE.md (this file)
```

---

## Configuration Relationships

```
gcloud-deploy.sh
│
├─ Creates → GCP Project
├─ Creates → Cloud SQL instance (with IP)
├─ Creates → VM instance
├─ Creates → Static IP
├─ Creates → Firewall rules
│
└─ Outputs → Connection details
   │
   └─ Used by → docker-compose.gcloud.yml
      │
      ├─ DB_HOST (Cloud SQL IP)
      ├─ DB_USER (lms-user)
      ├─ DB_PASSWORD (from gcloud-deploy output)
      │
      └─ Starts containers
         │
         ├─ Redis (cache)
         ├─ Frappe app (with init-gcloud.sh)
         └─ Caddy (with Caddyfile.gcloud)
```

---

## Scaling Diagram

```
START: Always-Free Tier
└─ e2-micro VM ($0)
   └─ Cloud SQL f1-micro ($0)
      └─ Supports: 100–500 concurrent users
         
SCALE 1: When hitting CPU limits
└─ Upgrade to e2-small ($10.65/mo)
   └─ Cloud SQL f1-micro ($0)
      └─ Supports: 500–1000 concurrent users
         
SCALE 2: When hitting disk/CPU limits
└─ Upgrade to e2-medium ($21.31/mo)
   └─ Upgrade to Cloud SQL small ($15/mo)
      └─ Supports: 1000–5000 concurrent users
         
SCALE 3: Enterprise
└─ Upgrade to n1-standard-2 ($50+/mo)
   └─ Upgrade to Cloud SQL large ($50+/mo)
      └─ Add Cloud CDN, Load Balancer, etc.
         └─ Supports: 10,000+ concurrent users
```

---

## Security Layers

```
INTERNET
│
├─ Layer 1: Domain Protection
│  └─ Use Cloudflare (free) for DDoS protection
│
├─ Layer 2: HTTPS/TLS
│  └─ Caddy with Let's Encrypt (auto-renewing)
│
├─ Layer 3: Firewall
│  └─ GCP Firewall (allow 22, 80, 443 only)
│
├─ Layer 4: Reverse Proxy
│  └─ Caddy (security headers, compression)
│
├─ Layer 5: Application
│  └─ Frappe (authentication, permissions)
│
├─ Layer 6: Database
│  └─ Cloud SQL (encrypted, IP-restricted)
│
└─ Layer 7: Backups
   └─ Cloud SQL daily backups + your own exports
```

---

## Success Metrics (After Deployment)

✅ **Technical**
- [ ] LMS accessible at `https://lms.yourdomain.com`
- [ ] HTTPS certificate auto-renewing
- [ ] Database backed up automatically
- [ ] CPU usage < 50%
- [ ] Disk usage < 70%

✅ **Cost**
- [ ] Monthly bill < $5
- [ ] Storage < 5GB
- [ ] Egress < 1GB
- [ ] No unexpected charges

✅ **Functionality**
- [ ] Can login with admin/admin
- [ ] Can create courses
- [ ] Can enroll students
- [ ] Can view course content
- [ ] SMTP working (emails sending)

---

**You're ready to deploy! 🚀**

Next step: Choose your deployment method
- Fast: `bash gcloud-deploy.sh`
- Detailed: Read `GOOGLE_CLOUD_DEPLOYMENT.md`
