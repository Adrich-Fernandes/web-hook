# run-project.ps1
# Automates the startup sequence of WebhookHub on Windows Localhost.

Clear-Host
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  WebhookHub Local Development Startup    " -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan

# 1. Start WSL Ubuntu and keep it awake
Write-Host "[wsl] Ensuring WSL Ubuntu is running and awake..." -ForegroundColor Yellow
$wslDistros = wsl --list --verbose | Out-String
if ($wslDistros -notmatch "Ubuntu.*Running") {
    # Start Ubuntu with a sleep infinity background task to keep it awake
    Start-Process -WindowStyle Hidden -FilePath "wsl.exe" -ArgumentList "-d Ubuntu -u root -- sleep infinity"
    Start-Sleep -Seconds 3
}

# 2. Start Redis inside WSL
Write-Host "[redis] Starting Redis service in WSL Ubuntu..." -ForegroundColor Yellow
wsl -d Ubuntu -u root -- service redis-server start | Out-Null
Start-Sleep -Seconds 1

# Check Redis status
$redisStatus = wsl -d Ubuntu -u root -- service redis-server status | Out-String
if ($redisStatus -match "Active: active \(running\)") {
    Write-Host "[redis] Redis is active and running!" -ForegroundColor Green
} else {
    Write-Error "Failed to start Redis service inside WSL Ubuntu. Please run 'wsl -d Ubuntu' and start it manually."
    exit 1
}

# 3. Detect WSL IP address
$wslIp = (wsl -d Ubuntu -u root -- hostname -I).Trim().Split()[0]
if (-not $wslIp) {
    Write-Error "Could not retrieve the WSL Ubuntu IP address."
    exit 1
}
Write-Host "[wsl] Detected WSL Ubuntu IP: $wslIp" -ForegroundColor Green

# 4. Dynamically update backend/.env with the correct REDIS_HOST
$envPath = Join-Path (Get-Item .).FullName "backend\.env"
if (Test-Path $envPath) {
    Write-Host "[env] Updating REDIS_HOST in backend/.env..." -ForegroundColor Yellow
    $envContent = Get-Content $envPath
    $updatedContent = @()
    $updated = $false
    foreach ($line in $envContent) {
        if ($line -like "REDIS_HOST=*") {
            $updatedContent += "REDIS_HOST=$wslIp"
            $updated = $true
        } else {
            $updatedContent += $line
        }
    }
    if (-not $updated) {
        $updatedContent += "REDIS_HOST=$wslIp"
    }
    $updatedContent | Out-File $envPath -Encoding utf8
    Write-Host "[env] Updated REDIS_HOST to $wslIp inside backend/.env" -ForegroundColor Green
} else {
    Write-Warning "backend/.env file not found. Please copy backend/.env.example to backend/.env."
}

# 5. Generate Prisma Client
Write-Host "[prisma] Generating Prisma Client..." -ForegroundColor Yellow
Push-Location backend
npx prisma generate
Pop-Location

# 6. Ask User how to launch servers
Write-Host "`nReady to launch! Select an option:" -ForegroundColor Cyan
Write-Host "1) Launch both Backend and Frontend in new terminal windows (Recommended)"
Write-Host "2) Output the manual commands to run"
Write-Host "3) Exit script"

$choice = Read-Host "Choice"

if ($choice -eq "1") {
    Write-Host "`n[launching] Spawning Backend (port 4000)..." -ForegroundColor Green
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoExit", "-Command", "cd backend; npm run dev"
    
    Write-Host "[launching] Spawning Frontend (port 5174)..." -ForegroundColor Green
    Start-Process -FilePath "powershell.exe" -ArgumentList "-NoExit", "-Command", "cd frontend; npm run dev"
    
    Write-Host "`nBoth processes launched in new windows. Keep this shell open to keep WSL awake." -ForegroundColor Cyan
} elseif ($choice -eq "2") {
    Write-Host "`nTo run the project manually, open separate terminal windows and run:" -ForegroundColor Cyan
    Write-Host "Backend:  cd backend; npm run dev" -ForegroundColor Green
    Write-Host "Frontend: cd frontend; npm run dev" -ForegroundColor Green
} else {
    Write-Host "`nExiting. WSL Ubuntu and Redis remain running." -ForegroundColor Yellow
}
