#!/bin/bash
# Google Cloud Frappe LMS Deployment Script
# Automates: Project creation, Cloud SQL, VM creation, Docker setup
# Usage: bash gcloud-deploy.sh

set -e

# ===== CONFIGURATION =====
PROJECT_NAME="Frappe LMS"
REGION="us-central1"
ZONE="us-central1-a"
DB_ROOT_PASSWORD="$(openssl rand -base64 12)"
DB_USER_PASSWORD="$(openssl rand -base64 12)"
VM_NAME="frappe-lms-vm"
DB_NAME="frappe-lms-db"
IP_NAME="frappe-lms-ip"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

# ===== HELPER FUNCTIONS =====
log_info() {
    echo -e "${GREEN}[INFO]${NC} $1"
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $1"
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

# ===== PHASE 1: CREATE PROJECT =====
log_info "Phase 1: Creating GCP Project..."

PROJECT_ID="${PROJECT_NAME// /-}-$(date +%s)"
PROJECT_ID=$(echo "$PROJECT_ID" | tr '[:upper:]' '[:lower:]')

gcloud projects create $PROJECT_ID --name="$PROJECT_NAME" --set-as-default
gcloud config set project $PROJECT_ID

log_info "Project created: $PROJECT_ID"

# Enable required APIs
log_info "Enabling APIs..."
gcloud services enable compute.googleapis.com
gcloud services enable sqladmin.googleapis.com
gcloud services enable cloudresourcemanager.googleapis.com
gcloud services enable servicemanagement.googleapis.com

log_info "APIs enabled."

# ===== PHASE 2: CREATE CLOUD SQL DATABASE =====
log_info "Phase 2: Creating Cloud SQL Database..."

gcloud sql instances create $DB_NAME \
  --database-version=MYSQL_8_0 \
  --tier=db-f1-micro \
  --region=$REGION \
  --storage-type=PD_SSD \
  --storage-size=10GB \
  --assign-ip \
  --enable-bin-log \
  --backup-location=$REGION \
  --retained-backups-count=7 \
  --backup-start-time=03:00

log_info "Cloud SQL instance created: $DB_NAME"

# Set root password
gcloud sql users set-password root \
  --instance=$DB_NAME \
  --password="$DB_ROOT_PASSWORD" \
  --host=%

# Create database and user
gcloud sql databases create lms --instance=$DB_NAME

gcloud sql users create lms-user \
  --instance=$DB_NAME \
  --password="$DB_USER_PASSWORD"

# Get Cloud SQL IP
DB_HOST=$(gcloud sql instances describe $DB_NAME \
  --format='value(ipAddresses[0].ipAddress)')

log_info "Cloud SQL IP: $DB_HOST"

# ===== PHASE 3: CREATE COMPUTE ENGINE VM =====
log_info "Phase 3: Creating Compute Engine VM..."

gcloud compute instances create $VM_NAME \
  --zone=$ZONE \
  --machine-type=e2-micro \
  --boot-disk-size=30GB \
  --boot-disk-type=pd-standard \
  --image-family=debian-11 \
  --image-project=debian-cloud \
  --create-disk=auto-delete=yes,boot=no,size=20GB,type=pd-standard \
  --scopes=https://www.googleapis.com/auth/cloud-platform \
  --tags=lms-server \
  --metadata=enable-oslogin=true,startup-script='#!/bin/bash
curl -fsSL https://get.docker.com -o /tmp/get-docker.sh
sh /tmp/get-docker.sh
usermod -aG docker debian
curl -L "https://github.com/docker/compose/releases/latest/download/docker-compose-$(uname -s)-$(uname -m)" -o /usr/local/bin/docker-compose
chmod +x /usr/local/bin/docker-compose
'

log_info "VM created: $VM_NAME"

# Reserve static IP
log_info "Reserving static IP address..."

gcloud compute addresses create $IP_NAME --region=$REGION

gcloud compute instances add-access-config $VM_NAME \
  --zone=$ZONE \
  --address=$IP_NAME \
  --access-config-name="External NAT"

# Get external IP
VM_IP=$(gcloud compute addresses describe $IP_NAME \
  --region=$REGION \
  --format='value(address)')

log_info "VM External IP: $VM_IP"

# ===== PHASE 4: CONFIGURE FIREWALL =====
log_info "Phase 4: Configuring firewall rules..."

gcloud compute firewall-rules create lms-allow-http-https-ssh \
  --allow=tcp:22,tcp:80,tcp:443 \
  --target-tags=lms-server \
  --source-ranges=0.0.0.0/0

log_info "Firewall rules created."

# ===== PHASE 5: AUTHORIZE VM TO ACCESS CLOUD SQL =====
log_info "Phase 5: Authorizing VM to access Cloud SQL..."

VM_INTERNAL_IP=$(gcloud compute instances describe $VM_NAME \
  --zone=$ZONE --format='value(networkInterfaces[0].networkIP)')

gcloud sql instances patch $DB_NAME \
  --allowed-networks=$VM_INTERNAL_IP

log_info "Cloud SQL authorized for VM IP: $VM_INTERNAL_IP"

# ===== OUTPUT SUMMARY =====
cat > /tmp/lms-deployment-info.txt << EOF
====================================
Frappe LMS Google Cloud Deployment
====================================

PROJECT ID:              $PROJECT_ID
REGION:                  $REGION
ZONE:                    $ZONE

VM DETAILS:
  Name:                  $VM_NAME
  IP Address:            $VM_IP
  Machine Type:          e2-micro (always-free)

DATABASE DETAILS:
  Instance:              $DB_NAME
  Host:                  $DB_HOST
  Root Password:         $DB_ROOT_PASSWORD
  LMS User:              lms-user
  LMS User Password:     $DB_USER_PASSWORD

NEXT STEPS:
1. SSH into VM:
   gcloud compute ssh $VM_NAME --zone=$ZONE

2. Clone LMS repository:
   sudo git clone https://github.com/frappe/lms.git /opt/frappe-lms

3. Deploy LMS with Docker Compose:
   cd /opt/frappe-lms/lms/frappe-learning
   docker-compose up -d

4. Access LMS:
   http://$VM_IP:8000 (or https://<your-domain> after DNS setup)

5. Point your domain to: $VM_IP

COST ESTIMATE:
  First 12 months:       ~$1/month (domain only)
  After 12 months:       ~$1-5/month (storage overage)

SECURITY REMINDERS:
  - Change default MySQL passwords
  - Restrict SSH access to your IP
  - Enable Cloud SQL SSL
  - Use Caddy/nginx with Let's Encrypt for HTTPS

For full guide, see: GOOGLE_CLOUD_DEPLOYMENT.md
====================================
EOF

cat /tmp/lms-deployment-info.txt
log_info "Deployment summary saved to: /tmp/lms-deployment-info.txt"

log_info "======================================"
log_info "GCP Setup Complete!"
log_info "======================================"
log_info "Next: SSH into VM and deploy LMS"
log_info "Command: gcloud compute ssh $VM_NAME --zone=$ZONE"
