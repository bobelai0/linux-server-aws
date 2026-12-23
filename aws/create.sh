#!/bin/bash
# Creates everything except the server: backup bucket, IAM role, email alerts, firewall rules, SSH key.
# Usage: ./create.sh you@example.com path/to/key.pub
set -euo pipefail
cd "$(dirname "$0")"
source settings.sh
EMAIL=$1
PUBKEY=$2

echo "Bucket"
aws s3api create-bucket --bucket "$BUCKET" \
  --create-bucket-configuration "LocationConstraint=$AWS_DEFAULT_REGION" > /dev/null
aws s3api put-public-access-block --bucket "$BUCKET" --public-access-block-configuration \
  BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-bucket-lifecycle-configuration --bucket "$BUCKET" --lifecycle-configuration file://bucket-lifecycle.json > /dev/null
aws s3api put-bucket-tagging --bucket "$BUCKET" --tagging "TagSet=[{$TAG}]"

echo "Role"
aws iam create-role --role-name $NAME --assume-role-policy-document file://role-trust.json --tags "$TAG" > /dev/null
sed "s/BUCKET_NAME/$BUCKET/" role-policy.json > role-policy.tmp.json
aws iam put-role-policy --role-name $NAME --policy-name $NAME --policy-document file://role-policy.tmp.json
aws iam create-instance-profile --instance-profile-name $NAME > /dev/null
aws iam add-role-to-instance-profile --instance-profile-name $NAME --role-name $NAME

echo "Alerts"
aws sns create-topic --name $NAME-alerts --tags "$TAG" > /dev/null
aws sns subscribe --topic-arn "$TOPIC" --protocol email --notification-endpoint "$EMAIL" > /dev/null

echo "Firewall rules and key"
MY_IP=$(curl -s https://checkip.amazonaws.com)
VPC=$(aws ec2 describe-vpcs --filters Name=is-default,Values=true --query 'Vpcs[0].VpcId' --output text)
SG=$(aws ec2 create-security-group --group-name $NAME --description "SSH from one address, HTTP from anywhere" \
  --vpc-id "$VPC" --tag-specifications "ResourceType=security-group,Tags=[{$TAG}]" --query GroupId --output text)
aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port 22 --cidr "$MY_IP/32" > /dev/null
aws ec2 authorize-security-group-ingress --group-id "$SG" --protocol tcp --port 80 --cidr 0.0.0.0/0 > /dev/null
aws ec2 import-key-pair --key-name $NAME --public-key-material "fileb://$PUBKEY" \
  --tag-specifications "ResourceType=key-pair,Tags=[{$TAG}]" > /dev/null

echo "Done. Click the link in the email from AWS or the alerts won't be sent."
