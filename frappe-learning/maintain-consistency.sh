#!/bin/bash

# Database Consistency Maintenance Script

echo "=== Frappe LMS Database Consistency Check ==="

# Function to run bench commands
run_bench_command() {
    docker compose exec frappe bench --site lms.localhost $1
}

# Function to backup database
backup_database() {
    echo "Creating database backup..."
    timestamp=$(date +%Y%m%d_%H%M%S)
    mkdir -p ./backups
    docker compose exec mariadb mysqldump -u root -p123 --all-databases > "./backups/backup_${timestamp}.sql"
    echo "Database backup created: backup_${timestamp}.sql"
}

# Function to check database consistency
check_database_consistency() {
    echo "Checking database consistency..."
    
    # Check for database integrity
    run_bench_command "doctor"
    
    # Check for missing migrations
    echo "Checking for pending migrations..."
    run_bench_command "show-pending-migrations"
    
    # Check for broken links
    echo "Checking for broken links..."
    run_bench_command "check-broken-links"
}

# Function to fix database inconsistencies
fix_database_issues() {
    echo "Fixing database inconsistencies..."
    
    # Run migrations
    echo "Running database migrations..."
    run_bench_command "migrate"
    
    # Rebuild global search
    echo "Rebuilding global search index..."
    run_bench_command "rebuild-global-search"
    
    # Clear all caches
    echo "Clearing all caches..."
    run_bench_command "clear-cache"
    run_bench_command "clear-website-cache"
    
    # Reload doctypes
    echo "Reloading doctypes..."
    run_bench_command "reload-doc lms"
    
    # Build assets
    echo "Building assets..."
    run_bench_command "build"
}

# Function to reset database (use with caution)
reset_database() {
    read -p "This will completely reset the database. Are you sure? (y/N): " confirm
    if [ "$confirm" = "y" ] || [ "$confirm" = "Y" ]; then
        echo "Backing up current database before reset..."
        backup_database
        
        echo "Resetting database..."
        run_bench_command "reinstall"
        
        echo "Database reset completed!"
    else
        echo "Database reset cancelled."
    fi
}

# Function to validate configuration
validate_configuration() {
    echo "Validating configuration..."
    
    # Check site configuration
    run_bench_command "show-config"
    
    # Check system status
    docker compose ps
    
    # Check logs for errors
    echo "Checking recent logs for errors..."
    docker compose logs frappe --tail 50 | grep -i error || echo "No recent errors found"
}

# Main menu
case "$1" in
    "backup")
        backup_database
        ;;
    "check")
        check_database_consistency
        ;;
    "fix")
        fix_database_issues
        ;;
    "reset")
        reset_database
        ;;
    "validate")
        validate_configuration
        ;;
    "full-maintenance")
        echo "Running full maintenance cycle..."
        backup_database
        check_database_consistency
        fix_database_issues
        validate_configuration
        echo "Full maintenance completed!"
        ;;
    *)
        echo "Usage: $0 {backup|check|fix|reset|validate|full-maintenance}"
        echo ""
        echo "Commands:"
        echo "  backup           - Create database backup"
        echo "  check            - Check database consistency"
        echo "  fix              - Fix database inconsistencies"
        echo "  reset            - Reset database (use with caution)"
        echo "  validate         - Validate configuration"
        echo "  full-maintenance - Run complete maintenance cycle"
        exit 1
        ;;
esac