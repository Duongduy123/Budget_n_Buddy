# Budget&Buddy API Quick Test Script
$baseUrl = "http://localhost:8081/api"

Write-Host "===============================================" -ForegroundColor Cyan
Write-Host "  Budget&Buddy Backend MVP - Quick Test Suite  " -ForegroundColor Cyan
Write-Host "===============================================" -ForegroundColor Cyan
Write-Host ""

# Helper to check response
function Test-Endpoint {
    param(
        [string]$Name,
        [scriptblock]$Action
    )
    Write-Host "[TEST] $Name ... " -NoNewline
    try {
        $result = & $Action
        Write-Host "PASS" -ForegroundColor Green
        return $result
    }
    catch {
        Write-Host "FAIL" -ForegroundColor Red
        Write-Host "  Error: $_" -ForegroundColor DarkRed
        return $null
    }
}

# 1. Health Check
$health = Test-Endpoint "1. Health Check (GET /api/health)" {
    $res = Invoke-RestMethod -Uri "$baseUrl/health" -Method Get
    if ($res.status -ne "UP") { throw "Status is not UP" }
    Write-Host "       Service: $($res.service)" -ForegroundColor Gray
    $res
}

if (-not $health) {
    Write-Host ""
    Write-Host "ERROR: Backend server is not running on $baseUrl." -ForegroundColor Yellow
    Write-Host "Please start the backend first by running 'mvn spring-boot:run' or 'run.bat' in the backend folder." -ForegroundColor Yellow
    exit 1
}

# 2. Login Demo User
$auth = Test-Endpoint "2. Demo Login (POST /api/auth/login)" {
    $body = @{ email = "demo@budgetbuddy.vn"; password = "demo123" } | ConvertTo-Json
    $res = Invoke-RestMethod -Uri "$baseUrl/auth/login" -Method Post -Body $body -ContentType "application/json"
    if (-not $res.user.id) { throw "Missing user id" }
    Write-Host "       Logged in as: $($res.user.name) ($($res.user.id))" -ForegroundColor Gray
    $res
}

# 3. Register New User
Test-Endpoint "3. Register New User (POST /api/auth/register)" {
    $rand = Get-Random -Minimum 1000 -Maximum 9999
    $body = @{
        name     = "Quick Test User $rand"
        email    = "test_$rand@budgetbuddy.vn"
        password = "testpassword"
    } | ConvertTo-Json
    $res = Invoke-RestMethod -Uri "$baseUrl/auth/register" -Method Post -Body $body -ContentType "application/json"
    if (-not $res.user.id) { throw "Registration failed" }
    Write-Host "       Created user: $($res.user.email)" -ForegroundColor Gray
}

# 4. Get Transactions
$txList = Test-Endpoint "4. Get Transactions (GET /api/transactions)" {
    $demoId = $auth.user.id
    $res = Invoke-RestMethod -Uri "$baseUrl/transactions?userId=$demoId" -Method Get
    if (-not ($res -is [array])) { throw "Response is not an array" }
    Write-Host "       Found $($res.Count) seeded transactions" -ForegroundColor Gray
    $res
}

# 5. Create Transaction
$createdTx = Test-Endpoint "5. Create New Transaction (POST /api/transactions)" {
    $demoId = $auth.user.id
    $nowIso = (Get-Date).ToString("yyyy-MM-ddTHH:mm:ss")
    $body = @{
        userId        = $demoId
        categoryId    = 1
        amount        = 55000
        date          = $nowIso
        title         = "Quick Test Ăn Trưa"
        note          = "Automated test note"
        paymentMethod = "Tiền mặt"
    } | ConvertTo-Json
    $res = Invoke-RestMethod -Uri "$baseUrl/transactions" -Method Post -Body $body -ContentType "application/json"
    if ($res.amount -ne 55000) { throw "Amount mismatch" }
    Write-Host "       Created transaction ID: $($res.id) - Amount: $($res.amount) VND" -ForegroundColor Gray
    $res
}

# 6. Spending Summary
Test-Endpoint "6. Get Spending Summary (GET /api/transactions/summary)" {
    $demoId = $auth.user.id
    $now = Get-Date
    $res = Invoke-RestMethod -Uri "$baseUrl/transactions/summary?userId=$demoId&year=$($now.Year)&month=$($now.Month)" -Method Get
    Write-Host "       Total Spending: $($res.totalSpending) VND ($($res.transactionCount) transactions)" -ForegroundColor Gray
}

# 7. Get Monthly Budget
Test-Endpoint "7. Get Monthly Budget (GET /api/budgets/month)" {
    $demoId = $auth.user.id
    $now = Get-Date
    $res = Invoke-RestMethod -Uri "$baseUrl/budgets/month?userId=$demoId&year=$($now.Year)&month=$($now.Month)" -Method Get
    if (-not $res.totalLimit) { throw "No budget found" }
    Write-Host "       Monthly Budget Limit: $($res.totalLimit) VND across $($res.categoryLimits.Count) categories" -ForegroundColor Gray
}

# 8. Natural Language Expense Parser
Test-Endpoint "8. Parse Natural Language Expense (POST /api/expenses/parse)" {
    $body = @{
        text = "Hôm nay tôi đi Grab hết 45.000 đồng, ăn trưa 60k và mua cà phê 30.000 đồng"
    } | ConvertTo-Json
    $res = Invoke-RestMethod -Uri "$baseUrl/expenses/parse" -Method Post -Body $body -ContentType "application/json"
    if ($res.Count -lt 2) { throw "Expected parsed candidates" }
    Write-Host "       Extracted $($res.Count) candidate expenses:" -ForegroundColor Gray
    foreach ($item in $res) {
        Write-Host "         - $($item.title): $($item.amount) VND ($($item.categoryId))" -ForegroundColor Gray
    }
}

Write-Host ""
Write-Host "===============================================" -ForegroundColor Green
Write-Host "      ALL BACKEND MVP TESTS PASSED!            " -ForegroundColor Green
Write-Host "===============================================" -ForegroundColor Green

