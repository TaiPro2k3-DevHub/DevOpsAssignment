# Terraform - Dựng lại nhanh Bài 1 (VPC) + Bài 2 (RDS + Proxy + Backup) + Bài 3 (Lambda)

## 1. Cấu hình biến
Terraform tự động đọc file `terraform.tfvars.json` (đã ignore khỏi Git; file mẫu ở `terraform.tfvars.json.example`).
Trước khi chạy lần đầu, mở `terraform.tfvars.json` và đổi `db_password` thành mật khẩu bạn muốn.

- Mặc định `"enable_lambda": false` → chỉ dựng đúng **Bài 1 + Bài 2** (giống hệt các bước bạn làm tay trên Console).
- Khi sẵn sàng dựng **Bài 3**, push Docker image lên ECR rồi đổi `"enable_lambda": true` và `"strict_nacl": false`.

## 2. Dựng lại toàn bộ hạ tầng
```bash
cd bai_tap_tong_hop_1/infra
terraform init
terraform plan
terraform apply
```

## 3. Xóa sạch khi nghỉ để không tốn tiền ($0)
```bash
terraform destroy
```
