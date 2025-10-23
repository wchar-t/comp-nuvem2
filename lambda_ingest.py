import os, json, hashlib, datetime
import boto3
from urllib.parse import unquote_plus

ENDPOINT = os.getenv("LOCALSTACK_ENDPOINT")
region = os.getenv("AWS_REGION")

def _client(service):
    if ENDPOINT:
        return boto3.client(service, endpoint_url=ENDPOINT, region_name=region)
    return boto3.client(service, region_name=region)

s3 = _client("s3")
ddb = _client("dynamodb")

TABLE = os.getenv("FILES_TABLE", "files")
PROCESSED_BUCKET = os.getenv("PROCESSED_BUCKET", "ingestor-processed")

def sha256_streaming(bucket, key):
    h = hashlib.sha256()
    obj = s3.get_object(Bucket=bucket, Key=key)
    body = obj["Body"]
    
    for chunk in iter(lambda: body.read(1024 * 1024), b""):
        h.update(chunk)
        
    return h.hexdigest()

def put_item(pk, attrs):
    item = {"pk": {"S": pk}}
    
    for k, v in attrs.items():
        if v is None:
            continue
        item[k] = {"S": str(v)}
        
    ddb.put_item(TableName=TABLE, Item=item)

def handler(event, context):
    for rec in event.get("Records", []):
        bucket = rec["s3"]["bucket"]["name"]
        key = unquote_plus(rec["s3"]["object"]["key"])

        head = s3.head_object(Bucket=bucket, Key=key)
        size = head["ContentLength"]
        etag = head.get("ETag", "").strip('"')
        content_type = head.get("ContentType")

        checksum = sha256_streaming(bucket, key)

        pk = f"file#{key}"

        
        put_item(pk, {
            "bucket": bucket,
            "key": key,
            "size": str(size),
            "etag": etag,
            "status": "RAW",
            "contentType": content_type or "",
            "checksum": checksum
        })
        
        s3.copy_object(Bucket=PROCESSED_BUCKET, Key=key,
                       CopySource={"Bucket": bucket, "Key": key},
                       MetadataDirective="REPLACE",
                       ContentType=content_type or "application/octet-stream")
        s3.delete_object(Bucket=bucket, Key=key)

        processed_at = datetime.datetime.utcnow().isoformat() + "Z"
        
        put_item(pk, {
            "bucket": PROCESSED_BUCKET,
            "key": key,
            "size": str(size),
            "etag": etag,
            "status": "PROCESSED",
            "contentType": content_type or "",
            "checksum": checksum,
            "processedAt": processed_at
        })

    return {"statusCode": 200, "body": json.dumps({"ok": True})}
