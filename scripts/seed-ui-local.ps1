# Seeds fictional UI accounts through the real API. Run only against the local
# Development API configured with the local PostgreSQL database in .env.
[CmdletBinding()]
param([string]$ApiBase = 'http://127.0.0.1:5000')

$ErrorActionPreference = 'Stop'
$apiUri = [uri]$ApiBase
if ($apiUri.Scheme -ne 'http' -or $apiUri.Host -notin @('localhost', '127.0.0.1', '::1') -or
    $apiUri.AbsolutePath -ne '/' -or $apiUri.Query -or $apiUri.Fragment -or $apiUri.UserInfo) {
    throw 'API phải là HTTP trên localhost, không có path/query/userinfo.'
}
$ApiBase = $ApiBase.TrimEnd('/')

$repoRoot = Split-Path -Parent $PSScriptRoot
$envPath = Join-Path $repoRoot '.env'
if (-not (Test-Path -LiteralPath $envPath)) { throw 'Không tìm thấy .env local của API.' }
$dbLine = Get-Content -LiteralPath $envPath | Where-Object { $_ -match '^ConnectionStrings__Database=' } | Select-Object -Last 1
if (-not $dbLine) { throw 'Thiếu ConnectionStrings__Database trong .env local.' }
$connection = ($dbLine -split '=', 2)[1].Trim('"')
$dbHost = [regex]::Match($connection, '(?i)(?:^|;)\s*Host\s*=\s*([^;]+)').Groups[1].Value.Trim()
$dbName = [regex]::Match($connection, '(?i)(?:^|;)\s*Database\s*=\s*([^;]+)').Groups[1].Value.Trim()
if ($dbHost -notin @('localhost', '127.0.0.1', '::1') -or $dbName -notin @('skillbridge', 'skillbridge_ui_seed')) {
    throw 'Seed bị chặn: .env không trỏ tới database Skillbridge trên máy local.'
}
$password = $env:SKILLBRIDGE_SEED_PASSWORD
if ([string]::IsNullOrWhiteSpace($password) -or $password.Length -lt 12) {
    throw 'Đặt SKILLBRIDGE_SEED_PASSWORD (ít nhất 12 ký tự, đủ chữ hoa/thường, số, ký tự đặc biệt) trước khi chạy.'
}

function Request([string]$method, [string]$path, $body = $null, [string]$token = '') {
    $headers = @{}
    if ($token) { $headers.Authorization = "Bearer $token" }
    $options = @{
        Uri = "$ApiBase/api/v1/$($path.TrimStart('/'))"
        Method = $method
        Headers = $headers
        SkipHttpErrorCheck = $true
        MaximumRedirection = 0
        TimeoutSec = 30
    }
    if ($null -ne $body) {
        $options.ContentType = 'application/json'
        $options.Body = ConvertTo-Json -InputObject $body -Depth 12 -Compress
    }
    $response = Invoke-WebRequest @options
    $data = if ($response.Content) { $response.Content | ConvertFrom-Json } else { $null }
    $retryAfter = [string]$response.Headers['Retry-After']
    return [pscustomobject]@{ Status = [int]$response.StatusCode; Data = $data; RetryAfter = $retryAfter }
}

function RequireStatus($response, [int[]]$expected, [string]$operation) {
    if ($response.Status -notin $expected) { throw "$operation thất bại (HTTP $($response.Status))." }
}

function SeedAccount([string]$email, [string]$name, [string]$role) {
    $registration = Request 'POST' 'identity/auth/register' @{
        email = $email; password = $password; fullName = $name; role = $role
    }
    RequireStatus $registration @(201, 409) "Đăng ký $email"
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        $login = Request 'POST' 'identity/auth/login' @{ email = $email; password = $password }
        if ($login.Status -ne 429 -or $attempt -eq 3) { break }
        $waitSeconds = 65
        $parsedSeconds = 0
        if ([int]::TryParse($login.RetryAfter, [ref]$parsedSeconds)) {
            $waitSeconds = [Math]::Max(1, [Math]::Min(120, $parsedSeconds + 1))
        }
        Write-Host "API giới hạn đăng nhập; chờ $waitSeconds giây rồi thử lại."
        Start-Sleep -Seconds $waitSeconds
    }
    RequireStatus $login @(200) "Đăng nhập $email"
    if (-not $login.Data.accessToken) { throw "API không trả accessToken cho $email." }
    return $login.Data.accessToken
}

# Check the API before mutating any data. The script never sends credentials to
# a non-loopback host, and never reads/prints secrets from .env.
RequireStatus (Request 'GET' 'catalog/categories') @(200) 'Kiểm tra API'

