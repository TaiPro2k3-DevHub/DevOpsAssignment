# DevOpsAssignment

Tổng hợp các bài thực hành DevOps / AWS (`cloudfront_practice`, `lambda_edge`, `ecs_rds_practice`, `terraform_practice`, `vpc_ipv6_terraform`, ...) cùng công cụ kiểm tra nhanh tài nguyên để tránh phát sinh chi phí ngoài ý muốn.

## Công cụ kiểm tra tài nguyên & chi phí AWS (`aws_audit.py`)

Script [`aws_audit.py`](./aws_audit.py) dùng `python3` chuẩn (không cần cài thêm thư viện ngoài) và `aws` CLI để rà soát nhanh các tài nguyên dễ bị bỏ quên gây tốn tiền sau khi thực hành.

### Yêu cầu
- Đã cài `python3` và `aws` CLI v2.
- Đã cấu hình profile AWS local (kiểm tra bằng `aws configure list-profiles`).

### Cách chạy nhanh bằng `make`

```bash
# Xem danh sách lệnh
make help

# Quét nhanh các region hay dùng (mặc định: ap-southeast-2 us-east-1) - Miễn phí ($0)
make audit

# Quét toàn bộ các region đang bật trên tài khoản AWS - Miễn phí ($0)
make audit-all

# Quét nhanh + xem chi tiết bill tháng hiện tại qua Cost Explorer ($0.01/lần chạy)
make audit-cost

# Quét toàn bộ region + xem bill Cost Explorer ($0.01/lần chạy)
make audit-all-cost
```

Đổi profile hoặc danh sách region khi cần:

```bash
make audit PROFILE=spartan-dev REGIONS="ap-southeast-1 us-east-1"
```

### Chạy trực tiếp bằng Python

```bash
python3 aws_audit.py --profile personal --regions ap-southeast-2 us-east-1
python3 aws_audit.py --profile personal --cost
```

### Những tài nguyên được script kiểm tra

| Phạm vi | Tài nguyên | Ghi chú chi phí thường gặp |
| :--- | :--- | :--- |
| Theo Region | EC2 Instances | Tính theo giờ khi `running`, vẫn tốn tiền EBS khi `stopped` |
| Theo Region | EBS Volumes | Volume ở trạng thái `available` (chưa gắn EC2) vẫn tính phí dung lượng |
| Theo Region | EBS Snapshots | Snapshots tự tạo tốn phí lưu trữ theo GB/tháng |
| Theo Region | Elastic IPs | IP chưa gắn vào instance/ENI (`unassociated`) tốn ~$3.6/tháng |
| Theo Region | NAT Gateways | Tốn ~$32+/tháng cố định kể cả không có traffic |
| Theo Region | Load Balancers (ALB/NLB) | Tốn ~$16+/tháng cố định theo giờ |
| Theo Region | RDS / ECS Services | Tính phí theo giờ chạy |
| Theo Region | ECR Repositories / WAFv2 Regional | Lưu trữ image / Web ACL |
| Global | CloudFront Distributions | Kiểm tra trạng thái & cảnh báo nếu có gắn WAF |
| Global | WAFv2 (`CLOUDFRONT` ở `us-east-1`) | Tối thiểu `$5/tháng` cho Web ACL + `$1/tháng` cho mỗi Rule |
| Global | S3 Buckets | Liệt kê các bucket đang tồn tại |

> **Mẹo tránh tốn tiền oan:**
> - Khi tạo **CloudFront Distribution** trên AWS Console, nhớ bỏ tick phần bật **AWS WAF** nếu chỉ làm lab/demo (nếu bật sẽ tốn cố định ~$8/tháng cho Web ACL + 3 Managed Rules).
> - Luôn thiết lập **Zero Spend Budget** trong **AWS Billing → Budgets** để nhận email cảnh báo ngay khi chi phí vượt `$0.01`.
> - Hạn chế chạy `--cost` quá nhiều lần trong ngày vì mỗi lần gọi Cost Explorer API tốn `$0.01`.
