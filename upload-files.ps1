# PowerShell script to upload files to server
# Run this from PowerShell in the project directory

$server = "root@YOUR_SERVER_IP"  # Set your server IP before running
$remotePath = "/opt/docker-services"

Write-Host "Creating directories on server..." -ForegroundColor Yellow
ssh $server "mkdir -p $remotePath/nginx/sites-enabled"
ssh $server "mkdir -p $remotePath/mysql"

Write-Host "Uploading files..." -ForegroundColor Yellow

# Upload individual files
scp docker-compose.yml "${server}:${remotePath}/"
scp env.example "${server}:${remotePath}/"
scp deploy-server.sh "${server}:${remotePath}/"

# Upload nginx files
scp nginx/nginx.conf "${server}:${remotePath}/nginx/"
scp nginx/sites-enabled/default.conf "${server}:${remotePath}/nginx/sites-enabled/"

# Upload mysql files (if exists)
if (Test-Path "mysql/init.sql") {
    scp mysql/init.sql "${server}:${remotePath}/mysql/"
}

# Upload SSL example if exists
if (Test-Path "nginx/sites-enabled/default-ssl.conf.example") {
    scp nginx/sites-enabled/default-ssl.conf.example "${server}:${remotePath}/nginx/sites-enabled/"
}

Write-Host "Upload complete!" -ForegroundColor Green
Write-Host ""
Write-Host "Verify files on server:" -ForegroundColor Cyan
Write-Host "ssh $server 'ls -la $remotePath'"
