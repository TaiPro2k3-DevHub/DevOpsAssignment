# Hướng dẫn Toàn diện: Kiến trúc Terraform, Docker, ArgoCD & Thực hành AWS

Tài liệu này tổng hợp toàn bộ kiến thức, tư duy kiến trúc và cẩm nang xử lý sự cố trong bài thực hành chuẩn hóa **Infrastructure as Code (IaC)** với **Terraform trên AWS**, được đóng gói môi trường chạy bên trong Docker.

---

## 1. Cấu trúc thư mục dự án

```text
terraform_practice/
├── README.md                             # Tài liệu tổng hợp kiến thức
└── deployment/
    ├── Dockerfile                        # Môi trường chạy Terraform & uv siêu nhẹ
    ├── docker-compose.yml                # Quản lý container & mount credentials AWS
    │
    ├── modules/                          # NƠI ĐỊNH NGHĨA KHUÔN MẪU DÙNG CHUNG (MODULES)
    │   └── network/
    │       ├── main.tf                   # Định nghĩa resource aws_vpc
    │       ├── variables.tf              # Khai báo tham số đầu vào (stage, cidr_block)
    │       └── outputs.tf                # Xuất thuộc tính do AWS sinh ra (vpc_id, vpc_arn)
    │
    └── stacks/                           # NƠI GỌI MODULE ĐỂ TRIỂN KHAI THẬT (STACKS)
        ├── development/                  # Môi trường Dev (VPC CIDR: 10.0.0.0/16)
        │   ├── .terraform/               # [Tự sinh] Thư mục cache binary & module
        │   ├── .terraform.lock.hcl       # [Tự sinh] Lockfile cố định version provider
        │   ├── terraform.tfstate         # [Tự sinh] Lưu trạng thái thực tế trên AWS
        │   ├── provider.tf               # Khai báo AWS Provider & Region
        │   ├── variables.tf              # Khai báo danh sách biến (vỏ biến)
        │   ├── terraform.tfvars          # Gán giá trị cụ thể cho biến (ruột biến)
        │   ├── main.tf                   # Gọi module network ra chạy
        │   └── outputs.tf                # In giá trị ra màn hình terminal
        │
        ├── staging/                      # Môi trường Staging (VPC CIDR: 10.1.0.0/16)
        │   ├── provider.tf, variables.tf, terraform.tfvars, main.tf, outputs.tf
        │
        └── production/                   # Môi trường Production (VPC CIDR: 10.2.0.0/16)
            ├── provider.tf, variables.tf, terraform.tfvars, main.tf, outputs.tf
```

---

## 2. Docker Best Practices: Kỹ thuật Multi-Stage Build & `COPY --from`

### 2.1. Nỗi đau của Docker truyền thống (Single-stage)
- **Ví dụ làm bánh:** Làm bánh cần bao bột 50kg, máy trộn, lò nướng cồng kềnh. Nhưng giao cho khách chỉ cần chiếc đĩa chứa bánh kem 200g.
- **Trước đây:** Muốn cài tool hoặc build app, ta phải cài `gcc`, `make`, `curl`, `wget`, chạy `apt update`... khiến image phình to **1GB - 2GB**, chứa đầy "rác công cụ", tốn ổ cứng và dễ bị hacker lợi dụng.

### 2.2. Multi-stage Build và Biến thể `COPY --from=<IMAGE>`
Thay vì tự build hoặc chạy lệnh `apt-get install`, Docker cho phép **bốc trực tiếp file binary từ một image chính thức trên Docker Hub/GitHub**:

```dockerfile
FROM python:3.12-slim

# Bốc trực tiếp binary uv từ image chính thức của Astral
COPY --from=ghcr.io/astral-sh/uv:latest /uv /uvx /bin/

# Bốc trực tiếp binary terraform từ image chính thức của HashiCorp
COPY --from=hashicorp/terraform:latest /bin/terraform /usr/local/bin/terraform

ENV PYTHONUNBUFFERED=1 \
    UV_LINK_MODE=copy

WORKDIR /workspace

CMD ["/bin/bash"]
```

| Tiêu chí | Cài bằng `apt-get install` / script | Dùng `COPY --from=image` |
| :--- | :--- | :--- |
| **Cách làm** | Cài `curl`, `gnupg`, add repo, chạy `apt update` | Copy-paste trực tiếp 1 file binary duy nhất |
| **Thời gian build** | Mất **1 - 3 phút** | Mất **1 - 2 giây** |
| **Dung lượng image** | Tăng thêm **150MB - 300MB** rác | Tăng đúng dung lượng file binary (~50MB) |
| **Bản chất công cụ** | Cần thư viện runtime hỗ trợ | `uv` (Rust) & `terraform` (Go) là statically-linked binaries, chạy độc lập không cần dependency |

