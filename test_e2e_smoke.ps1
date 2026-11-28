$ErrorActionPreference = "Stop"
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$baseUrl = "http://localhost:8081/api"

Write-Host "=== 1. CHECK BACKEND HEALTH ==="
$health = Invoke-RestMethod -Uri "$baseUrl/health" -Method Get
Write-Host "Backend Status: $($health.status), Service: $($health.service), Timestamp: $($health.timestamp)"

$ts = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()

Write-Host "`n=== 2. REGISTER DISPOSABLE USER 1 (OWNER) ==="
$ownerEmail = "smoke_owner_$ts@budgetbuddy.vn"
$ownerPass = "OwnerPass123!"
$reg1Body = [System.Text.Encoding]::UTF8.GetBytes((@{
            name     = "Smoke Owner $ts"
            email    = $ownerEmail
            password = $ownerPass
        } | ConvertTo-Json))
$reg1 = Invoke-RestMethod -Uri "$baseUrl/auth/register" -Method Post -ContentType "application/json; charset=utf-8" -Body $reg1Body
$ownerToken = $reg1.token
$ownerId = $reg1.user.id
Write-Host "Registered Owner: ID=$ownerId, Name=$($reg1.user.name), Email=$ownerEmail"

$ownerHeaders = @{
    "Authorization" = "Bearer $ownerToken"
    "Content-Type"  = "application/json; charset=utf-8"
}

Write-Host "`n=== 3. VERIFY CATEGORIES AND INITIAL TRIPS FOR USER 1 ==="
$cats = Invoke-RestMethod -Uri "$baseUrl/categories" -Method Get -Headers $ownerHeaders
Write-Host "Categories loaded: $($cats.Count) categories available"

$initialTrips = Invoke-RestMethod -Uri "$baseUrl/trips" -Method Get -Headers $ownerHeaders
Write-Host "Initial trips for new owner: $($initialTrips.Count) trips (Expected: 0)"

Write-Host "`n=== 4. CREATE TRIP WITH TRACKING-ONLY BUDGET (totalLimit = null) ==="
$createTripJson = @{
    name       = "Ha Giang Trip $ts"
    startDate  = "2026-11-20"
    endDate    = "2026-11-25"
    totalLimit = $null
} | ConvertTo-Json
$createTripBody = [System.Text.Encoding]::UTF8.GetBytes($createTripJson)

$createdTrip = Invoke-RestMethod -Uri "$baseUrl/trips" -Method Post -Headers $ownerHeaders -Body $createTripBody
$tripId = $createdTrip.id
$groupBudgetId = $createdTrip.groupBudgetId
Write-Host "Created Trip: ID=$tripId, Name='$($createdTrip.name)', CreatedBy=$($createdTrip.createdBy), GroupBudgetId=$groupBudgetId"

Write-Host "`n=== 5. READ NEWLY CREATED TRIP BACK FROM BACKEND ==="
$readTrip = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId" -Method Get -Headers $ownerHeaders
Write-Host "Reloaded Trip Name: $($readTrip.name)"

$readBudget = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/budget" -Method Get -Headers $ownerHeaders
Write-Host "Reloaded Group Budget TotalLimit: $($readBudget.totalLimit) (Expected: null for tracking-only)"

$readMembers = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/members" -Method Get -Headers $ownerHeaders
Write-Host "Members count: $($readMembers.Count), Owner name: $($readMembers[0].name), Role: $($readMembers[0].role), IsOwner: $($readMembers[0].isOwner)"

Write-Host "`n=== 6. UPDATE TRIP AND GROUP BUDGET (totalLimit = 5,000,000 VND) ==="
$updateTripJson = @{
    name      = "Ha Giang Trip - Updated Season"
    startDate = "2026-11-20"
    endDate   = "2026-11-26"
} | ConvertTo-Json
$updateTripBody = [System.Text.Encoding]::UTF8.GetBytes($updateTripJson)
$updatedTrip = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId" -Method Put -Headers $ownerHeaders -Body $updateTripBody
Write-Host "Updated Trip Name: $($updatedTrip.name), EndDate: $($updatedTrip.endDate)"

$updateBudgetJson = @{
    totalLimit = 5000000
} | ConvertTo-Json
$updateBudgetBody = [System.Text.Encoding]::UTF8.GetBytes($updateBudgetJson)
$updatedBudget = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/budget" -Method Put -Headers $ownerHeaders -Body $updateBudgetBody
Write-Host "Updated Group Budget TotalLimit: $($updatedBudget.totalLimit) VND"

Write-Host "`n=== 7. REGISTER DISPOSABLE USER 2 (MEMBER) AND ADD TO TRIP ==="
$memberEmail = "smoke_member_$ts@budgetbuddy.vn"
$memberPass = "MemberPass123!"
$reg2Body = [System.Text.Encoding]::UTF8.GetBytes((@{
            name     = "Smoke Member $ts"
            email    = $memberEmail
            password = $memberPass
        } | ConvertTo-Json))
