# Seed dữ liệu giao diện trên máy local

Script `scripts/seed-ui-local.ps1` gọi API thật để tạo 3 mentor hư cấu, mỗi mentor có hồ sơ, kinh nghiệm, gói dịch vụ và lịch trống; thêm 1 mentee có hồ sơ. Chạy lại sẽ cập nhật đúng các tài khoản seed và không nhân đôi dịch vụ, kinh nghiệm hoặc lịch. Nếu gặp giới hạn tốc độ đăng nhập, script đợi rồi thử lại. Script không tạo booking đã thanh toán, review, ví hay tài liệu học vì các trạng thái đó phụ thuộc luồng nghiệp vụ thật.

## Điều kiện

- API đang chạy trong `Development` tại `http://localhost:5000` với PostgreSQL local. File `.env` của repo API phải có `ConnectionStrings__Database` trỏ `localhost`/`127.0.0.1` và database `skillbridge` hoặc `skillbridge_ui_seed`.
- Script chỉ cho gọi API qua HTTP trên loopback và kiểm tra file `.env` local. Trước khi chạy, tự xác nhận **process API thực sự** dùng database thử nghiệm; file `.env` không thể chứng minh API không bị ghi đè cấu hình khi khởi động. Không chạy với API/DB production.
- Tự đặt mật khẩu dùng riêng cho các tài khoản test khi tạo lần đầu; những lần chạy lại phải dùng đúng mật khẩu đó. Script chỉ đọc từ biến môi trường, không ghi hoặc in mật khẩu.

```powershell
cd D:\Projects\skillbridge-api
docker compose up -d postgres redis rabbitmq minio
$dbPassword = ((Get-Content .env | Where-Object { $_ -match '^POSTGRES_PASSWORD=' } | Select-Object -Last 1) -split '=', 2)[1].Trim('"')
$env:ConnectionStrings__Database = "Host=127.0.0.1;Port=5433;Database=skillbridge_ui_seed;Username=skillbridge_ui_seed;Password=$dbPassword"
dotnet run --project src/Api/SkillBridge.Api.csproj --launch-profile http
```

Trong cửa sổ PowerShell khác:

```powershell
cd D:\Projects\skillbridge-api
$env:SKILLBRIDGE_SEED_PASSWORD = ConvertFrom-SecureString -SecureString (Read-Host 'Nhập mật khẩu seed đã dùng' -AsSecureString) -AsPlainText
./scripts/seed-ui-local.ps1
Remove-Item Env:SKILLBRIDGE_SEED_PASSWORD
```

Các tài khoản: `seed.lan.backend@example.test`, `seed.minh.frontend@example.test`, `seed.anh.data@example.test`, `seed.mentee@example.test`. Tất cả dùng mật khẩu vừa nhập. Dữ liệu hiện trên trang danh sách mentor, hồ sơ mentor, gói dịch vụ và lịch đặt buổi. Những màn hình vẫn dùng store mẫu sẽ chưa đọc các bản ghi seed này.

Trong lần kiểm tra ngày 22/10/2026, database `skillbridge_ui_seed` và role cùng tên đã được tạo riêng trên PostgreSQL local cổng 5433; API được chạy với override ở trên. Không dùng lệnh này khi database đó không tồn tại. Frontend local có thể mở bằng `npm run start -- --hostname 127.0.0.1 --port 3000` sau khi `npm run build`, với `API_BASE_URL=http://127.0.0.1:5000` đặt trong môi trường process. Mật khẩu seed của lần kiểm tra này được lưu bằng DPAPI trong workspace cá nhân tại `work/seed-ui-password.dpapi`; chỉ tài khoản Windows đã tạo file mới giải mã được.
