# Bài tập 1: Thực hành VPC

## Yêu cầu đề bài
Tạo 1 VPC với những yêu cầu sau:
- [x] 2 route tables (`1 public` & `1 private`)
- [x] 4 subnets (`2 public subnets`, `2 private subnets`)
- [x] 1 Internet Gateway
- [x] 1 Egress-Only Internet Gateway
- [x] NACL chặn hết các port và IP truy cập từ ngoài & cho phép truy cập từ trong ra ngoài

## Kết quả & Thông số triển khai
- **Region:** `ap-southeast-2` (Asia Pacific - Sydney)
- **VPC:** `f8-vpc` (`vpc-0239060bfb6584b92`)
  - **IPv4 CIDR:** `10.0.0.0/16`
  - **IPv6 CIDR:** `2406:da1c:15b2:9800::/56` (Amazon-provided)
- **4 Subnets:**
  - `f8-public-subnet-1` (`subnet-0fd673c5cf4f6a590`, `ap-southeast-2a`): `10.0.1.0/24` | `2406:da1c:15b2:9800::/64`
  - `f8-public-subnet-2` (`subnet-098c4e0e90487eabf`, `ap-southeast-2b`): `10.0.2.0/24` | `2406:da1c:15b2:9801::/64`
  - `f8-private-subnet-1` (`subnet-00e48ab0166db775a`, `ap-southeast-2a`): `10.0.11.0/24` | `2406:da1c:15b2:9802::/64`
  - `f8-private-subnet-2` (`subnet-00781e65f631e179c`, `ap-southeast-2b`): `10.0.12.0/24` | `2406:da1c:15b2:9803::/64`
- **Internet Gateway:** `f8-igw` (`igw-0acfd0ef8590595b0`)
- **Egress-Only Internet Gateway:** `f8-eigw`
- **2 Route Tables:**
  - `f8-public-rt` (`rtb-004c701e41a1eeac8`): `0.0.0.0/0` & `::/0` → `f8-igw` (gắn `f8-public-subnet-1`, `f8-public-subnet-2`)
  - `f8-private-rt` (`rtb-01127a3546300bdd0`, Main): `::/0` → `f8-eigw` (gắn `f8-private-subnet-1`, `f8-private-subnet-2`)
- **Network ACL:** `acl-00c783fa95d75013f` (gắn cả 4 subnets)
  - **Inbound rules:** `*` Deny `0.0.0.0/0` & `::/0` (chặn toàn bộ truy cập từ bên ngoài)
  - **Outbound rules:** Rule `100` Allow `0.0.0.0/0` & Rule `101` Allow `::/0` (cho phép truy cập từ trong ra ngoài)

## Ảnh minh chứng
- Resource map tổng quan VPC: ![VPC Resource Map](../screenshots/bai_1_01_vpc_resource_map.jpg)
- Danh sách 4 Subnets: ![Subnets](../screenshots/bai_1_02_subnets.jpg)
- Public Route Table: ![Public Route Table](../screenshots/bai_1_03_public_route_table.png)
- Subnet Associations (`f8-public-rt`): ![Public RT Subnets](../screenshots/bai_1_04_public_rt_subnets.jpg)
- NACL Outbound Rules: ![NACL Outbound](../screenshots/bai_1_05_nacl_outbound.jpg)
- NACL Inbound Rules: ![NACL Inbound](../screenshots/bai_1_06_nacl_inbound.jpg)

### Quá trình triển khai
- Main Route Table trước khi đổi tên: ![Main Route Table](../screenshots/process/bai_1_p01_main_route_table.jpg)
