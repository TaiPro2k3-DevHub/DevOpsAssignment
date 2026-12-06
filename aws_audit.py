#!/usr/bin/env python3
"""
Quet nhanh tai nguyen AWS hay quen & chi phi thang hien tai (chi dung python3 stdlib + aws cli).
Mac dinh: quet tai nguyen mien phi ($0) + tuy chon --cost de xem bill Cost Explorer ($0.01/lan).
"""

import argparse
import concurrent.futures
import datetime as dt
import json
import subprocess
import sys
from decimal import Decimal


def run_aws(args, profile, region=None):
    cmd = ["aws", *args, "--profile", profile, "--output", "json"]
    if region:
        cmd.extend(["--region", region])
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0:
        return None, res.stderr.strip()
    try:
        return json.loads(res.stdout) if res.stdout.strip() else {}, None
    except json.JSONDecodeError as e:
        return None, str(e)


def get_enabled_regions(profile):
    data, err = run_aws(
        ["ec2", "describe-regions", "--filters", "Name=opt-in-status,Values=opt-in-not-required,opted-in"],
        profile,
        region="us-east-1",
    )
    if err or not data:
        return ["us-east-1", "ap-southeast-1", "ap-southeast-2"]
    return sorted(r["RegionName"] for r in data.get("Regions", []))


def scan_region(region, profile):
    findings = []

    # 1. EC2 instances (khong tinh terminated)
    ec2, _ = run_aws(
        ["ec2", "describe-instances", "--filters", "Name=instance-state-name,Values=pending,running,stopping,stopped"],
        profile,
        region,
    )
    if ec2:
        for res in ec2.get("Reservations", []):
            for i in res.get("Instances", []):
                findings.append(f"[{region}] EC2 {i['InstanceId']} ({i['InstanceType']}) - {i['State']['Name']}")

    # 2. EBS Volumes
    vols, _ = run_aws(["ec2", "describe-volumes"], profile, region)
    if vols:
        for v in vols.get("Volumes", []):
            note = "CHUA GAN EC2 (available!)" if v["State"] == "available" else v["State"]
            findings.append(f"[{region}] EBS Volume {v['VolumeId']} ({v['Size']} GiB {v['VolumeType']}) - {note}")

    # 3. EBS Snapshots (do minh tao)
    snaps, _ = run_aws(["ec2", "describe-snapshots", "--owner-ids", "self"], profile, region)
    if snaps and snaps.get("Snapshots"):
        total_gb = sum(s.get("VolumeSize", 0) for s in snaps["Snapshots"])
        findings.append(f"[{region}] EBS Snapshots: {len(snaps['Snapshots'])} cai (~{total_gb} GiB)")

    # 4. Elastic IPs
    eips, _ = run_aws(["ec2", "describe-addresses"], profile, region)
    if eips:
        for a in eips.get("Addresses", []):
            status = "da gan" if a.get("AssociationId") else "CHUA GAN (mat ~$3.6/thang!)"
            findings.append(f"[{region}] Elastic IP {a.get('PublicIp')} ({a.get('AllocationId')}) - {status}")

    # 5. NAT Gateways
    nats, _ = run_aws(["ec2", "describe-nat-gateways", "--filter", "Name=state,Values=pending,available"], profile, region)
    if nats:
        for n in nats.get("NatGateways", []):
            findings.append(f"[{region}] NAT Gateway {n['NatGatewayId']} - {n['State']} (~$32+/thang!)")

    # 6. Load Balancers (ALB/NLB)
    elbs, _ = run_aws(["elbv2", "describe-load-balancers"], profile, region)
    if elbs:
        for lb in elbs.get("LoadBalancers", []):
            findings.append(f"[{region}] Load Balancer {lb['LoadBalancerName']} ({lb['Type']}) (~$16+/thang!)")

    # 7. RDS Databases
    rds, _ = run_aws(["rds", "describe-db-instances"], profile, region)
    if rds:
        for db in rds.get("DBInstances", []):
            findings.append(f"[{region}] RDS {db['DBInstanceIdentifier']} ({db['DBInstanceClass']}) - {db['DBInstanceStatus']}")

    # 8. WAFv2 Regional
    waf, _ = run_aws(["wafv2", "list-web-acls", "--scope", "REGIONAL"], profile, region)
    if waf:
        for w in waf.get("WebACLs", []):
            findings.append(f"[{region}] WAFv2 Regional {w['Name']}")

    # 9. ECR Repos
    ecr, _ = run_aws(["ecr", "describe-repositories"], profile, region)
    if ecr and ecr.get("repositories"):
        names = ", ".join(r["repositoryName"] for r in ecr["repositories"])
        findings.append(f"[{region}] ECR Repositories ({len(ecr['repositories'])}): {names}")

    # 10. ECS Clusters có service dang chay
    ecs, _ = run_aws(["ecs", "list-clusters"], profile, region)
    if ecs and ecs.get("clusterArns"):
        for c_arn in ecs["clusterArns"]:
            svcs, _ = run_aws(["ecs", "list-services", "--cluster", c_arn], profile, region)
            if svcs and svcs.get("serviceArns"):
                findings.append(f"[{region}] ECS Cluster {c_arn.split('/')[-1]}: {len(svcs['serviceArns'])} service(s)")

    return findings


