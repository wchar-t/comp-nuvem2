source ./.env.sh

echo "hello localstack" > /tmp/hello.txt
awsls s3api put-object --bucket ingestor-raw \
  --key hello.txt \
  --body /tmp/hello.txt \
  --content-type text/plain >/dev/null
echo "Upload feito para s3://ingestor-raw/hello.txt"

echo "Aguardando processamento..."
sleep 2

echo "Listando objetos no processed:"
awsls s3api list-objects-v2 --bucket ingestor-processed | jq '.Contents[].Key'

echo "Consultando Dynamo (scan):"
awsls dynamodb scan --table-name files | jq '.Items'

# 6.3 Chamada de API (ajuste API_ID/STAGE conforme apigw.sh)
API_ID="$1"
BASE="http://192.168.10.25:4566/restapis/$API_ID/$STAGE/_user_request_"

echo "GET /files"
curl -s "$BASE/files?limit=100" | jq

echo "GET /files/{id}"
curl -s "$BASE/files/hello.txt" | jq
