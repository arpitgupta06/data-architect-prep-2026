# EC2 -> DynamoDB `orders` (ap-south-1, account 111122223333)

Role name used in the files: `orders-app-ec2-role` (change it if yours differs).

| File | Attach to | Purpose |
|---|---|---|
| `ec2-dynamodb-trust.json` | the role's trust policy | Only the EC2 service can assume the role |
| `ec2-dynamodb-permissions.json` | the role | GetItem, PutItem, UpdateItem, Query on `orders` and its indexes |
| `ec2-dynamodb-passrole.json` | the people or pipelines that launch instances | Who may attach the role, and only to EC2 |
| `ec2-dynamodb-kms.json` | the role, only if the table uses a customer-managed KMS key | Decrypt / GenerateDataKey / DescribeKey on that key. Replace `REPLACE-WITH-KEY-ID` first |

```bash
aws iam create-role --role-name orders-app-ec2-role \
  --assume-role-policy-document file://ec2-dynamodb-trust.json
aws iam put-role-policy --role-name orders-app-ec2-role --policy-name orders-dynamodb \
  --policy-document file://ec2-dynamodb-permissions.json
aws iam create-instance-profile --instance-profile-name orders-app-ec2-role
aws iam add-role-to-instance-profile --instance-profile-name orders-app-ec2-role \
  --role-name orders-app-ec2-role
```

Launching the instance (the launcher needs `ec2:RunInstances` as well as the PassRole policy; PassRole alone launches nothing).
IMDSv2 is enforced from the start:

```bash
aws ec2 run-instances --image-id <ami-id> --instance-type <type> \
  --iam-instance-profile Name=orders-app-ec2-role \
  --metadata-options HttpTokens=required
```

## c) Credentials without stored keys
The role is attached to the instance through an instance profile, so the AWS SDK fetches short-lived,
auto-rotating credentials from the instance metadata service (IMDSv2, 169.254.169.254). No access keys are on the server.

## Interview points
- **No `aws:SourceAccount` in the trust policy.** The standard EC2 trust policy has none. If EC2 does not send that
  key, the assume fails and the instance silently gets no credentials. Not tested here, so it is removed.
- **`iam:PassRole` is the real control.** Anyone who can launch an instance with this role gets its permissions.
  Limit PassRole to this one role ARN, with `iam:PassedToService = ec2.amazonaws.com`.
- **KMS.** AWS-owned and AWS-managed keys need nothing. A customer-managed key needs the KMS statement above, and the
  key policy must also allow the role (or the account via IAM). Otherwise reads and writes fail with perfect DynamoDB permissions.
  If a call fails with a KMS error, check `kms:DescribeKey` first. Whoever creates the table with your own key
  also needs `kms:CreateGrant` (not the app role, so it is not in the role's policy).
- **Wildcard.** The only `*` is `index/*` in a resource ARN (how IAM names indexes). Use explicit index names if you prefer.
- **PassRole is only half of launching.** The launcher also needs `ec2:RunInstances`.
- **Hardening.** Require IMDSv2 on the instance (`HttpTokens=required`), as in the launch command above.


The folder has four policies, and they aren't all the same type.

| File | Type | Attached to | What it answers |
|---|---|---|---|
| `ec2-dynamodb-trust.json` | Resource-based policy (the role's trust policy) | The role itself | Who can assume this role |
| `ec2-dynamodb-permissions.json` | Identity-based policy (inline or managed) | The role | What the role can do |
| `ec2-dynamodb-passrole.json` | Identity-based policy | The people or pipelines that launch instances | Who can attach the role to EC2 |
| `ec2-dynamodb-kms.json` | Identity-based policy | The role | Permission to use the KMS key |

**Two ways to tell them apart:**
- **Principal:** an identity-based policy has no `Principal` element, because the identity it's attached to is the principal. A resource-based policy must have one. Only the trust policy has `"Principal": { "Service": "ec2.amazonaws.com" }`.
- **Resource:** an identity-based policy says which resources the identity may touch. A resource-based policy is attached to the resource and says who may touch it.

**The trust policy:** it is the one resource-based policy that is special in IAM. It is the only resource-based policy for roles, and it controls who can assume the role, not what the role can do. A role needs both: the trust policy lets EC2 assume it, and the permission policy decides what it can do once assumed.

**KMS:** the key's own key policy is also resource-based. For a customer-managed key, the key policy must allow the role, or allow the account so IAM policies apply. The identity-based KMS file alone isn't enough if the key policy doesn't allow it. I didn't write a key policy, and there is no resource-based policy on the DynamoDB table.

**How they combine:** when the role and the table are in the same account, an identity-based Allow is enough on its own. The resource-based policies are mainly for cross-account access.