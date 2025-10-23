import os, json, datetime
import boto3
from boto3.dynamodb.conditions import Attr

ENDPOINT = os.getenv("LOCALSTACK_ENDPOINT", None)
region = os.getenv("AWS_REGION", "sa-east-1")

def _resource(service):
    if ENDPOINT:
        return boto3.resource(service, endpoint_url=ENDPOINT, region_name=region)
    return boto3.resource(service, region_name=region)

ddb = _resource("dynamodb")
TABLE = ddb.Table(os.getenv("FILES_TABLE", "files"))

def parse_iso(s):
    try:
        if s.endswith("Z"):
            s = s[:-1]
        return datetime.datetime.fromisoformat(s)
    except Exception:
        return None

def resp(status, body, headers=None):
    h = {"Content-Type": "application/json"}
    if headers: h.update(headers)
    return {"statusCode": status, "headers": h, "body": json.dumps(body)}

def list_files(params):
    limit = min(int(params.get("limit", "100")), 100)
    status_f = params.get("status")
    from_s  = params.get("from")
    to_s    = params.get("to")
    token   = params.get("nextToken")

    filt = None
    if status_f:
        filt = Attr("status").eq(status_f)

    if from_s or to_s:
        if from_s:
            filt = (filt & Attr("processedAt").gte(from_s)) if filt else Attr("processedAt").gte(from_s)
        if to_s:
            filt = (filt & Attr("processedAt").lte(to_s)) if filt else Attr("processedAt").lte(to_s)

    scan_kwargs = {"Limit": limit}
    if filt is not None:
        scan_kwargs["FilterExpression"] = filt
    if token:
        scan_kwargs["ExclusiveStartKey"] = json.loads(token)

    data = TABLE.scan(**scan_kwargs)
    items = data.get("Items", [])
    next_token = data.get("LastEvaluatedKey")
    return resp(200, {"items": items, "nextToken": json.dumps(next_token) if next_token else None})

def get_file(pk):
    if not pk.startswith("file#"):
        pk = "file#" + pk
      
    out = TABLE.get_item(Key={"pk": pk})
    item = out.get("Item")
    
    if not item:
        return resp(404, {"message": "not found"})
      
    return resp(200, item)

def handler(event, context):
    path = event.get("path", "")
    method = event.get("httpMethod", "GET")
    qs = event.get("queryStringParameters") or {}
    path_params = (event.get("pathParameters") or {})

    if method == "GET" and path.endswith("/files") and not path_params.get("id"):
        return list_files(qs)

    if method == "GET" and path_params.get("id"):
        return get_file(path_params["id"])

    return resp(404, {"message": "route not found"})
