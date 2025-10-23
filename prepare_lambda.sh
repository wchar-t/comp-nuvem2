source ./.env.sh

zip -j lambda_ingest.zip lambda_ingest.py
zip -j lambda_api.zip lambda_api.py

awsls lambda create-function \
  --function-name FileIngest \
  --runtime python3.10 \
  --handler lambda_ingest.handler \
  --role arn:aws:iam::000000000000:role/lambda-exec \
  --environment "Variables={FILES_TABLE=files,PROCESSED_BUCKET=ingestor-processed,LOCALSTACK_ENDPOINT=$ENDPOINT}" \
  --zip-file fileb://lambda_ingest.zip >/dev/null

awsls lambda create-function \
  --function-name FilesAPI \
  --runtime python3.10 \
  --handler lambda_api.handler \
  --role arn:aws:iam::000000000000:role/lambda-exec \
  --environment "Variables={FILES_TABLE=files,LOCALSTACK_ENDPOINT=$ENDPOINT}" \
  --zip-file fileb://lambda_api.zip >/dev/null

awsls lambda wait function-active-v2 --function-name FileIngest
awsls lambda wait function-active-v2 --function-name FilesAPI

awsls lambda add-permission \
  --function-name FileIngest \
  --statement-id s3invoke \
  --action lambda:InvokeFunction \
  --principal s3.amazonaws.com \
  --source-arn arn:aws:s3:::ingestor-raw >/dev/null

awsls s3api put-bucket-notification-configuration \
  --bucket ingestor-raw \
  --notification-configuration file://s3notif.json

rm lambda_ingest.zip
rm lambda_api.zip