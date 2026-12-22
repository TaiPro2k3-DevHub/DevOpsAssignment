import json
import os
import boto3


def lambda_handler(event, context):
    """Demo Lambda chạy trên LocalStack, đọc danh sách item từ DynamoDB local."""
    table_name = os.environ.get("TABLE_NAME", "demo-users")
    dynamodb = boto3.resource("dynamodb")
    table = dynamodb.Table(table_name)

    items = table.scan().get("Items", [])

    return {
        "statusCode": 200,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(
            {
                "message": "Hello from LocalStack Lambda!",
                "table": table_name,
                "users": items,
                "path": event.get("rawPath", "/"),
            },
            ensure_ascii=False,
        ),
    }
