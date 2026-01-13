# PowerShell script for Windows users
# Database Consistency Maintenance for Frappe LMS

param(
    [Parameter(Mandatory=$true)]
    [ValidateSet("backup", "check", "fix", "reset", "validate", "full-maintenance")]
    [string]$Action
)

function Run-BenchCommand {
    param([string]$Command)
    docker compose exec frappe bench --site lms.localhost $Command
}

function Backup-Database {
    Write-Host "Creating database backup..." -ForegroundColor Yellow
    $timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
    
    if (!(Test-Path ".\backups")) {
        New-Item -ItemType Directory -Path ".\backups" | Out-Null
    }
    
    docker compose exec mariadb mysqladmin -u root -p123 --all-databases > ".\backups\backup_$timestamp.sql"
    Write-Host "Database backup created: backup_$timestamp.sql" -ForegroundColor Green
}

function Test-DatabaseConsistency {
    Write-Host "Checking database consistency..." -ForegroundColor Yellow
    
    # Check for database integrity
    Write-Host "Running bench doctor..." -ForegroundColor Cyan
    Run-BenchCommand "doctor"
    
    # Check for missing migrations
    Write-Host "Checking for pending migrations..." -ForegroundColor Cyan
    Run-BenchCommand "show-pending-migrations"
    
    # Check for broken links
    Write-Host "Checking for broken links..." -ForegroundColor Cyan
    Run-BenchCommand "check-broken-links"
}

function Repair-DatabaseIssues {
    Write-Host "Fixing database inconsistencies..." -ForegroundColor Yellow
    
    # Run migrations
    Write-Host "Running database migrations..." -ForegroundColor Cyan
    Run-BenchCommand "migrate"
    
    # Rebuild global search
    Write-Host "Rebuilding global search index..." -ForegroundColor Cyan
    Run-BenchCommand "rebuild-global-search"
    
    # Clear all caches
    Write-Host "Clearing all caches..." -ForegroundColor Cyan
    Run-BenchCommand "clear-cache"
    Run-BenchCommand "clear-website-cache"
    
    # Reload doctypes
    Write-Host "Reloading doctypes..." -ForegroundColor Cyan
    Run-BenchCommand "reload-doc lms"
    
    # Build assets
    Write-Host "Building assets..." -ForegroundColor Cyan
    Run-BenchCommand "build"
}

function Reset-Database {
    $confirm = Read-Host "This will completely reset the database. Are you sure? (y/N)"
    if ($confirm -eq "y" -or $confirm -eq "Y") {
        Write-Host "Backing up current database before reset..." -ForegroundColor Yellow
        Backup-Database
        
        Write-Host "Resetting database..." -ForegroundColor Red
        Run-BenchCommand "reinstall"
        
        Write-Host "Database reset completed!" -ForegroundColor Green
    } else {
        Write-Host "Database reset cancelled." -ForegroundColor Yellow
    }
}

function Test-Configuration {
    Write-Host "Validating configuration..." -ForegroundColor Yellow
    
    # Check site configuration
    Write-Host "Checking site configuration..." -ForegroundColor Cyan
    Run-BenchCommand "show-config"
    
    # Check system status
    Write-Host "Checking container status..." -ForegroundColor Cyan
    docker compose ps
    
    # Check logs for errors
    Write-Host "Checking recent logs for errors..." -ForegroundColor Cyan
    $logs = docker compose logs frappe --tail 50
    $errors = $logs | Select-String -Pattern "error" -CaseSensitive:$false
    if ($errors) {
        Write-Host "Recent errors found:" -ForegroundColor Red
        $errors | ForEach-Object { Write-Host $_.Line -ForegroundColor Red }
    } else {
        Write-Host "No recent errors found" -ForegroundColor Green
    }
}

# Main execution
switch ($Action) {
    "backup" {
        Backup-Database
    }
    "check" {
        Test-DatabaseConsistency
    }
    "fix" {
        Repair-DatabaseIssues
    }
    "reset" {
        Reset-Database
    }
    "validate" {
        Test-Configuration
    }
    "full-maintenance" {
        Write-Host "Running full maintenance cycle..." -ForegroundColor Green
        Backup-Database
        Test-DatabaseConsistency
        Repair-DatabaseIssues
        Test-Configuration
        Write-Host "Full maintenance completed!" -ForegroundColor Green
    }
}

Write-Host "`nMaintenance operation completed." -ForegroundColor Green