$mentors = @(
    @{
        email = 'seed.lan.backend@example.test'; name = 'Lan Nguyễn';
        headline = 'Lan Nguyễn · Mentor Backend .NET (dữ liệu mẫu)';
        bio = 'Hướng dẫn thiết kế API ASP.NET Core, PostgreSQL và chuẩn bị phỏng vấn backend bằng các tình huống dự án thực tế.';
        rate = 350000; company = 'SkillBridge Demo'; position = 'Senior Backend Engineer';
        service = 'Review CV Backend'; type = 'Tier1_ReviewCV'; price = 290000; duration = 60; sessions = 1;
        deliverables = 'CV được góp ý chi tiết và danh sách hành động ưu tiên.'
    },
    @{
        email = 'seed.minh.frontend@example.test'; name = 'Minh Trần';
        headline = 'Minh Trần · Mentor Frontend React (dữ liệu mẫu)';
        bio = 'Thực hành React, Next.js, tối ưu giao diện và trao đổi cách giải quyết bài toán frontend trong đội sản phẩm.';
        rate = 400000; company = 'SkillBridge Demo'; position = 'Frontend Lead';
        service = 'Mock Interview Frontend'; type = 'Tier2_MockInterview'; price = 390000; duration = 60; sessions = 1;
        deliverables = 'Phỏng vấn thử, nhận xét kỹ thuật và kế hoạch luyện tập.'
    },
    @{
        email = 'seed.anh.data@example.test'; name = 'Anh Lê';
        headline = 'Anh Lê · Mentor Data Analytics (dữ liệu mẫu)';
        bio = 'Định hướng kỹ năng SQL, phân tích dữ liệu và xây dựng portfolio cho người chuyển sang lĩnh vực Data.';
        rate = 320000; company = 'SkillBridge Demo'; position = 'Data Analyst';
        service = 'Lộ trình Data Analytics'; type = 'Tier3_Roadmap'; price = 890000; duration = 60; sessions = 3;
        deliverables = 'Lộ trình học cá nhân, bài tập thực hành và ba buổi theo dõi tiến độ.'
    }
)

foreach ($mentor in $mentors) {
    $token = SeedAccount $mentor.email $mentor.name 'Mentor'
    RequireStatus (Request 'PUT' 'profiles/mentors/me' @{
        headline = $mentor.headline; bio = $mentor.bio; hourlyRate = $mentor.rate;
        currency = 'VND'; timezone = 'Asia/Ho_Chi_Minh'; isAcceptingMentees = $true
    } $token) @(204) "Hồ sơ $($mentor.email)"

    $profile = Request 'GET' 'profiles/mentors/me' $null $token
    RequireStatus $profile @(200) "Đọc hồ sơ $($mentor.email)"
    $experience = @($profile.Data.experiences) | Where-Object {
        $_.company -eq $mentor.company -and $_.position -eq $mentor.position
    }
    if (-not $experience) {
        RequireStatus (Request 'POST' 'profiles/mentors/me/experiences' @{
            company = $mentor.company; position = $mentor.position;
            startDate = '2022-01-01T00:00:00Z'; endDate = $null;
            description = 'Kinh nghiệm minh họa cho giao diện kiểm thử.'; isCurrent = $true
        } $token) @(201) "Kinh nghiệm $($mentor.email)"
    }

    $services = Request 'GET' 'catalog/services/me?page=1&pageSize=100' $null $token
    RequireStatus $services @(200) "Danh sách dịch vụ $($mentor.email)"
    if (-not (@($services.Data.items) | Where-Object { $_.title -eq $mentor.service })) {
        RequireStatus (Request 'POST' 'catalog/services' @{
            title = $mentor.service; description = $mentor.bio;
            serviceType = $mentor.type; durationMinutes = $mentor.duration;
            price = $mentor.price; currency = 'VND'; totalSessions = $mentor.sessions;
            deliverables = $mentor.deliverables; isActive = $true
        } $token) @(201) "Dịch vụ $($mentor.email)"
    }

    RequireStatus (Request 'PUT' 'scheduling/settings' @{
        sessionDurationMinutes = 60; bufferTimeMinutes = 15;
        leadTimeHours = 24; maxDaysInAdvance = 30; timezone = 'Asia/Ho_Chi_Minh'
    } $token) @(204) "Cài đặt lịch $($mentor.email)"
    $rules = Request 'GET' 'scheduling/availability-rules?page=1&pageSize=100' $null $token
    RequireStatus $rules @(200) "Đọc lịch $($mentor.email)"
    foreach ($day in @(1, 3, 5)) {
        if (-not (@($rules.Data.items) | Where-Object { $_.dayOfWeek -eq $day })) {
            RequireStatus (Request 'POST' 'scheduling/availability-rules' @{
                dayOfWeek = $day; startTime = '09:00:00'; endTime = '12:00:00'
            } $token) @(201) "Khung giờ $day của $($mentor.email)"
        }
    }
    Write-Output "Đã seed mentor: $($mentor.email)"
}

$menteeEmail = 'seed.mentee@example.test'
$menteeToken = SeedAccount $menteeEmail 'Hà Phạm' 'Mentee'
RequireStatus (Request 'PUT' 'profiles/mentees/me' @{
    careerGoal = 'Chuẩn bị ứng tuyển vị trí lập trình viên và chọn mentor phù hợp.';
    currentLevel = 'Intermediate'; timezone = 'Asia/Ho_Chi_Minh';
    budgetMin = 200000; budgetMax = 1000000; currency = 'VND'
} $menteeToken) @(204) 'Hồ sơ mentee'
Write-Output "Đã seed mentee: $menteeEmail"
Write-Output 'Hoàn tất. Mật khẩu được lấy từ biến môi trường và không được ghi ra log.'
