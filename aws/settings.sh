# Used by the other scripts in this folder.
export AWS_DEFAULT_REGION=us-east-2
export MSYS_NO_PATHCONV=1   # stops Git Bash on Windows from changing paths like /aws/service/...

NAME=linux-server-lab
TAG="Key=Project,Value=$NAME"
ACCOUNT=$(aws sts get-caller-identity --query Account --output text) || exit 1
BUCKET=$NAME-$ACCOUNT
TOPIC=arn:aws:sns:$AWS_DEFAULT_REGION:$ACCOUNT:$NAME-alerts
