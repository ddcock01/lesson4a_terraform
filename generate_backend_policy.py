import json, os, re
from pathlib import Path

account, region, bucket, key = (os.environ[x] for x in ('ACCOUNT', 'REGION', 'BUCKET', 'KEY'))
assert re.fullmatch(r'[0-9]{12}', account) and region == 'us-east-1'
assert re.fullmatch(r'[a-z][a-z0-9-]{1,38}[a-z0-9]-' + account + '-us-east-1', bucket)
assert len(bucket) <= 63 and key == 'module1/lab4a/terraform.tfstate'

arn = f'arn:aws:s3:::{bucket}'
state = f'{arn}/{key}'
lock = state + '.tflock'
policy = {
    'Version': '2012-10-17',
    'Statement': [
        {'Sid': 'ListBackend', 'Effect': 'Allow', 'Action': 's3:ListBucket', 'Resource': arn},
        {'Sid': 'ReadWriteState', 'Effect': 'Allow', 'Action': ['s3:GetObject', 's3:PutObject'], 'Resource': state},
        {'Sid': 'ManageLock', 'Effect': 'Allow', 'Action': ['s3:GetObject', 's3:PutObject', 's3:DeleteObject'], 'Resource': lock},
        {'Sid': 'DenyStateDeletion', 'Effect': 'Deny', 'Action': ['s3:DeleteObject', 's3:DeleteObjectVersion'], 'Resource': state},
        {'Sid': 'DenyVersionDeletion', 'Effect': 'Deny', 'Action': 's3:DeleteObjectVersion', 'Resource': arn + '/*'},
        {
            'Sid': 'DenyBackendControlChanges',
            'Effect': 'Deny',
            'Action': [
                's3:DeleteBucket', 's3:PutBucketVersioning', 's3:PutBucketPolicy',
                's3:DeleteBucketPolicy', 's3:PutBucketPublicAccessBlock',
                's3:PutEncryptionConfiguration', 's3:PutBucketOwnershipControls',
                's3:PutLifecycleConfiguration', 's3:PutReplicationConfiguration', 's3:PutBucketAcl'
            ],
            'Resource': arn,
        },
    ],
}

with Path('backend-runtime-policy.json').open('x') as f:
    json.dump(policy, f, indent=2)
    f.write('\n')
