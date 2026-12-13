#!/usr/bin/env bash
set -Eeuo pipefail
umask 077
export AWS_PAGER=""

trap 'echo "Bootstrap stopped. Inspect any partially created bucket; do not delete it." >&2' ERR

for cmd in aws python3 terraform; do
  command -v "$cmd" >/dev/null || { echo "Missing $cmd" >&2; exit 1; }
done

[[ -f terraform.tfvars && -f backend.tf ]] || { echo "Wrong project directory" >&2; exit 1; }

for f in backend.hcl terraform.tfstate terraform.tfstate.backup terraform.tfstate.d; do
  [[ ! -e "$f" ]] || { echo "Existing $f: stop and review" >&2; exit 1; }
done

# Reject environment/CLI overrides that could alter the approved configuration.
if env | grep -qE '^(TF_VAR_|TF_CLI_ARGS|TF_WORKSPACE=|TF_DATA_DIR=|AWS_ENDPOINT_URL)'; then
  echo "Unexpected environment override; review before continuing" >&2
  exit 1
fi
if compgen -G '*.auto.tfvars' >/dev/null || compgen -G '*.auto.tfvars.json' >/dev/null || [[ -e terraform.tfvars.json ]]; then
  echo "Unexpected variable file; stop" >&2
  exit 1
fi

values=$(python3 - << 'PY' | tr -d '\r'
import hcl2, re
with open('terraform.tfvars', encoding='utf-8') as f:
    d = hcl2.load(f)
checks = {
    'aws_region': r'us-east-1',
    'expected_account_id': r'[0-9]{12}',
    'state_bucket_prefix': r'[a-z][a-z0-9-]{1,38}[a-z0-9]',
    'state_key': r'module1/lab4a/terraform\.tfstate',
}
for k, pattern in checks.items():
    v = d.get(k)
    if not isinstance(v, str) or not re.fullmatch(pattern, v):
        raise SystemExit(f'Invalid bootstrap input: {k}')
    print(v)
PY
)
{ read -r REGION; read -r ACCOUNT; read -r PREFIX; read -r KEY; } <<< "$values"

ACTUAL=$(aws sts get-caller-identity --query Account --output text --region "$REGION" | tr -d '\r')
[[ "$ACTUAL" == "$ACCOUNT" ]] || { echo "AWS account mismatch" >&2; exit 1; }

BUCKET="${PREFIX}-${ACCOUNT}-${REGION}"
[[ ${#BUCKET} -le 63 ]] || { echo "Bucket name too long" >&2; exit 1; }

printf 'Account: %s\nRegion: %s\nBucket: %s\nState key: %s\n' "$ACCOUNT" "$REGION" "$BUCKET" "$KEY"

# ListBuckets is a bootstrap-only permission. Refuse if this bucket already exists in our account.
existing=$(aws s3api list-buckets --query "Buckets[?Name=='${BUCKET}'].Name" --output text --region "$REGION" | tr -d '\r')
[[ -z "$existing" || "$existing" == None ]] || { echo "Existing bucket: review, do not adopt" >&2; exit 1; }

read -r -p "Type CREATE $BUCKET to authorize: " confirmation
[[ "$confirmation" == "CREATE $BUCKET" ]] || { echo "Cancelled"; exit 1; }

# us-east-1 is special: omit LocationConstraint.
aws s3api create-bucket --bucket "$BUCKET" --region "$REGION"
aws s3api wait bucket-exists --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION"

aws s3api put-public-access-block --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true

aws s3api put-bucket-ownership-controls --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" \
  --ownership-controls 'Rules=[{ObjectOwnership=BucketOwnerEnforced}]'

aws s3api put-bucket-encryption --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'

aws s3api put-bucket-versioning --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" \
  --versioning-configuration Status=Enabled

policy=$(python3 - "$BUCKET" << 'PY' | tr -d '\r'
import json, sys
arn = 'arn:aws:s3:::' + sys.argv[1]
print(json.dumps({'Version':'2012-10-17','Statement':[{
  'Sid':'DenyInsecureTransport','Effect':'Deny','Principal':'*',
  'Action':'s3:*','Resource':[arn,arn+'/*'],
  'Condition':{'Bool':{'aws:SecureTransport':'false'}}
}]}))
PY
)
aws s3api put-bucket-policy --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" --policy "$policy"

# Verify the settings before writing the backend configuration.
[[ $(aws s3api get-bucket-versioning --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION" --query Status --output text | tr -d '\r') == Enabled ]]
aws s3api get-public-access-block --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION"
aws s3api get-bucket-encryption --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION"
aws s3api get-bucket-ownership-controls --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION"
aws s3api get-bucket-policy --bucket "$BUCKET" --expected-bucket-owner "$ACCOUNT" --region "$REGION"

# Noclobber protects an existing local backend file.
(
  set -o noclobber
  cat > backend.hcl << HCL
bucket              = "$BUCKET"
key                 = "$KEY"
region              = "$REGION"
encrypt             = true
use_lockfile        = true
allowed_account_ids = ["$ACCOUNT"]
HCL
)

echo "Backend configuration generated. Review controls before initialization."
echo "Wait at least 15 minutes after first enabling versioning before writing objects."
