#!/usr/bin/env bash
set -euo pipefail

PROFILE="${1:-${PROFILE:-personal}}"
REGION="${2:-${REGION:-ap-southeast-2}}"
PROJECT="${PROJECT:-f8}"

echo "=== Cleaning up manual AWS resources (profile=$PROFILE, region=$REGION, project=$PROJECT) ==="

# 1. AWS Backup plans matching ${PROJECT}-rds-backup-2x-daily
PLAN_IDS=$(aws backup list-backup-plans --region "$REGION" --profile "$PROFILE" \
  --query "BackupPlansList[?BackupPlanName=='${PROJECT}-rds-backup-2x-daily'].BackupPlanId" --output text || true)
for plan_id in $PLAN_IDS; do
  [ -z "$plan_id" ] && continue
  echo "Deleting backup selections for plan: $plan_id"
  SEL_IDS=$(aws backup list-backup-selections --backup-plan-id "$plan_id" --region "$REGION" --profile "$PROFILE" \
    --query 'BackupSelectionsList[*].SelectionId' --output text || true)
  for sel_id in $SEL_IDS; do
    [ -z "$sel_id" ] && continue
    aws backup delete-backup-selection --backup-plan-id "$plan_id" --selection-id "$sel_id" --region "$REGION" --profile "$PROFILE"
  done
  echo "Deleting backup plan: $plan_id"
  aws backup delete-backup-plan --backup-plan-id "$plan_id" --region "$REGION" --profile "$PROFILE"
done

# 2. RDS Proxy
if aws rds describe-db-proxies --db-proxy-name "${PROJECT}-postgres-proxy" --region "$REGION" --profile "$PROFILE" >/dev/null 2>&1; then
  echo "Deleting RDS Proxy: ${PROJECT}-postgres-proxy..."
  aws rds delete-db-proxy --db-proxy-name "${PROJECT}-postgres-proxy" --region "$REGION" --profile "$PROFILE" >/dev/null
  echo "Waiting for RDS Proxy to be deleted (releases private subnet ENIs)..."
  while aws rds describe-db-proxies --db-proxy-name "${PROJECT}-postgres-proxy" --region "$REGION" --profile "$PROFILE" >/dev/null 2>&1; do
    sleep 10
  done
  echo "RDS Proxy deleted."
else
  echo "RDS Proxy ${PROJECT}-postgres-proxy not found, skipping."
fi

# 3. RDS DB Instance
if aws rds describe-db-instances --db-instance-identifier "${PROJECT}-postgres" --region "$REGION" --profile "$PROFILE" >/dev/null 2>&1; then
  echo "Deleting RDS instance: ${PROJECT}-postgres (skipping final snapshot)..."
  aws rds delete-db-instance \
    --db-instance-identifier "${PROJECT}-postgres" \
    --skip-final-snapshot \
    --delete-automated-backups \
    --region "$REGION" \
    --profile "$PROFILE" >/dev/null
  echo "Waiting for RDS instance to finish deleting (this takes ~3-5 minutes)..."
  aws rds wait db-instance-deleted --db-instance-identifier "${PROJECT}-postgres" --region "$REGION" --profile "$PROFILE"
  echo "RDS instance deleted."
else
  echo "RDS instance ${PROJECT}-postgres not found, skipping."
fi

# 4. DB Subnet Group
if aws rds describe-db-subnet-groups --db-subnet-group-name "${PROJECT}-rds-subnet-group" --region "$REGION" --profile "$PROFILE" >/dev/null 2>&1; then
  echo "Deleting DB subnet group: ${PROJECT}-rds-subnet-group..."
  aws rds delete-db-subnet-group --db-subnet-group-name "${PROJECT}-rds-subnet-group" --region "$REGION" --profile "$PROFILE"
fi

# 5. Secrets Manager Secret (force delete without recovery window so Terraform can recreate same name cleanly)
if aws secretsmanager describe-secret --secret-id "${PROJECT}-postgres-secret" --region "$REGION" --profile "$PROFILE" >/dev/null 2>&1; then
  echo "Force-deleting secret: ${PROJECT}-postgres-secret..."
  aws secretsmanager delete-secret \
    --secret-id "${PROJECT}-postgres-secret" \
    --force-delete-without-recovery \
    --region "$REGION" \
    --profile "$PROFILE" >/dev/null
fi

# 6. Auto-generated RDS Proxy IAM service roles
ROLE_NAMES=$(aws iam list-roles --profile "$PROFILE" --query 'Roles[?starts_with(RoleName, `rds-proxy-role-`)].RoleName' --output text || true)
for role_name in $ROLE_NAMES; do
  [ -z "$role_name" ] && continue
  echo "Deleting IAM role: $role_name..."
  MANAGED_POLICIES=$(aws iam list-attached-role-policies --role-name "$role_name" --profile "$PROFILE" --query 'AttachedPolicies[*].PolicyArn' --output text || true)
  for arn in $MANAGED_POLICIES; do
    [ -z "$arn" ] && continue
    aws iam detach-role-policy --role-name "$role_name" --policy-arn "$arn" --profile "$PROFILE"
  done
  INLINE_POLICIES=$(aws iam list-role-policies --role-name "$role_name" --profile "$PROFILE" --query 'PolicyNames[*]' --output text || true)
  for pname in $INLINE_POLICIES; do
    [ -z "$pname" ] && continue
    aws iam delete-role-policy --role-name "$role_name" --policy-name "$pname" --profile "$PROFILE"
  done
  aws iam delete-role --role-name "$role_name" --profile "$PROFILE"
