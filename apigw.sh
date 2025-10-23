source ./.env.sh

API_NAME=files-api
API_ID=$(awsls apigateway create-rest-api --name "$API_NAME" | jq -r .id)
ROOT_ID=$(awsls apigateway get-resources --rest-api-id "$API_ID" | jq -r '.items[] | select(.path=="/") | .id')

# /files
FILES_ID=$(awsls apigateway create-resource --rest-api-id "$API_ID" --parent-id "$ROOT_ID" --path-part files | jq -r .id)
awsls apigateway put-method --rest-api-id "$API_ID" --resource-id "$FILES_ID" --http-method GET --authorization-type "NONE" >/dev/null
awsls apigateway put-integration \
  --rest-api-id "$API_ID" --resource-id "$FILES_ID" --http-method GET \
  --type AWS_PROXY \
  --integration-http-method POST \
  --uri arn:aws:apigateway:sa-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:sa-east-1:000000000000:function:FilesAPI/invocations >/dev/null

# /files/{id}
ID_ID=$(awsls apigateway create-resource --rest-api-id "$API_ID" --parent-id "$FILES_ID" --path-part "{id}" | jq -r .id)
awsls apigateway put-method --rest-api-id "$API_ID" --resource-id "$ID_ID" --http-method GET --authorization-type "NONE" >/dev/null
awsls apigateway put-integration \
  --rest-api-id "$API_ID" --resource-id "$ID_ID" --http-method GET \
  --type AWS_PROXY \
  --integration-http-method POST \
  --uri arn:aws:apigateway:sa-east-1:lambda:path/2015-03-31/functions/arn:aws:lambda:sa-east-1:000000000000:function:FilesAPI/invocations >/dev/null

# Permitir API Gateway invocar a Lambda
awsls lambda add-permission \
  --function-name FilesAPI \
  --statement-id apigw-invoke \
  --action lambda:InvokeFunction \
  --principal apigateway.amazonaws.com \
  --source-arn "arn:aws:execute-api:sa-east-1:000000000000:${API_ID}/*/GET/*" >/dev/null || true

awsls apigateway create-deployment --rest-api-id "$API_ID" --stage-name "$STAGE" >/dev/null
echo "API_ID=$API_ID"
echo "Invoke URL (LocalStack): $ENDPOINT/restapis/$API_ID/$STAGE/_user_request_"