def scan_global(profile):
    findings = []

    # CloudFront distributions
    cf, _ = run_aws(["cloudfront", "list-distributions"], profile)
    if cf:
        items = (cf.get("DistributionList") or {}).get("Items") or []
        for d in items:
            waf_note = "CO GAN WAF!" if d.get("WebACLId") else "khong WAF"
            findings.append(f"[global] CloudFront {d['Id']} ({d['DomainName']}) - {d['Status']}, {waf_note}")

    # CloudFront WAFv2 (phai query o us-east-1 voi scope CLOUDFRONT)
    waf_cf, _ = run_aws(["wafv2", "list-web-acls", "--scope", "CLOUDFRONT"], profile, region="us-east-1")
    if waf_cf:
        for w in waf_cf.get("WebACLs", []):
            findings.append(f"[global/us-east-1] WAFv2 CloudFront {w['Name']} (toi thieu $5/thang + $1/rule!)")

    # S3 Buckets
    s3, _ = run_aws(["s3api", "list-buckets"], profile)
    if s3 and s3.get("Buckets"):
        names = ", ".join(b["Name"] for b in s3["Buckets"])
        findings.append(f"[global] S3 Buckets ({len(s3['Buckets'])}): {names}")

    return findings


def check_cost_explorer(profile):
    today = dt.datetime.now(dt.timezone.utc).date()
    start = today.replace(day=1).isoformat()
    end = (today + dt.timedelta(days=1)).isoformat()

    data, err = run_aws(
        [
            "ce", "get-cost-and-usage",
            "--time-period", f"Start={start},End={end}",
            "--granularity", "MONTHLY",
            "--metrics", "UnblendedCost",
            "--group-by", "Type=DIMENSION,Key=SERVICE", "Type=DIMENSION,Key=USAGE_TYPE",
        ],
        profile,
        region="us-east-1",
    )
    if err or not data:
        print(f"Loi Cost Explorer: {err}")
        return

    print(f"\n=== CHI PHI THANG NAY ({start} -> {end}, Cost Explorer) ===")
    total = Decimal("0")
    rows = []
    for g in data["ResultsByTime"][0]["Groups"]:
        svc, ut = g["Keys"]
        amt = Decimal(g["Metrics"]["UnblendedCost"]["Amount"])
        total += amt
        if amt != 0:
            rows.append((amt, svc, ut))

    print(f"Tong cong: ${total:.2f}")
    for amt, svc, ut in sorted(rows, reverse=True):
        print(f"  ${amt:>8.4f}  {svc} | {ut}")


def main():
    parser = argparse.ArgumentParser(description="Kiem tra nhanh tai nguyen AWS va chi phi")
    parser.add_argument("--profile", default="personal", help="Ten AWS profile (mac dinh: personal)")
    parser.add_argument("--regions", nargs="+", help="Chi quet cac region chi dinh (vd: ap-southeast-2 us-east-1) cho nhanh")
    parser.add_argument("--cost", action="store_true", help="Goi them Cost Explorer xem bill thang nay ($0.01/lan)")
    args = parser.parse_args()

    ident, err = run_aws(["sts", "get-caller-identity"], args.profile)
    if err:
        print(f"Khong doc duoc profile '{args.profile}': {err}", file=sys.stderr)
        sys.exit(1)

    print(f"Account: {ident['Account']} | ARN: {ident['Arn']}")
    print("Dang quet tai nguyen tren cac region (mien phi $0)...")

    regions = args.regions if args.regions else get_enabled_regions(args.profile)
    all_findings = []

    with concurrent.futures.ThreadPoolExecutor(max_workers=20) as ex:
        fut_global = ex.submit(scan_global, args.profile)
        fut_regions = [ex.submit(scan_region, r, args.profile) for r in regions]
        all_findings.extend(fut_global.result())
        for f in concurrent.futures.as_completed(fut_regions):
            all_findings.extend(f.result())

    print("\n=== TAI NGUYEN DANG TON TAI ===")
    if not all_findings:
        print("  (Khong tim thay tai nguyen nao trong danh sach kiem tra)")
    else:
        for line in sorted(all_findings):
            print(" ", line)

    if args.cost:
        check_cost_explorer(args.profile)


if __name__ == "__main__":
    main()