done

# 7. VPC and all networking children
VPC_ID=$(aws ec2 describe-vpcs --region "$REGION" --profile "$PROFILE" \
  --filters "Name=tag:Name,Values=${PROJECT}-vpc" --query 'Vpcs[0].VpcId' --output text || true)

if [ -n "$VPC_ID" ] && [ "$VPC_ID" != "None" ]; then
  echo "Cleaning up VPC: $VPC_ID (${PROJECT}-vpc)..."

  # 7a. Revoke rules & delete custom Security Groups
  SG_IDS=$(aws ec2 describe-security-groups --region "$REGION" --profile "$PROFILE" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query "SecurityGroups[?GroupName!='default'].GroupId" --output text || true)
  for sg_id in $SG_IDS; do
    [ -z "$sg_id" ] && continue
    INGRESS=$(aws ec2 describe-security-groups --group-ids "$sg_id" --region "$REGION" --profile "$PROFILE" \
      --query 'SecurityGroups[0].IpPermissions' --output json)
    if [ "$INGRESS" != "[]" ] && [ "$INGRESS" != "null" ]; then
      aws ec2 revoke-security-group-ingress --group-id "$sg_id" --ip-permissions "$INGRESS" --region "$REGION" --profile "$PROFILE" >/dev/null || true
    fi
    EGRESS=$(aws ec2 describe-security-groups --group-ids "$sg_id" --region "$REGION" --profile "$PROFILE" \
      --query 'SecurityGroups[0].IpPermissionsEgress' --output json)
    if [ "$EGRESS" != "[]" ] && [ "$EGRESS" != "null" ]; then
      aws ec2 revoke-security-group-egress --group-id "$sg_id" --ip-permissions "$EGRESS" --region "$REGION" --profile "$PROFILE" >/dev/null || true
    fi
  done
  for sg_id in $SG_IDS; do
    [ -z "$sg_id" ] && continue
    echo "Deleting security group: $sg_id"
    aws ec2 delete-security-group --group-id "$sg_id" --region "$REGION" --profile "$PROFILE"
  done

  # 7b. Disassociate route tables & delete non-main route tables
  ASSOC_IDS=$(aws ec2 describe-route-tables --region "$REGION" --profile "$PROFILE" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query 'RouteTables[*].Associations[?!Main].RouteTableAssociationId' --output text || true)
  for assoc_id in $ASSOC_IDS; do
    [ -z "$assoc_id" ] && continue
    aws ec2 disassociate-route-table --association-id "$assoc_id" --region "$REGION" --profile "$PROFILE"
  done

  RT_IDS=$(aws ec2 describe-route-tables --region "$REGION" --profile "$PROFILE" \
    --filters "Name=vpc-id,Values=$VPC_ID" \
    --query 'RouteTables[?!(Associations[?Main])].RouteTableId' --output text || true)
  for rt_id in $RT_IDS; do
    [ -z "$rt_id" ] && continue
    echo "Deleting route table: $rt_id"
    aws ec2 delete-route-table --route-table-id "$rt_id" --region "$REGION" --profile "$PROFILE"
  done

  # 7c. Detach & delete Internet Gateways
  IGW_IDS=$(aws ec2 describe-internet-gateways --region "$REGION" --profile "$PROFILE" \
    --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query 'InternetGateways[*].InternetGatewayId' --output text || true)
  for igw_id in $IGW_IDS; do
    [ -z "$igw_id" ] && continue
    echo "Detaching & deleting IGW: $igw_id"
    aws ec2 detach-internet-gateway --internet-gateway-id "$igw_id" --vpc-id "$VPC_ID" --region "$REGION" --profile "$PROFILE"
    aws ec2 delete-internet-gateway --internet-gateway-id "$igw_id" --region "$REGION" --profile "$PROFILE"
  done

  # 7d. Delete Egress-Only Internet Gateways
  EIGW_IDS=$(aws ec2 describe-egress-only-internet-gateways --region "$REGION" --profile "$PROFILE" \
    --filters "Name=attachment.vpc-id,Values=$VPC_ID" --query 'EgressOnlyInternetGateways[*].EgressOnlyInternetGatewayId' --output text || true)
  for eigw_id in $EIGW_IDS; do
    [ -z "$eigw_id" ] && continue
    echo "Deleting Egress-only IGW: $eigw_id"
    aws ec2 delete-egress-only-internet-gateway --egress-only-internet-gateway-id "$eigw_id" --region "$REGION" --profile "$PROFILE" >/dev/null
  done

  # 7e. Delete Subnets
  SUBNET_IDS=$(aws ec2 describe-subnets --region "$REGION" --profile "$PROFILE" \
    --filters "Name=vpc-id,Values=$VPC_ID" --query 'Subnets[*].SubnetId' --output text || true)
  for subnet_id in $SUBNET_IDS; do
    [ -z "$subnet_id" ] && continue
    echo "Deleting subnet: $subnet_id"
    aws ec2 delete-subnet --subnet-id "$subnet_id" --region "$REGION" --profile "$PROFILE"
  done

  # 7f. Delete VPC
  echo "Deleting VPC: $VPC_ID"
  aws ec2 delete-vpc --vpc-id "$VPC_ID" --region "$REGION" --profile "$PROFILE"
else
  echo "VPC ${PROJECT}-vpc not found, skipping."
fi

echo "=== Cleanup complete! Run 'make audit' at repo root to double-check. ==="
