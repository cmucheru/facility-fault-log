#!/usr/bin/env bash
# Task 4: upload, check access control, retrieve. Usage: scripts/s3_demo.sh <bucket> <region>
set -euo pipefail
BUCKET="${1:?bucket}"; REGION="${2:?region}"
KEY=demo/hello.txt
# Use the AWS CLI container with this project's sign-in.
aws() { docker run --rm -v "$HOME/.aws-faultlog:/root/.aws" -v "$PWD:/work" -w /work amazon/aws-cli "$@"; }
work="$(mktemp -d s3tmp.XXXXXX)"; trap 'rm -rf "$work"' EXIT

echo "Facility Fault Log storage demo $(date -u +%FT%TZ)" > "$work/hello.txt"

echo "== 1. Upload"
aws s3 cp "$work/hello.txt" "s3://$BUCKET/$KEY" --region "$REGION"

echo "== 2. Access settings"
aws s3api get-public-access-block --bucket "$BUCKET" --region "$REGION"
aws s3api get-bucket-encryption --bucket "$BUCKET" --region "$REGION"
aws s3api get-bucket-versioning --bucket "$BUCKET" --region "$REGION"

echo "== 3. Anonymous request (expect 403)"
code=$(curl -s -o /dev/null -w '%{http_code}' "https://$BUCKET.s3.$REGION.amazonaws.com/$KEY")
echo "HTTP $code"; test "$code" = 403

echo "== 4. Authenticated download and integrity check"
aws s3 cp "s3://$BUCKET/$KEY" "$work/downloaded.txt" --region "$REGION"
cmp "$work/hello.txt" "$work/downloaded.txt" && cat "$work/downloaded.txt"

echo "== 5. Temporary access with a 60 second presigned URL (do not share the URL)"
url=$(aws s3 presign "s3://$BUCKET/$KEY" --expires-in 60 --region "$REGION")
curl -fsS "$url"

echo "== 6. Object versions"
aws s3api list-object-versions --bucket "$BUCKET" --prefix "$KEY" --region "$REGION" \
  --query 'Versions[].{Version:VersionId,Latest:IsLatest,Modified:LastModified}' --output table
