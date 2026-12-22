# Terraform - Dựng lại nhanh Bài 1 (VPC) + Bài 2 (RDS + Proxy + Backup)

## 1. Cấu hình biến
Terraform tự động đọc file `terraform.tfvars.json` (đã được ignore khỏi Git để không lộ mật khẩu; bản mẫu nằm ở `terraform.tfvars.json.example`).
Trước khi chạy lần đầu, mở `terraform.tfvars.json` và đổi `db_password` thành mật khẩu bạn muốn.

## 2. Dựng toàn bộ hạ tầng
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

## 4. Mở NACL cho Bài 3 (Lambda ↔ RDS & Internet return traffic)
Đổi `"strict_nacl": false` trong `terraform.tfvars.json` (hoặc truyền override):
```bash
terraform apply -var="strict_nacl=false"
```
