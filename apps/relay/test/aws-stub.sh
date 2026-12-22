#!/usr/bin/env bash
set -u
state="$STUB_STATE"
printf '%q ' "$@" >>"$state/argv.log"
printf '\n' >>"$state/argv.log"
words=()
skip=0
for a in "$@"; do
  if [ "$skip" = 1 ]; then skip=0; continue; fi
  case "$a" in --profile | --region) skip=1 ;; *) words+=("$a") ;; esac
done
call="${words[0]} ${words[1]}"
value() {
  local i
  for ((i = 2; i < ${#words[@]}; i++)); do
    if [ "${words[$i]}" = "$1" ]; then echo "${words[$((i + 1))]}"; return; fi
  done
}
missing() { echo "An error occurred (NotFound) when calling $call" >&2; exit 254; }
conflict() { echo "An error occurred (Conflict) when calling $call" >&2; exit 254; }
secret='{"Environment":{"Variables":{"RELAY_TOKEN":"STUB-SECRET-OUTPUT"}}}'
case "$call" in
  "iam get-role") [ -f "$state/role" ] || missing; echo arn:aws:iam::123456789012:role/stub ;;
  "iam create-role") [ -f "$state/role" ] && conflict; touch "$state/role"; echo arn:aws:iam::123456789012:role/stub ;;
  "iam attach-role-policy") [ -f "$state/role" ] || missing ;;
  "lambda get-function") [ -f "$state/function" ] || missing; echo "$secret" ;;
  "lambda create-function") [ -f "$state/function" ] && conflict; touch "$state/function"; echo "$secret" ;;
  "lambda update-function-code" | "lambda update-function-configuration") [ -f "$state/function" ] || missing; echo "$secret" ;;
  "lambda wait") ;;
  "lambda get-function-url-config") [ -f "$state/url" ] || missing; echo https://stub.relay.example.test/ ;;
  "lambda create-function-url-config") [ -f "$state/url" ] && conflict; touch "$state/url" ;;
  "lambda get-policy")
    [ -s "$state/policy" ] || missing
    printf '{"Version":"2012-10-17","Statement":[%s]}\n' "$(paste -sd, "$state/policy")" ;;
  "lambda add-permission")
    grep -qs "\"Sid\":\"$(value --statement-id)\"" "$state/policy" && conflict
    printf '{"Sid":"%s","Effect":"Allow"}\n' "$(value --statement-id)" >>"$state/policy" ;;
  "logs describe-log-groups") if [ -f "$state/logs" ]; then echo 1; else echo 0; fi ;;
  "logs create-log-group") [ -f "$state/logs" ] && conflict; touch "$state/logs" ;;
  "logs put-retention-policy") [ -f "$state/logs" ] || missing ;;
  "lambda get-account-settings") cat "$state/account-limit" 2>/dev/null || echo 1000 ;;
  "lambda put-function-concurrency") [ -f "$state/function" ] || missing ;;
  *) echo "aws stub: unexpected call: $call" >&2; exit 99 ;;
esac
