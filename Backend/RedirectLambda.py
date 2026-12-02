"""GET /{code}

Looks up the short code, adds 1 to its click count,
and redirects the browser to the original long URL.
"""
import os

import boto3
from botocore.exceptions import ClientError

table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])


def handler(event, context):
    code = event["pathParameters"]["code"]

    try:
        # One call does both jobs: increments clicks AND returns the item.
        # The condition makes it fail if the code doesn't exist
        # (otherwise UpdateItem would create a new empty item).
        result = table.update_item(
            Key={"short_code": code},
            UpdateExpression="ADD clicks :one",
            ConditionExpression="attribute_exists(short_code)",
            ExpressionAttributeValues={":one": 1},
            ReturnValues="ALL_NEW",
        )
    except ClientError as e:
        if e.response["Error"]["Code"] == "ConditionalCheckFailedException":
            return {
                "statusCode": 404,
                "headers": {"Content-Type": "text/html"},
                "body": "<h1>404 - Short link not found</h1>",
            }
        raise

    long_url = result["Attributes"]["long_url"]

    # 302 = temporary redirect. Browsers don't cache it,
    # so every visit reaches Lambda and gets counted.
    return {
        "statusCode": 302,
        "headers": {"Location": long_url},
    }