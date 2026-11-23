# Nạp dữ liệu demo vào PostgreSQL trong Docker bằng Get-Content.
# Chạy SAU khi backend đã khởi động ít nhất một lần (để Flyway tạo bảng).
#   .\demo-data\load_demo_data.ps1
param(
  [string]$Container = "budgetbuddy-postgres",
  [string]$Db   = "budgetbuddydb",
  [string]$User = "budgetbuddy",
  [string]$SqlFile = (Join-Path $PSScriptRoot "demo_seed.sql")
)
# Ép UTF-8 khi truyền qua pipe (PowerShell 5.1 mặc định ASCII sẽ làm hỏng tiếng Việt)
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)

Get-Content -Path $SqlFile -Raw -Encoding UTF8 |
  docker exec -i -e PGCLIENTENCODING=UTF8 $Container psql -v ON_ERROR_STOP=1 -U $User -d $Db -f -
if ($LASTEXITCODE -ne 0) { Write-Error "Nạp dữ liệu thất bại (xem lỗi phía trên)."; exit 1 }
Write-Host "Hoàn tất. Đăng nhập: demo@budgetbuddy.vn / demo123" -ForegroundColor Green
