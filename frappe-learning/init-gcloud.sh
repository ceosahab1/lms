#!/bin/bash
# init-gcloud.sh - Initialize Frappe LMS with Google Cloud SQL
# This script is called by docker-compose.gcloud.yml

set -e

echo "=========================================="
echo "Frappe LMS Cloud SQL Initialization"
echo "=========================================="

# Wait for database to be ready
echo "Waiting for Cloud SQL database..."
for i in {1..30}; do
    if nc -z $DB_HOST $DB_PORT 2>/dev/null; then
        echo "Database is ready!"
        break
    fi
    echo "Attempt $i/30: Waiting for database..."
    sleep 2
done

# Check if bench already exists
if [ -d "/home/frappe/frappe-bench" ]; then
    echo "Bench already exists, starting existing setup..."
    cd /home/frappe/frappe-bench
    
    # Ensure LMS app is installed
    if [ -d "apps/lms" ]; then
        echo "LMS app found, starting bench..."
        bench start
    else
        echo "LMS app not found, installing..."
        bench get-app lms
        bench --site ${SITE_NAME} install-app lms
        bench start
    fi
    exit 0
fi

echo "Creating new bench environment..."

# Set Node version (Frappe requirement)
export NODE_VERSION_DEVELOP="18.16.0"
export NVM_DIR="$HOME/.nvm"

# Initialize bench
echo "Initializing bench..."
bench init --skip-redis-config-generation frappe-bench

cd frappe-bench

# Configure Cloud SQL connection
echo "Configuring Cloud SQL connection..."
bench set-mariadb-host $DB_HOST
bench set-redis-cache-host redis://$REDIS_HOST:$REDIS_PORT/0
bench set-redis-queue-host redis://$REDIS_HOST:$REDIS_PORT/1
bench set-redis-socketio-host redis://$REDIS_HOST:$REDIS_PORT/2

# Remove redis and watch from Procfile (they run as separate containers)
echo "Updating Procfile..."
sed -i '/^redis:/d' ./Procfile
sed -i '/^watch:/d' ./Procfile

# Install LMS app
echo "Installing LMS app..."
bench get-app lms

# Create new site with Cloud SQL
echo "Creating LMS site..."
bench new-site ${SITE_NAME} \
  --force \
  --mariadb-root-password=${DB_PASSWORD} \
  --admin-password=${FRAPPE_USER_PASSWORD} \
  --db-host=${DB_HOST} \
  --db-port=${DB_PORT} \
  --db-name=${DB_NAME} \
  --no-mariadb-socket

# Install LMS app on the site
echo "Installing LMS app on site..."
bench --site ${SITE_NAME} install-app lms

# Configure developer mode (optional, disable in production)
if [ "${DEVELOPER_MODE}" = "1" ]; then
    echo "Enabling developer mode..."
    bench --site ${SITE_NAME} set-config developer_mode 1
    bench --site ${SITE_NAME} set-config disable_website_cache 1
fi

# Clear cache
echo "Clearing cache..."
bench --site ${SITE_NAME} clear-cache

# Set default site
bench use ${SITE_NAME}

# Start bench
echo "=========================================="
echo "Frappe LMS is starting..."
echo "=========================================="
echo "Site URL: http://${SITE_NAME}:8000"
echo "Admin User: Administrator"
echo "Admin Password: ${FRAPPE_USER_PASSWORD}"
echo "=========================================="

exec bench start
