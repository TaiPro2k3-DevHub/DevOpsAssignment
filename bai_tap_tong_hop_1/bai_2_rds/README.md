# Bài tập 2: RDS

## Yêu cầu đề bài
Dựng RDS với yêu cầu sau:
- [x] Nằm trong VPC bài 1 (`f8-vpc`)
- [x] DB engine là Postgres 18 (`PostgreSQL 18.3-R2`)
- [x] Instance class: `db.t4g.micro` *(trong đề ghi `t4g.micore`)*
- [x] 20GB storage (`gp3`, `20 GiB`)
- [x] Có thể tiếp nhận hàng nghìn requests cùng lúc (dùng **RDS Proxy**)
- [x] DB nằm trong private subnet (`f8-private-subnet-1`, `f8-private-subnet-2`)
- [x] DB ở nhiều AZ (Multi-AZ DB instance deployment: `ap-southeast-2a`, `ap-southeast-2b`)
- [x] Auto backup 2 lần 1 ngày (RDS automated backup + AWS Backup snapshot rule `Every 12 hours`)

## Kết quả & Thông số triển khai
- **Region:** `ap-southeast-2`
- **DB Identifier:** `f8-postgres` (`PostgreSQL 18.3-R2`, `db.t4g.micro`, Multi-AZ DB instance)
- **DB Endpoint:** `f8-postgres.c7wmcm2ca5dg.ap-southeast-2.rds.amazonaws.com:5432`
- **Initial Database / Username:** `f8db` / `postgres`
- **DB Subnet Group:** `f8-rds-subnet-group` (`subnet-00e48ab0166db775a`, `subnet-00781e65f631e179c`)
- **Security Groups:**
  - `f8-rds-sg` (`sg-04c5b1797c2bbc73b`): chỉ cho phép TCP `5432` từ `f8-rds-proxy-sg`
  - `f8-rds-proxy-sg` (`sg-085691abd27351450`): gắn cho RDS Proxy
- **Secrets Manager:** `f8-postgres-secret` (`arn:aws:secretsmanager:ap-southeast-2:561598984108:secret:f8-postgres-secret-IeHV4c`)
- **RDS Proxy:** `f8-postgres-proxy`
  - **Proxy Endpoint:** `f8-postgres-proxy.proxy-c7wmcm2ca5dg.ap-southeast-2.rds.amazonaws.com:5432`
- **AWS Backup Plan:** `f8-rds-backup-2x-daily` (rule `twice-daily-snapshot`, `Every 12 hours`, retention `7 days`, gán resource `f8-postgres`)

## Ảnh minh chứng
- RDS `f8-postgres`: ![RDS f8-postgres](../screenshots/bai_2_01_rds_f8_postgres.jpg)
- AWS Backup Plan (2 lần/ngày): ![AWS Backup Plan](../screenshots/bai_2_02_aws_backup_plan.jpg)
- RDS Proxy `f8-postgres-proxy`: ![RDS Proxy](../screenshots/bai_2_03_rds_proxy.jpg)

### Quá trình triển khai
1. Tạo DB Subnet Group (`f8-rds-subnet-group`): ![Create DB Subnet Group](../screenshots/process/bai_2_p01_create_db_subnet_group.jpg)
2. Tạo Security Group `f8-rds-proxy-sg`: ![Create SG RDS Proxy](../screenshots/process/bai_2_p02_create_sg_rds_proxy.jpg)
3. Tạo Security Group `f8-rds-sg`: ![Create SG RDS](../screenshots/process/bai_2_p03_create_sg_rds.jpg)
4. Danh sách Security Groups: ![Security Groups List](../screenshots/process/bai_2_p04_security_groups_list.jpg)
5. Tạo RDS — Engine & Multi-AZ: ![Create RDS Engine](../screenshots/process/bai_2_p05_create_rds_engine.jpg)
6. Tạo RDS — Settings (`PostgreSQL 18.3-R2`): ![Create RDS Settings](../screenshots/process/bai_2_p06_create_rds_settings.png)
7. Tạo RDS — Connectivity: ![Create RDS Connectivity](../screenshots/process/bai_2_p07_create_rds_connectivity.png)
8. Tạo RDS — Additional Configuration & Backup: ![Create RDS Additional](../screenshots/process/bai_2_p08_create_rds_additional.jpg)
9. Tạo Secret trong Secrets Manager: ![Create Secret](../screenshots/process/bai_2_p09_create_secret.jpg)
10. Secret `f8-postgres-secret` đã tạo: ![Secret Created](../screenshots/process/bai_2_p10_secret_created.jpg)
11. Tạo RDS Proxy (`f8-postgres-proxy`): ![Create RDS Proxy](../screenshots/process/bai_2_p11_create_rds_proxy.png)
12. Tạo Backup Rule (`Every 12 hours`): ![Create Backup Rule](../screenshots/process/bai_2_p12_create_backup_rule.png)
13. Gán resource `f8-postgres` cho Backup Plan: ![Assign Backup Resource](../screenshots/process/bai_2_p13_assign_backup_resource.jpg)
