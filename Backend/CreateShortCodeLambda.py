"""POST /shorten

Request body:  {"url": "https://example.com/long/link"}
Response:      {"short_code": "aB3xK9q", "short_url": "https://<api-domain>/aB3xK9q"}
"""
import json
import os
import secrets
import string
import time

import boto3
from botocore.exceptions import ClientError

# Created once per container, reused across invocations (faster)
table = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])

CHARACTERS = string.ascii_letters + string.digits  # a-z A-Z 0-9
CODE_LENGTH = 7


def response(status_code, body):
    return {
        "statusCode": status_code,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body),
    }


def generate_code():
    return "".join(secrets.choice(CHARACTERS) for _ in range(CODE_LENGTH))


def handler(event, context):
    # 1. Read and parse the request body
    try:
        body = json.loads(event.get("body") or "{}")
    except json.JSONDecodeError:
        return response(400, {"error": "Body must be valid JSON"})

    long_url = (body.get("url") or "").strip()

    # 2. Validate the URL
    if not long_url.startswith(("http://", "https://")):
        return response(400, {"error": "URL must start with http:// or https://"})

    # 3. Generate a code and save it.
    #    ConditionExpression = only write if this code doesn't exist yet.
    #    A collision is very rare, but if it happens we just try a new code.
    for _ in range(3):
        code = generate_code()
        try:
            table.put_item(
                Item={
                    "short_code": code,
                    "long_url": long_url,
                    "clicks": 0,
                    "created_at": int(time.time()),
                },
                ConditionExpression="attribute_not_exists(short_code)",
            )
            break
        except ClientError as e:
            if e.response["Error"]["Code"] != "ConditionalCheckFailedException":
                raise  # real error -> shows in CloudWatch Logs
    else:
        return response(500, {"error": "Could not create a short code, please try again"})

    # 4. Build the short URL from the API Gateway domain
    #    (the redirect Lambda lives behind this same domain)
    domain = event["requestContext"]["domainName"]
    return response(201, {
        "short_code": code,
        "short_url": f"https://{domain}/{code}",
    })