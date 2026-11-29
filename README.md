# WINC

Whitenose Integrates Nomadic Circuit

## What is WINC?

The first purpose of WINC is to provide my personal devops environment for my test and study.
But If you want to use this WINC, you can use it.
I'll do my best to make it easy to use using Terraform, GitOps, Environment Variables, and so on.

## What is included?

-   Terraform codes (for AWS)
-   GitOps codes (for Kubernetes)
    -   Support EKS, NAS.
-   DevOps tools
    -   ArgoCD
    -   Rancher
    -   Telepresence

## Requirements

1. terraform - 1.9.8
2. eksctl - 0.194.0
3. kubectl 1.30.2

## How to use?

1. Set `.env` file using `.env.example` file. Recommanded to use `direnv`.

### Install External Secrets Operator on EKS

Apply the base Terraform stack first and wait for the EKS cluster to be active. Then enable ESO with the same AWS profile and a network path to the EKS API.

```sh
export AWS_PROFILE=h-app
export TF_VAR_enable_external_secrets=true
plan_file=$(mktemp)
terraform -chdir=terraform init
terraform -chdir=terraform plan -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

Terraform installs the controller and its CRDs in the cluster. The controller runs in the `external-secrets` namespace. Keep `TF_VAR_enable_external_secrets=true` in your Terraform environment while you want the release installed. To sync secrets, configure a `SecretStore` or `ClusterSecretStore`, grant it access to the source secrets, and create the corresponding `ExternalSecret` resources.

### Use the EKS Auto Mode workload pools

After EKS Auto Mode is active, apply the manifests using the kubeconfig context for `WINC-eks`. The `winc-apps` pool uses On-Demand capacity and `winc-spot` uses Spot capacity. Both pools use the `default` NodeClass provisioned by the built-in `general-purpose` pool.

```sh
aws eks update-kubeconfig --name WINC-eks --region ap-northeast-2 --profile h-app --alias winc-h-app
kubectl --context winc-h-app apply -k k8s/common/karpenter/base
kubectl --context winc-h-app get nodepool winc-apps winc-spot
```

To run a workload on `winc-apps`, set these fields in its Pod spec.

```yaml
nodeSelector:
  karpenter.sh/nodepool: winc-apps
tolerations:
  - key: node-pool
    operator: Equal
    value: winc-apps
    effect: NoSchedule
```

For a workload that can tolerate interruption, use `winc-spot` as both the node selector and toleration value. A Pod that selects `winc-spot` waits for Spot capacity when none is available.

## Environment Variables

Table of Environment Variables

| Name                  | Description           | Default | Required                  | Allowed Values        |
| --------------------- | --------------------- | ------- | ------------------------- | --------------------- |
| AWS_ACCESS_KEY_ID     | AWS Access Key ID     |         | Yes                       | AWS provided value    |
| AWS_SECRET_ACCESS_KEY | AWS Secret Access Key |         | Yes                       | AWS provided value    |
| GITHUB_ID             | Github ID             |         | If use private repository | Github provided value |
| GITHUB_SECRET         | Github Secret         |         | If use private repository | Github provided value |