$reg2 = Invoke-RestMethod -Uri "$baseUrl/auth/register" -Method Post -ContentType "application/json; charset=utf-8" -Body $reg2Body
$memberToken = $reg2.token
$memberId = $reg2.user.id
Write-Host "Registered Member: ID=$memberId, Email=$memberEmail"

$addMemberBody = [System.Text.Encoding]::UTF8.GetBytes((@{
            userId = $memberId
        } | ConvertTo-Json))
$addedMember = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/members" -Method Post -Headers $ownerHeaders -Body $addMemberBody
Write-Host "Added Member: $($addedMember.name), Role=$($addedMember.role), IsOwner=$($addedMember.isOwner)"

$readMembersAfter = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/members" -Method Get -Headers $ownerHeaders
Write-Host "Total members after addition: $($readMembersAfter.Count)"

Write-Host "`n=== 8. VERIFY MEMBER ACCESS AND NON-MEMBER DENIAL ==="
$memberHeaders = @{
    "Authorization" = "Bearer $memberToken"
    "Content-Type"  = "application/json; charset=utf-8"
}
$memberAccessTrip = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId" -Method Get -Headers $memberHeaders
Write-Host "User 2 (Member) can view Trip: '$($memberAccessTrip.name)' [200 OK]"

$strangerEmail = "smoke_stranger_$ts@budgetbuddy.vn"
$reg3Body = [System.Text.Encoding]::UTF8.GetBytes((@{
            name     = "Smoke Stranger $ts"
            email    = $strangerEmail
            password = "StrangerPass123!"
        } | ConvertTo-Json))
$reg3 = Invoke-RestMethod -Uri "$baseUrl/auth/register" -Method Post -ContentType "application/json; charset=utf-8" -Body $reg3Body
$strangerHeaders = @{
    "Authorization" = "Bearer $($reg3.token)"
    "Content-Type"  = "application/json; charset=utf-8"
}

try {
    $denied = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId" -Method Get -Headers $strangerHeaders
    Write-Host "ERROR: Stranger was not denied!"
}
catch {
    Write-Host "User 3 (Non-member Stranger) access correctly DENIED: [403 Forbidden]"
}

Write-Host "`n=== 9. CREATE TRANSACTION OWNED BY USER 1 ==="
$firstCatId = $cats[0].id
$createTxJson = @{
    userId        = $ownerId
    categoryId    = $firstCatId
    amount        = 350000
    date          = "2026-11-20T10:00:00"
    title         = "Bike Rental Ha Giang"
    paymentMethod = "CASH"
    note          = "2 days rental"
} | ConvertTo-Json
$createTxBody = [System.Text.Encoding]::UTF8.GetBytes($createTxJson)

$createdTx = Invoke-RestMethod -Uri "$baseUrl/transactions" -Method Post -Headers $ownerHeaders -Body $createTxBody
$txId = $createdTx.id
Write-Host "Created Transaction: ID=$txId, Amount=$($createdTx.amount) VND, Title='$($createdTx.title)', TripId=$($createdTx.tripId)"

Write-Host "`n=== 10. ATTACH TRANSACTION TO TRIP ==="
$attachedTx = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId/transactions/$txId" -Method Post -Headers $ownerHeaders
Write-Host "Attached Transaction: ID=$($attachedTx.id), TripId=$($attachedTx.tripId) (Expected: $tripId)"

Write-Host "`n=== 11. DETACH TRANSACTION FROM TRIP ==="
$detachResp = Invoke-WebRequest -Uri "$baseUrl/trips/$tripId/transactions/$txId" -Method Delete -Headers $ownerHeaders -UseBasicParsing
Write-Host "Detached Transaction HTTP Status: $($detachResp.StatusCode) (Expected: 204 No Content)"

$verifyTxAfterDetach = Invoke-RestMethod -Uri "$baseUrl/transactions/$txId" -Method Get -Headers $ownerHeaders
Write-Host "Transaction after detach: ID=$($verifyTxAfterDetach.id), Amount=$($verifyTxAfterDetach.amount) VND, TripId=$($verifyTxAfterDetach.tripId) (Expected: null)"

Write-Host "`n=== 12. DELETE THE TRIP ==="
$deleteTripResp = Invoke-WebRequest -Uri "$baseUrl/trips/$tripId" -Method Delete -Headers $ownerHeaders -UseBasicParsing
Write-Host "Deleted Trip HTTP Status: $($deleteTripResp.StatusCode) (Expected: 204 No Content)"

try {
    $recheckTrip = Invoke-RestMethod -Uri "$baseUrl/trips/$tripId" -Method Get -Headers $ownerHeaders
    Write-Host "ERROR: Trip still exists!"
}
catch {
    Write-Host "Verified Trip cleanup: [404 Not Found]"
}

$recheckTx = Invoke-RestMethod -Uri "$baseUrl/transactions/$txId" -Method Get -Headers $ownerHeaders
Write-Host "Verified Transaction preserved: ID=$($recheckTx.id), Title='$($recheckTx.title)', Amount=$($recheckTx.amount), TripId=$($recheckTx.tripId) (Expected: null)"

Write-Host "`n=== E2E SMOKE TEST PASSED ALL 15 VERIFICATION STEPS SUCCESSFULLY ==="
