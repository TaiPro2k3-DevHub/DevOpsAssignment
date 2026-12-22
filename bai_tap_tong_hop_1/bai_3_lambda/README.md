# Bài tập 3: Lambda

## Yêu cầu đề bài
Dựng 1 Lambda với yêu cầu sau:
- [ ] Nằm trong VPC bài 1
- [ ] Cho phép sử dụng IPv6
- [ ] Chạy 1 API kết nối đến RDS ở bài 2 (cấu hình Security Group chỉ cho phép đúng Lambda này gọi đến RDS)
- [ ] Cấu hình nhiều API hoặc tăng package size (400MB)
- [ ] Coldstart < 1.5s (có rất nhiều API khác nhau, rất nhiều class khác nhau, package size lớn)
- [ ] Warmup 20 instances
- [ ] Thông tin DB lưu ở ENV (optional: env này cần đọc từ SSM - Parameter Store)
- [ ] Lambda có thể truy cập đến internet
- [ ] Memory 1024MB
- [ ] Nếu dùng Java thì cấu hình Lambda version & bật SnapStart

## Kết quả & Thông số triển khai
- **Runtime:** `...`
- **Function Name / ARN:** `...`
- **API Endpoint:** `...`
- **Security Group Lambda -> RDS:** `...`
- **SSM Parameter Store Keys:** `...`
- **Provisioned Concurrency / SnapStart:** `...`

## Ảnh minh chứng
- Đặt ảnh vào `../screenshots/` và chèn link bên dưới.
