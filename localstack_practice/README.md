# LocalStack Practice (AWS Local miễn phí $0)

Thư mục mẫu để bật **LocalStack** ngay trên máy Mac bằng Docker và thử tạo **S3 + DynamoDB + Lambda Function URL** mà không chạm tới tài khoản AWS thật.

## 1. Bật LocalStack

```bash
cd localstack_practice
docker compose up -d
```

Kiểm tra các dịch vụ đã chạy chưa:

```bash
curl -s http://localhost:14566/_localstack/health | python3 -m json.tool
```

## 2. Chạy script tạo S3, DynamoDB & Lambda mẫu

```bash
chmod +x setup.sh
./setup.sh
```

Script dùng `AWS_ACCESS_KEY_ID=test` + `--endpoint-url=http://localhost:14566` (tạo toàn bộ tài nguyên giả ở local, không đụng profile `personal`):
- Tạo S3 bucket `demo-localstack-bucket` và upload file `hello.txt`.
- Tạo bảng DynamoDB `demo-users` và thêm 1 item mẫu.
- Deploy Lambda Python (`lambda/handler.py`) đọc bảng `demo-users` và mở **Lambda Function URL** để bạn test bằng `curl` hoặc mở trực tiếp trên trình duyệt.

## 3. Mở Web UI để bấm chuột xem trực quan

File `docker-compose.yml` dùng `localstack/localstack:latest` kèm `LOCALSTACK_AUTH_TOKEN` trong `.env` (gói Hobby miễn phí).

1. Đảm bảo đã tạo file `localstack_practice/.env` chứa `LOCALSTACK_AUTH_TOKEN=ls-...` lấy từ `https://app.localstack.cloud` (mục **Auth Tokens**).
2. Vào `https://app.localstack.cloud` (trỏ Instance endpoint về `http://localhost:14566`) để xem S3, DynamoDB, Lambda trực quan trên trình duyệt.

## 4. Tắt và dọn sạch sau khi xem xong

```bash
docker compose down -v
```
