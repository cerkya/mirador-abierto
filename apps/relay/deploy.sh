#!/usr/bin/env bash
set -euo pipefail

NAME=mirador-feed-relay
REGION=us-east-1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

usage() {
  echo "usage: RELAY_TOKEN=<hex token> apps/relay/deploy.sh [--profile <aws profile>]" >&2
}
while (($#)); do
  case "$1" in
    --profile)
      [[ -n "${2:-}" ]] || { usage; exit 1; }
      AWS_PROFILE="$2"
      shift 2
      ;;
    -h | --help)
      usage
      exit 0
      ;;
    *)
      usage
      exit 1
      ;;
  esac
done

: "${AWS_PROFILE:?set AWS_PROFILE to the AWS CLI profile that deploys the relay}"
if [[ -z "${RELAY_TOKEN:-}" ]]; then
  echo "RELAY_TOKEN is empty; refusing to deploy a relay nobody can call" >&2
  exit 1
fi
if [[ ! "$RELAY_TOKEN" =~ ^[0-9a-fA-F]{32,}$ ]]; then
  echo "RELAY_TOKEN must be at least 32 hex characters (openssl rand -hex 32)" >&2
  exit 1
fi

aws_() {
  aws --profile "$AWS_PROFILE" --region "$REGION" "$@"
}

work="$(mktemp -d)"
trap 'rm -rf "$work"' EXIT

if ! role_arn="$(aws_ iam get-role --role-name "$NAME" --query Role.Arn --output text 2>/dev/null)"; then
  cat >"$work/trust.json" <<'JSON'
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Principal": { "Service": "lambda.amazonaws.com" },
      "Action": "sts:AssumeRole"
    }
  ]
}
JSON
  role_arn="$(aws_ iam create-role --role-name "$NAME" \
    --assume-role-policy-document "file://$work/trust.json" \
    --query Role.Arn --output text)"
  echo "created role $NAME"
fi
aws_ iam attach-role-policy --role-name "$NAME" \
  --policy-arn arn:aws:iam::aws:policy/service-role/AWSLambdaBasicExecutionRole

cp "$HERE/src/handler.mjs" "$work/handler.mjs"
(cd "$work" && python3 -m zipfile -c relay.zip handler.mjs)

printf '{"Variables":{"RELAY_TOKEN":"%s"}}' "$RELAY_TOKEN" >"$work/env.json"
config=(
  --runtime nodejs22.x
  --handler handler.handler
  --memory-size 256
  --timeout 15
  --environment "file://$work/env.json"
)

if aws_ lambda get-function --function-name "$NAME" >/dev/null 2>&1; then
  aws_ lambda update-function-code --function-name "$NAME" \
    --zip-file "fileb://$work/relay.zip" --architectures arm64 --output text --query FunctionArn \
    >/dev/null
  aws_ lambda wait function-updated --function-name "$NAME"
  aws_ lambda update-function-configuration --function-name "$NAME" --role "$role_arn" \
    "${config[@]}" --output text --query FunctionArn >/dev/null
  aws_ lambda wait function-updated --function-name "$NAME"
  echo "updated function $NAME"
else
  for attempt in 1 2 3 4 5 6; do
    if aws_ lambda create-function --function-name "$NAME" --role "$role_arn" \
      --architectures arm64 --zip-file "fileb://$work/relay.zip" "${config[@]}" \
      --output text --query FunctionArn >/dev/null; then
      break
    fi
    if [[ $attempt -eq 6 ]]; then
      echo "could not create $NAME; the role may not have propagated yet, run again" >&2
      exit 1
    fi
    echo "waiting for the new role to propagate ($attempt)" >&2
    sleep 10
  done
  aws_ lambda wait function-active-v2 --function-name "$NAME"
  echo "created function $NAME"
fi

RESERVED=5
account_limit="$(aws_ lambda get-account-settings --query AccountLimit.ConcurrentExecutions --output text)"
if ((account_limit - RESERVED >= 10)); then
  aws_ lambda put-function-concurrency --function-name "$NAME" \
    --reserved-concurrent-executions "$RESERVED" >/dev/null
else
  echo "the account allows $account_limit concurrent Lambda runs, too few to reserve $RESERVED for $NAME; ask AWS to raise the limit and deploy again" >&2
fi

if ! aws_ lambda get-function-url-config --function-name "$NAME" >/dev/null 2>&1; then
  aws_ lambda create-function-url-config --function-name "$NAME" --auth-type NONE \
    --output text --query FunctionUrl >/dev/null
  echo "created the Function URL"
fi

policy="$(aws_ lambda get-policy --function-name "$NAME" --query Policy --output text 2>/dev/null || true)"
if [[ "$policy" != *'"Sid":"public-url"'* ]]; then
  aws_ lambda add-permission --function-name "$NAME" --statement-id public-url \
    --action lambda:InvokeFunctionUrl --principal '*' --function-url-auth-type NONE >/dev/null
fi
if [[ "$policy" != *'"Sid":"public-url-invoke"'* ]]; then
  aws_ lambda add-permission --function-name "$NAME" --statement-id public-url-invoke \
    --action lambda:InvokeFunction --principal '*' --invoked-via-function-url >/dev/null
fi

log_group="/aws/lambda/$NAME"
if [[ "$(aws_ logs describe-log-groups --log-group-name-prefix "$log_group" \
  --query "logGroups[?logGroupName=='$log_group'] | length(@)" --output text)" == "0" ]]; then
  aws_ logs create-log-group --log-group-name "$log_group"
fi
aws_ logs put-retention-policy --log-group-name "$log_group" --retention-in-days 7

url="$(aws_ lambda get-function-url-config --function-name "$NAME" \
  --query FunctionUrl --output text)"
echo "Function URL: ${url%/}"
