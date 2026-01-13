# Frappe LMS Deployment - Complete Guide

## Overview

This repository now includes complete documentation and automation for deploying Frappe LMS to the internet with **minimal cost** (~$1–3/month using Google Cloud's always-free tier).

---

## 📁 Deployment Files Created

| File | Purpose |
|------|---------|
| **GCLOUD_QUICKSTART.md** | 📱 5-minute quick start (recommended for beginners) |
| **GOOGLE_CLOUD_DEPLOYMENT.md** | 📚 Comprehensive guide with all details & troubleshooting |
| **gcloud-deploy.sh** | 🚀 Automated setup script (creates project, DB, VM in 1 command) |
| **docker-compose.gcloud.yml** | 🐳 Docker Compose optimized for Google Cloud + Cloud SQL |
| **Caddyfile.gcloud** | 🔒 Auto-HTTPS configuration with Let's Encrypt |
| **init-gcloud.sh** | ⚙️ Initialization script for Cloud SQL setup |

---

## 💰 Cost Summary

### Best Option: Google Cloud Always-Free Tier

| Service | Monthly Cost | What's Included |
|---------|--------------|-----------------|
| **e2-micro VM** | $0 | 1 instance, 0.25–2GB RAM, 24/7 |
| **Cloud SQL** | $0 | 10GB storage, daily backups, f1-micro tier |
| **Storage** | $0 | 5GB Cloud Storage (free forever) |
| **Network** | $0 | 1GB/month egress |
| **Domain name** | ~$1 | `.com` domain, 1st year ~$10 |
| **TOTAL** | **~$1–3/month** | **Always-free tier** |

**After 1 year:** Still ~$1–3/month (no overage if you stay within limits)

---

## 🚀 Quick Start (Choose One)

### Option 1: Fully Automated (5 minutes) ✅ RECOMMENDED

```bash
# 1. Clone repo
git clone https://github.com/frappe/lms.git
cd lms

# 2. Run automation script
bash gcloud-deploy.sh

# 3. SSH and deploy
gcloud compute ssh frappe-lms-vm --zone=us-central1-a

# Inside VM:
cd /opt/frappe-lms/lms/frappe-learning
docker-compose -f docker-compose.gcloud.yml up -d
```

**Done!** Your LMS is running at `http://<VM-IP>:8000`

### Option 2: Manual Step-by-Step (30 minutes)

Follow the detailed guide in `GOOGLE_CLOUD_DEPLOYMENT.md` (Phases 1–7)

---

## 📖 Documentation

### For Quick Setup
👉 **Start here:** `GCLOUD_QUICKSTART.md`
- Pre-deployment checklist
- 5-minute setup guide
- Login credentials
- Daily operations
- Cost breakdown

### For Complete Reference
👉 **Deep dive:** `GOOGLE_CLOUD_DEPLOYMENT.md`
- All 7 phases (project creation → HTTPS)
- Cost optimization tips
- Monitoring & scaling
- Backup strategy
- Troubleshooting

---

## 🔑 Key Features

✅ **Always-Free Tier:** $0 infrastructure costs forever  
✅ **Auto-HTTPS:** Caddy with Let's Encrypt (automatic renewal)  
✅ **Auto-Backups:** Cloud SQL daily backups included  
✅ **Scalable:** Upgrade when you grow (>500 concurrent users)  
✅ **No Maintenance:** Google manages infrastructure  
✅ **Full Control:** SSH access, customize everything  

---

## 📊 Hosting Options Comparison

| Option | Cost/Month | Maintenance | Best For |
|--------|-----------|-------------|----------|
| **Google Cloud Free Tier** | $1–3 | Minimal | Small–medium LMS (100–500 users) |
| **DigitalOcean VPS** | $4–6 | Moderate | If you want traditional VPS |
| **Railway.app** | $20–25 | Minimal | If you prefer managed platform |
| **AWS Free Tier (Y1)** | $0–12 | Moderate | If you prefer AWS ecosystem |

---

## 📋 Setup Checklist

- [ ] Google Cloud account created (https://cloud.google.com/free)
- [ ] gcloud CLI installed
- [ ] Domain name purchased (optional for testing)
- [ ] Run `gcloud-deploy.sh` (or follow manual steps)
- [ ] SSH into VM
- [ ] Deploy LMS with `docker-compose.gcloud.yml`
- [ ] Point domain A record to VM IP
- [ ] Enable HTTPS with Caddy
- [ ] Change admin password
- [ ] Set up SMTP for emails (optional)
- [ ] Configure backups (optional, already automatic)

---

## 🎯 Next Steps

### Immediate (Get Live)
1. Follow `GCLOUD_QUICKSTART.md`
2. Deploy LMS
3. Test at `http://<VM-IP>:8000`
4. Point domain DNS
5. Enable HTTPS

### Short-term (Production Ready)
1. Configure SMTP (SendGrid, Mailgun)
2. Set up monitoring alerts
3. Test backups and restore
4. Secure database access

### Long-term (Scale & Optimize)
1. Monitor costs weekly (should stay ~$1–3/month)
2. Archive old course data
3. Upgrade VM only if needed (>500 concurrent users)
4. Add CDN for static assets (Cloudflare)

---

## 🆘 Support

### For Deployment Issues
→ See **Troubleshooting** section in `GOOGLE_CLOUD_DEPLOYMENT.md`

### For Frappe LMS Issues
→ Visit https://github.com/frappe/lms/issues

### For Google Cloud Issues
→ Visit https://cloud.google.com/support

---

## 📝 Cost Assumptions

✅ **Based on realistic usage:**
- Small–medium LMS (100–500 concurrent users)
- <1GB/month network egress (cache static assets)
- <10GB storage (CloudSQL max free: 10GB)
- <5GB backups (Cloud Storage free: 5GB/month)

⚠️ **If you exceed limits:**
- Storage overage: +$0.02/GB/month
- Egress overage: +$0.12/GB/month
- CPU/RAM upgrade: +$10–25/month

---

## 🔒 Security Notes

✅ **What's Included:**
- HTTPS/TLS (auto-renewing)
- Firewall rules (SSH/HTTP/HTTPS only)
- Daily backups
- Cloud SQL security

📋 **To-Do:**
- Change default admin password
- Restrict SSH to your IP only
- Configure SMTP authentication
- Monitor access logs
- Enable Cloud SQL SSL (in `GOOGLE_CLOUD_DEPLOYMENT.md`)

---

## 📞 Questions?

1. **"Is $1–3/month really possible?"**
   → Yes! Google's always-free tier is permanent. You only pay for what exceeds limits.

2. **"What if my LMS grows to 1000+ users?"**
   → Upgrade VM to e2-small (~$10/month) or e2-standard (~$25/month). Database stays included in always-free tier if you stay <10GB.

3. **"Can I migrate from my local machine?"**
   → Yes! Your docker-compose files are portable. Just sync volumes to Cloud Storage.

4. **"Do I need to manage backups?"**
   → No! Cloud SQL handles daily backups automatically. Optional: export to Cloud Storage monthly.

---

## 📚 Files in This Repository

```
frappe-lms/
├── GCLOUD_QUICKSTART.md                    # Quick start guide
├── GOOGLE_CLOUD_DEPLOYMENT.md              # Detailed guide
├── gcloud-deploy.sh                        # Automation script
├── README.md                               # Original LMS readme
└── frappe-learning/
    ├── docker-compose.gcloud.yml           # Optimized for GCP
    ├── Caddyfile.gcloud                    # HTTPS config
    ├── init-gcloud.sh                      # Cloud SQL init
    ├── docker-compose.yml                  # Local development
    ├── docker-compose.persistent-image.yml # With pre-built image
    └── ... (other LMS files)
```

---

## 🎉 Ready to Deploy?

**Choose your path:**

1. **Quick & Automated** (5 min) → `bash gcloud-deploy.sh` → `GCLOUD_QUICKSTART.md`
2. **Detailed & Manual** (30 min) → `GOOGLE_CLOUD_DEPLOYMENT.md`
3. **On Your VPS** (45 min) → See "VPS Setup" section in `GOOGLE_CLOUD_DEPLOYMENT.md`

---

**Let's get your LMS live! 🚀**

Questions? Check the guides above or open an issue on GitHub.
