# Review of ec2-dynamodb.json (Dec 15): about 9/10

## Strong
- Trust vs permission policy kept separate and explained in your notes.
- Exactly the 4 actions asked; resource scoped to one table ARN; Query only on indexes, with the reason.
- (c) correct and complete: instance profile, IMDSv2, short-lived rotating credentials, no keys on disk.
- IMDSv2 enforcement noted (SSRF protection).

## Check / fix
1. `aws:SourceAccount` in the EC2 trust policy: confused-deputy conditions only work if the service
   sends that key when it assumes the role. The standard EC2 trust policy has no condition. If EC2
   doesn't send it, the instance silently gets no credentials. Test it (or drop it) before relying on it.
2. The real guard for EC2 roles is `iam:PassRole`: whoever can launch an instance with this role
   gets its permissions. Restrict PassRole to specific roles and add
   `"Condition": {"StringEquals": {"iam:PassedToService": "ec2.amazonaws.com"}}`.
3. If the table uses a customer-managed KMS key, the role also needs kms:Decrypt / kms:GenerateDataKey
   (and Encrypt) on that key ARN.
4. Split into two files so the CLI can use them:
   `aws iam create-role --assume-role-policy-document file://ec2-dynamodb-trust.json`
   `aws iam put-role-policy ... --policy-document file://ec2-dynamodb-permissions.json`

## Optional hardening (architect points)
- Per-tenant rows: `dynamodb:LeadingKeys` condition on the partition key.
- Private path: VPC gateway endpoint for DynamoDB + endpoint policy; `aws:SourceVpce` condition.
- Guardrails above the role: permission boundary, SCP denying dynamodb:DeleteTable in prod.

---

# Re-review (Dec 20, split into four files): 9.5/10

All points applied: trust policy without the untested condition, permissions unchanged, a separate
PassRole policy (one role ARN + iam:PassedToService), a KMS statement restricted with kms:ViaService,
and notes with a "File | Attach to | Purpose" table plus the CLI commands. Splitting by WHO the policy
attaches to (role vs the people who launch instances) is the right way to organise IAM.

Small points:
- KMS: AWS's examples for DynamoDB with a customer-managed key also include kms:DescribeKey (and
  kms:CreateGrant for whoever creates the table). If calls fail with a KMS error, check those first.
- PassRole alone doesn't launch anything: the launcher also needs ec2:RunInstances (+ iam:GetInstanceProfile).
  Launch with `--iam-instance-profile Name=orders-app-ec2-role --metadata-options HttpTokens=required`.
