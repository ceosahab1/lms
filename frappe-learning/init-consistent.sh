#!/bin/bash

# Enhanced initialization script for consistent configuration
set -e

echo "Starting Frappe LMS initialization..."

# Check if bench already exists
if [ -d "/home/frappe/frappe-bench/apps/frappe" ]; then
    echo "Bench already exists, ensuring consistency..."
    cd frappe-bench
    
    # Ensure database consistency
    echo "Checking database consistency..."
    bench --site lms.localhost migrate
    bench --site lms.localhost clear-cache
    bench --site lms.localhost rebuild-global-search
    
    # Start the application
    bench start
else
    echo "Creating new bench with consistent configuration..."
    
    # Set up environment
    export PATH="${NVM_DIR}/versions/node/v${NODE_VERSION_DEVELOP}/bin/:${PATH}"
    
    # Initialize bench
    bench init --skip-redis-config-generation frappe-bench
    cd frappe-bench
    
    # Configure database and Redis connections
    echo "Configuring database connections..."
    bench set-mariadb-host mariadb
    bench set-redis-cache-host redis://redis:6379
    bench set-redis-queue-host redis://redis:6379
    bench set-redis-socketio-host redis://redis:6379
    
    # Remove conflicting services from Procfile
    sed -i '/redis/d' ./Procfile
    sed -i '/watch/d' ./Procfile
    
    # Get LMS application
    echo "Installing LMS application..."
    bench get-app lms
    
    # Create site with consistent configuration
    echo "Creating site with consistent configuration..."
    bench new-site lms.localhost \
        --force \
        --mariadb-root-password 123 \
        --admin-password admin \
        --no-mariadb-socket
    
    # Install LMS app
    echo "Installing LMS application..."
    bench --site lms.localhost install-app lms
    
    # Configure site settings
    echo "Configuring site settings..."
    bench --site lms.localhost set-config developer_mode 1
    bench --site lms.localhost set-config allow_cors "*"
    bench --site lms.localhost set-config host_name "http://lms.localhost:8000"
    
    # Set default site
    bench use lms.localhost
    
    # Clear cache and rebuild
    bench --site lms.localhost clear-cache
    bench --site lms.localhost rebuild-global-search
    
    echo "Initialization completed successfully!"
    
    # Start the application
    bench start
fi