### 2.3. Cơ chế chia sẻ AWS Credentials qua Docker Compose
File `docker-compose.yml`:
```yaml
services:
  stack:
    container_name: f8-cloud-terraform
    build:
      context: .
      dockerfile: Dockerfile
    volumes:
      - ./:/workspace
      - ${HOME}/.aws:/root/.aws:ro      # Chia sẻ chùm chìa khóa từ máy thật vào container
    environment:
      - AWS_PROFILE=personal            # Chọn đúng chìa khóa "personal" để dùng
    working_dir: /workspace
    stdin_open: true
    tty: true
```
- **`${HOME}/.aws:/root/.aws:ro`**: Mount thư mục `~/.aws` máy thật vào `/root/.aws` của container với quyền **Chỉ đọc (`:ro`)**, bảo mật an toàn tuyệt đối.
  > 💡 *Lưu ý macOS:* Dùng `${HOME}/.aws` thay vì `~/.aws` vì Docker Compose parser trên macOS không tự động expand ký tự `~`.
- **`AWS_PROFILE=personal`**: Khai báo rõ profile AWS cần sử dụng (khớp với `[profile personal]` trong file `~/.aws/config`).

---

## 3. Kiến trúc Terraform: Module vs Stack

### 3.1. Bản chất cốt lõi
> - **MODULE = BẢN THIẾT KẾ / HÀM DÙNG CHUNG (`def tao_vpc(...)`)**: Viết ra 1 lần để tái sử dụng, không tự tạo hạ tầng khi đứng một mình.
> - **STACK = CÔNG TRÌNH THỰC TẾ / LỜI GỌI HÀM (`tao_vpc("dev")`)**: Nơi nạp giá trị thật, đứng trực tiếp tại đây để gõ lệnh `terraform apply`.

### 3.2. Bảng so sánh 5 điểm khác biệt
| Tiêu chí | **MODULE** (`modules/network`) | **STACK** (`stacks/development`) |
| :--- | :--- | :--- |
| **Bản chất** | Khuôn mẫu / Thư viện code | Nơi triển khai hạ tầng thực tế |
| **Chạy `terraform apply`?** | ❌ **Không bao giờ chạy ở đây** | ✅ **Chạy trực tiếp tại đây** |
| **File `terraform.tfstate`** | ❌ **Không có** | ✅ **Có file state riêng biệt** |
| **Provider AWS** | Không gắn cứng provider | Bắt buộc phải có `provider.tf` |
| **Số lượng** | Viết **1 lần duy nhất** | Có thể có **nhiều stack** (`dev`, `staging`, `prod`) |

