source ./.env.sh


awsls s3api create-bucket --bucket ingestor-raw --region $AWS_DEFAULT_REGION --create-bucket-configuration LocationConstraint=$AWS_DEFAULT_REGION >/dev/null || true
awsls s3api create-bucket --bucket ingestor-processed --region $AWS_DEFAULT_REGION --create-bucket-configuration LocationConstraint=$AWS_DEFAULT_REGION >/dev/null || true
echo "Buckets criados."


awsls dynamodb create-table \
  --table-name files \
  --attribute-definitions AttributeName=pk,AttributeType=S \
  --key-schema AttributeName=pk,KeyType=HASH \
  --billing-mode PAY_PER_REQUEST >/dev/null || true
echo "DynamoDB table 'files' criada."


ROLE_NAME=lambda-exec
awsls iam create-role \
  --role-name $ROLE_NAME \
  --assume-role-policy-document '{
    "Version":"2012-10-17",
    "Statement":[{"Effect":"Allow","Principal":{"Service":"lambda.amazonaws.com"},"Action":"sts:AssumeRole"}]
  }' >/dev/null || true

awsls iam put-role-policy \
  --role-name $ROLE_NAME \
  --policy-name inline-all \
  --policy-document '{
    "Version": "2012-10-17",
    "Statement": [
      {"Effect":"Allow","Action":["logs:*"], "Resource":"*"},
      {"Effect":"Allow","Action":["s3:*"],   "Resource":"*"},
      {"Effect":"Allow","Action":["dynamodb:*"], "Resource":"*"},
      {"Effect":"Allow","Action":["lambda:*"], "Resource":"*"},
      {"Effect":"Allow","Action":["apigateway:*"], "Resource":"*"}
    ]
  }' >/dev/null || true

ROLE_ARN="arn:aws:iam::000000000000:role/${ROLE_NAME}"
echo "IAM role pronta: ${ROLE_ARN}"
