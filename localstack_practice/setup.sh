#!/bin/bash
set -euo pipefail

# Credentials giả cho LocalStack (tuyệt đối không đụng tới tài khoản AWS thật)
export AWS_ACCESS_KEY_ID="test"
export AWS_SECRET_ACCESS_KEY="test"
export AWS_DEFAULT_REGION="ap-southeast-2"
export AWS_PAGER=""

ENDPOINT="http://localhost:14566"

echo "1. Kiểm tra LocalStack đã sẵn sàng chưa..."
curl -fsS "${ENDPOINT}/_localstack/health" | python3 -m json.tool

echo ""
echo "2. Tạo S3 bucket & upload file mẫu..."
aws --endpoint-url="$ENDPOINT" s3 mb s3://demo-localstack-bucket 2>/dev/null || true
echo "Hello LocalStack!" | aws --endpoint-url="$ENDPOINT" s3 cp - s3://demo-localstack-bucket/hello.txt
aws --endpoint-url="$ENDPOINT" s3 ls s3://demo-localstack-bucket/

echo ""
echo "3. Tạo bảng DynamoDB 'demo-users' & thêm dữ liệu mẫu..."
if ! aws --endpoint-url="$ENDPOINT" dynamodb describe-table --table-name demo-users >/dev/null 2>&1; then
  aws --endpoint-url="$ENDPOINT" dynamodb create-table \
    --table-name demo-users \
    --attribute-definitions AttributeName=userId,AttributeType=S \
    --key-schema AttributeName=userId,KeyType=HASH \
    --billing-mode PAY_PER_REQUEST >/dev/null
fi
aws --endpoint-url="$ENDPOINT" dynamodb put-item \
  --table-name demo-users \
  --item '{"userId":{"S":"u1"},"name":{"S":"Tai Phan"},"role":{"S":"DevOps Learner"}}'

echo ""
echo "4. Đóng gói & deploy Lambda 'hello-localstack'..."
rm -f lambda.zip
(cd lambda && zip -q -r ../lambda.zip handler.py)

if aws --endpoint-url="$ENDPOINT" lambda get-function --function-name hello-localstack >/dev/null 2>&1; then
  aws --endpoint-url="$ENDPOINT" lambda update-function-code \
    --function-name hello-localstack \
    --zip-file fileb://lambda.zip >/dev/null
  aws --endpoint-url="$ENDPOINT" lambda wait function-updated-v2 \
    --function-name hello-localstack
else
  aws --endpoint-url="$ENDPOINT" lambda create-function \
    --function-name hello-localstack \
    --runtime python3.12 \
    --role arn:aws:iam::000000000000:role/lambda-role \
    --handler handler.lambda_handler \
    --zip-file fileb://lambda.zip \
    --environment "Variables={TABLE_NAME=demo-users}" >/dev/null
  aws --endpoint-url="$ENDPOINT" lambda wait function-active-v2 \
    --function-name hello-localstack
fi

echo ""
echo "5. Tạo Lambda Function URL để gọi HTTP trực tiếp..."
FUNCTION_URL=$(aws --endpoint-url="$ENDPOINT" lambda get-function-url-config \
  --function-name hello-localstack --query 'FunctionUrl' --output text 2>/dev/null || true)

if [ -z "$FUNCTION_URL" ] || [ "$FUNCTION_URL" = "None" ]; then
  FUNCTION_URL=$(aws --endpoint-url="$ENDPOINT" lambda create-function-url-config \
    --function-name hello-localstack \
    --auth-type NONE \
    --query 'FunctionUrl' --output text)
fi

echo ""
echo "=== HOÀN TẤT ==="
echo "Lambda Function URL: $FUNCTION_URL"
echo "Đang gọi thử Function URL..."
curl -sS "$FUNCTION_URL" | python3 -m json.tool