### 3.3. Lợi ích của việc phân tách
1. **DRY (Don't Repeat Yourself)**: Sửa logic VPC một chỗ trong `modules/network`, toàn bộ các stack môi trường đều được hưởng lợi.
2. **Cô lập rủi ro (Blast Radius)**: File `.tfstate` của môi trường `development` độc lập hoàn toàn với `production`. Thao tác thử nghiệm ở Dev không bao giờ làm sập Prod.
3. **Tốc độ thực thi**: `terraform plan` ở từng stack chỉ kiểm tra tài nguyên của môi trường đó, nhanh gấp nhiều lần so với việc dồn toàn bộ công ty vào 1 file khổng lồ.

---

## 4. Cơ chế hoạt động của các File trong Terraform

### 4.1. Giải mã 8 file & folder trong một Stack
Khi mở `stacks/development/`, bạn sẽ thấy 2 nhóm file:

#### A. Nhóm file do bạn viết (Source Code):
1. **`provider.tf`**: Khai báo Cloud Provider (AWS), phiên bản provider (`~> 6.0`) và Region (`ap-southeast-2`).
2. **`main.tf`**: Kịch bản chính, nơi gọi module: `module "network" { source = "../../modules/network" ... }`.
3. **`variables.tf`**: Khai báo danh sách biến (tên biến, kiểu dữ liệu `string/number`, mô tả, giá trị mặc định).
4. **`terraform.tfvars`**: Nạp giá trị thực tế cho biến (dạng `key = value`, giống file `.env`).
5. **`outputs.tf`**: Khai báo những thông tin muốn in ra terminal sau khi apply xong.

#### B. Nhóm file do Terraform tự sinh ra (Runtime & State):
6. **`.terraform/`**: Thư mục cache tải binary của AWS provider và link nội bộ tới module. *(Không commit Git)*.
7. **`.terraform.lock.hcl`**: File khóa cố định phiên bản provider và mã checksum. Giúp cả team dùng chung 1 version chuẩn, tránh lỗi không tương thích. *(NÊN commit Git)*.
8. **`terraform.tfstate`**: **Trái tim của Terraform**, lưu bản đồ toàn bộ tài nguyên thật đang sống trên AWS. Nếu mất file này, Terraform sẽ "mất trí nhớ" và không quản lý được hạ tầng cũ. *(TUYỆT ĐỐI không sửa tay)*.

---

### 4.2. Phân biệt `variables.tf` vs `terraform.tfvars`

```text
variables.tf (Khai báo vỏ biến)          terraform.tfvars (Điền ruột biến)
┌─────────────────────────────────┐      ┌─────────────────────────────┐
│ variable "cidr_block" {         │      │ cidr_block = "10.0.0.0/16"  │
│   type        = string          │ <────│                             │
│   description = "Dải IP của VPC"│      │                             │
│ }                               │      │                             │
└─────────────────────────────────┘      └─────────────────────────────┘
```
- **`variables.tf`**: Khai báo kiểu dữ liệu (tương đương `let cidr_block: string` trong TypeScript).
- **`terraform.tfvars`**: Điền giá trị thực tế (tương đương file `.env`).
- Nhờ tách riêng, khi sang môi trường `production`, ta giữ nguyên code `variables.tf`, chỉ cần tạo file `terraform.tfvars` mới với `cidr_block = "10.2.0.0/16"`.

---

### 4.3. Biến do bạn tạo (`var.`) vs Thuộc tính do AWS sinh ra (`resource.`)
- **Ví dụ làm CCCD:** Họ tên, ngày sinh là thông tin **bạn nộp vào** (Input). Số thẻ CCCD, ngày cấp là thông tin **Công an tự in ra sau khi làm xong** (Output/Attribute).

```hcl
resource "aws_subnet" "public" {
  # 1. Thuộc tính do AWS tự sinh từ VPC trước đó (không có chữ "var."):
  vpc_id = aws_vpc.main.id

  # 2. Biến do BẠN tự quyết định dải IP (bắt đầu bằng chữ "var."):
  cidr_block = var.subnet_cidr_block
}
```

---

### 4.4. Cú pháp một khối Resource
```hcl
resource "aws_vpc" "main" {
#  (1)      (2)     (3)
  cidr_block       = var.cidr_block
  instance_tenancy = "default"
#          (4)            (5)
  tags = {
    Name = "f8-cloud-vpc-${var.stage}"
  }
}
```
- **(1) `resource`**: Từ khóa báo tạo tài nguyên mới.
- **(2) `"aws_vpc"`**: Loại tài nguyên do AWS/Terraform quy định cố định.
- **(3) `"main"`**: Tên định danh nội bộ do **bạn tự đặt** để code chỗ khác tham chiếu tới (`aws_vpc.main.id`). Chữ `"main"` này **không hiển thị trên AWS Console**.
- **(4) & (5) Thuộc tính & Gán giá trị**: Gán các tham số cho AWS. Riêng thẻ `tags.Name` mới chính là cái tên hiển thị trên web AWS Console.

---

### 4.5. Terraform có bắt buộc đặt đúng tên file `main.tf` không?
- **HOÀN TOÀN KHÔNG!** Terraform đọc **toàn bộ mọi file có đuôi `.tf`** trong thư mục và gộp chung lại trong bộ nhớ. Bạn đặt tên là `abc.tf` hay gom hết vào 1 file duy nhất thì kết quả vẫn y hệt nhau.
- **NGOẠI LỆ DUY NHẤT:** File **`terraform.tfvars`** (hoặc `*.auto.tfvars`) bắt buộc phải đặt đúng tên để Terraform tự động đọc nạp giá trị.
- **Thứ tự thực thi:** Terraform không chạy từ trên xuống dưới theo thứ tự file, mà chạy theo **Cây phụ thuộc (Dependency Graph)**: Tài nguyên nào cần trước (VPC) sẽ được tạo trước, tài nguyên phụ thuộc (Subnet) tạo sau.

---

## 5. Phân biệt chuyên sâu: Terraform vs ArgoCD

### 5.1. Bảng so sánh toàn diện

| Tiêu chí | **Terraform** (IaC) | **ArgoCD** (GitOps CD) |
| :--- | :--- | :--- |
| **Nhiệm vụ chính** | **XÂY DỰNG HẠ TẦNG CLOUD** | **DEPLOY & ĐỒNG BỘ ỨNG DỤNG** |
| **Quản lý những gì?** | Mạng VPC, Subnet, Database RDS, S3, Cụm máy chủ EKS... | Container, Pod, Deployment, Service, Ingress, ConfigMap... |
| **Môi trường hoạt động** | Chạy độc lập trên máy tính, Docker, CI runner. | **Bắt buộc phải cài và chạy BÊN TRONG Kubernetes (EKS)**. |
| **Tần suất sử dụng** | Lâu lâu mới chạy khi cần thay đổi hạ tầng. | Chạy liên tục 24/7, tự động deploy mỗi khi Dev push code mới. |
| **Định dạng file** | File HCL (`.tf`) | File YAML (`.yaml`) |

### 5.2. Tại sao không dùng Terraform để chỉnh số container (`replicas`) hay biến môi trường app?
Mặc dù về mặt kỹ thuật Terraform làm được, nhưng các công ty dùng K8s **tuyệt đối giao việc đó cho ArgoCD** vì:
1. **Xung đột chết người với Auto-scaling (HPA)**: K8s tự động tăng container lên 2 khi đông khách. Nếu dùng Terraform ép cứng `replicas = 1`, khi ai đó chạy `apply`, Terraform sẽ tự động xóa bớt 1 container, gây sập hệ thống ngay giờ cao điểm!
2. **An toàn phân quyền**: Không cần cấp tài khoản AWS quyền Admin cho lập trình viên. Dev chỉ cần sửa file YAML trên Git, ArgoCD tự lo phần việc trên cluster.
3. **Tốc độ**: `terraform apply` quét cả hạ tầng mất 2-5 phút, trong khi ArgoCD cập nhật container mất 2-3 giây.

### 5.3. Quy trình thực tế phối hợp giữa Terraform, CI và ArgoCD
```text
[BƯỚC 1: TERRAFORM - Làm 1 lần duy nhất khi dựng hệ thống]
    │ ➔ Tạo VPC, Database RDS, Kho ảnh AWS ECR, Cụm Amazon EKS
    │ ➔ Cài đặt ArgoCD vào bên trong cụm EKS
    ▼
[BƯỚC 2: CI / CD - Vận hành liên tục hàng ngày]
    │ 1. Developer merge code vào nhánh master
    │ 2. GitHub Actions build Docker image ➔ Push lên AWS ECR (tag: dev-20261030-ed71227b)
    │ 3. GitHub Actions tự động sửa dòng "image.tag" trong file YAML của ArgoCD
    ▼
[BƯỚC 3: ARGOCD & KUBERNETES EKS]
    │ 1. ArgoCD phát hiện file YAML trên Git bị đổi tag
    │ 2. Ra lệnh cho EKS kéo image mới từ ECR về
    │ 3. Chạy Database Migration (Flyway hook)
    │ 4. Thay thế Pod container cũ bằng container mới (Zero-downtime)
```

---

## 6. Mẹo tra cứu Docs Terraform AWS như Chuyên gia

1. **Tránh bẫy ô search sidebar**: Ô search bên trái trang `registry.terraform.io` là Full-text search và sắp xếp theo bảng chữ cái A-Z. Gõ `aws_vpc` sẽ ra 955 kết quả vì hầu hết tài nguyên AWS đều nhắc tới VPC và chữ `V` nằm ở đáy trang.
2. **Cú pháp Google nhanh nhất (1 giây)**:
   ```text
   terraform aws <tên_dịch_vụ>
   ```
   *Ví dụ: `terraform aws vpc`, `terraform aws subnet`, `terraform aws provider`.*
   Click vào kết quả đầu tiên có domain **`registry.terraform.io`** là tới thẳng trang tài liệu chính thức có code mẫu sẵn.

---

## 7. Nhật ký xử lý sự cố (Troubleshooting Log)

1. **`Error: Module not installed`**: Do chưa chạy `terraform init` khi mới thêm module hoặc stack mới. Khắc phục: Luôn chạy `terraform init` trước `terraform plan`.
2. **`Error: No valid credential sources found`**: Container Docker chưa có quyền truy cập AWS. Khắc phục: Mount `${HOME}/.aws:/root/.aws:ro`.
3. **Dấu ngã `~` không mở rộng đường dẫn trên Docker Compose macOS**: Docker parser không tự expand `~`, phải dùng `${HOME}/.aws`.
4. **`Error: failed to get shared config profile, local`**: Tên profile trong `~/.aws/config` là `[profile personal]`, cấu hình sai `AWS_PROFILE=local`. Khắc phục: Đặt đúng `AWS_PROFILE=personal`.

---

## 8. Quy trình thực hành chuẩn (Quickstart Workflow)

```bash
# 1. Khởi động môi trường container
cd terraform_practice/deployment
docker compose run --rm stack bash

# 2. Vào thư mục stack môi trường cần deploy
cd stacks/development

# 3. Khởi tạo (tải provider và nạp module)
terraform init

# 4. Xem trước kế hoạch triển khai tài nguyên
terraform plan

# 5. Triển khai thật lên AWS
terraform apply -auto-approve

# 6. Khi thực hành xong, dọn dẹp tài nguyên để tránh phát sinh chi phí
terraform destroy -auto-approve
```
