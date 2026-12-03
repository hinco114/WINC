# WINC

Whitenose Integrates Nomadic Circuit

## WINC란?

WINC는 개인 테스트와 학습을 위한 DevOps 환경을 구성하기 위해 만든 프로젝트입니다.
필요하다면 누구나 가져다 사용할 수 있으며, Terraform, GitOps, 환경 변수 등을 활용해 쉽게 구축할 수 있도록 구성했습니다.

## 구성 요소

- Terraform 코드 (AWS)
- GitOps 매니페스트 (Kubernetes)
  - EKS 지원
- DevOps 도구
  - Argo CD
  - External Secrets Operator
  - Authentik OIDC 연동

## 요구 사항

1. Terraform 1.11 이상
2. eksctl 0.194.0
3. kubectl 1.30.2

## 사용 방법

1. `.env.example` 파일을 참고해 로컬 환경 변수 파일(`.envrc` 등)을 설정합니다. `direnv` 사용을 권장합니다.
2. AWS 인증은 `AWS_PROFILE`을 사용합니다.
3. Terraform 원격 state(S3)를 사용하려면 `terraform/backend.hcl.example`을 복사해 `terraform/backend.hcl`을 만들고 state 버킷 이름을 입력합니다.

```sh
cp terraform/backend.hcl.example terraform/backend.hcl
export AWS_PROFILE=h-app
terraform -chdir=terraform init -backend-config=backend.hcl
```

### EKS에 Argo CD 설치

먼저 기본 Terraform 스택을 적용하고 `WINC-eks` 클러스터가 활성화될 때까지 기다립니다. 그다음 동일한 AWS 프로파일과 EKS API에 접근할 수 있는 환경에서 Argo CD 애드온의 plan과 apply를 실행합니다.

```sh
export AWS_PROFILE=h-app
export TF_VAR_enable_argocd=true
plan_file=$(mktemp)
terraform -chdir=terraform init -backend-config=backend.hcl
terraform -chdir=terraform plan -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

Argo CD 설치를 유지하려면 활성화 및 설정 관련 환경 변수를 Terraform 실행 환경에 계속 유지해야 합니다. 기본 설치에서는 ClusterIP 서비스와 Argo CD 로컬 `admin` 계정을 사용합니다. `WINC-eks`용 kubeconfig 컨텍스트로 포트 포워딩을 시작한 뒤 `https://localhost:8080`으로 접속하세요.

```sh
aws eks update-kubeconfig --name WINC-eks --region ap-northeast-2 --profile h-app --alias winc-h-app
kubectl --context winc-h-app -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d
kubectl --context winc-h-app -n argocd port-forward svc/argocd-server 8080:443
```

외부에서 공개 접속하려면 plan 전에 `TF_VAR_argocd_public_ingress=true`를 설정하세요. ALB는 EKS 리전에 발급된 `TF_VAR_domain_name`용 ACM 인증서를 사용하며, 인증서에 `TF_VAR_argocd_hostname`(미지정 시 `argocd.<TF_VAR_domain_name>`)이 포함되어야 합니다. ExternalDNS를 활성화(`TF_VAR_enable_external_dns=true`)해 두면 Ingress에 할당된 ALB 호스트 이름으로 Cloudflare DNS-only CNAME이 자동 생성·삭제됩니다. 수동으로 확인하려면 아래 명령을 실행하세요.

```sh
kubectl --context winc-h-app -n argocd get ingress argocd-server -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'
```

Authentik을 통한 직접 OIDC 로그인을 사용하려면 [별도의 Authentik Terraform 루트](terraform/terraform-authentik/README.md)로 애플리케이션과 접근 그룹을 먼저 생성하세요.

### External Secrets Operator 및 GHCR Private 이미지 Pull 구성

External Secrets Operator(ESO) 컨트롤러와 CRD는 Argo CD([k8s/infra/apps/external-secrets.yaml](k8s/infra/apps/external-secrets.yaml))가 자동으로 설치·관리합니다.

Terraform에서는 `TF_VAR_enable_external_secrets=true`와 아래 GitHub App 환경 변수 3개가 설정되어 있을 때 `external-secrets` 네임스페이스에 쓰기 전용(`data_wo`)으로 `github-app-pem` Secret(`app-id`, `install-id`, `private-key`)까지만 주입합니다. 실제 ESO 리소스(`GithubAccessToken`, `ClusterSecretStore`, `ClusterExternalSecret`)는 [k8s/infra/ghcr-pull-secret](k8s/infra/ghcr-pull-secret) 매니페스트로 관리되며 Argo CD가 동기화합니다.

```sh
export AWS_PROFILE=h-app
export TF_VAR_enable_external_secrets=true
export TF_VAR_ghcr_github_app_id="123456"
export TF_VAR_ghcr_github_app_install_id="98765432"
export TF_VAR_ghcr_github_app_private_key_path="~/.ssh/github-app.private-key.pem"
plan_file=$(mktemp)
terraform -chdir=terraform plan -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

- `external-secrets` 네임스페이스에서 30분마다 1시간 만료 토큰(`ghs_...`)을 자동 재발급하고, 최소 권한 `ClusterSecretStore`(`ghcr-pull-secret`)를 통해 시스템 네임스페이스(`kube-system`, `kube-public`, `kube-node-lease`, `argocd`, `external-secrets`)를 제외한 모든 네임스페이스에 `github-image-pull` Secret을 동기화합니다.
- Private Key 파일을 교체할 때는 `TF_VAR_ghcr_github_app_key_revision` 값을 올려 다시 적용하세요.
- pull하려는 GHCR Private 컨테이너 패키지가 GitHub App이 설치된 Repository에 연결(Linked)되어 있어야 권한이 허용됩니다.

##### 앱에서 `github-image-pull` Secret 사용하기

자동 동기화된 `github-image-pull` Secret은 노드의 `kubelet`이 이미지를 pull할 때 사용합니다. 아래 두 방식 중 하나를 선택해 연결하세요.

1. **Deployment / Pod 스펙에 직접 지정** *(권장)*

```yaml
spec:
  template:
    spec:
      imagePullSecrets:
        - name: github-image-pull
      containers:
        - name: app
          image: ghcr.io/<owner>/<repo>:<tag>
```

2. **ServiceAccount에 연결** *(해당 SA를 쓰는 모든 Pod에 Kubernetes가 자동 주입)*

```yaml
apiVersion: v1
kind: ServiceAccount
metadata:
  name: my-app-sa
  namespace: my-app
imagePullSecrets:
  - name: github-image-pull
```

특정 네임스페이스의 `default` ServiceAccount에 한 번만 붙여 두려면 아래 명령을 실행합니다.

```sh
kubectl --context winc-h-app -n <네임스페이스> patch serviceaccount default \
  -p '{"imagePullSecrets": [{"name": "github-image-pull"}]}'
```

##### 앱 매니페스트에서 직접 `ExternalSecret` 생성하기

별도의 Secret 이름이 필요해 앱 매니페스트에서 직접 `ExternalSecret`을 생성하고 싶다면, 클러스터 전역의 `ClusterSecretStore`(`ghcr-pull-secret`)를 아래처럼 참조할 수 있습니다. (자동 동기화되는 `github-image-pull`과 이름이 겹치지 않도록 다른 이름을 사용하세요.)

```yaml
apiVersion: external-secrets.io/v1
kind: ExternalSecret
metadata:
  name: my-app-ghcr-pull
  namespace: my-app
spec:
  refreshInterval: "5m"
  secretStoreRef:
    kind: ClusterSecretStore
    name: ghcr-pull-secret
  target:
    name: my-app-ghcr-pull
    creationPolicy: Owner
    template:
      type: kubernetes.io/dockerconfigjson
      data:
        .dockerconfigjson: "{{ .dockerconfigjson }}"
  data:
    - secretKey: dockerconfigjson
      remoteRef:
        key: ghcr-pull-secret-source
        property: .dockerconfigjson
```

### ExternalDNS (Cloudflare) 구성

ExternalDNS 컨트롤러는 Argo CD([k8s/infra/apps/external-dns.yaml](k8s/infra/apps/external-dns.yaml))가 자동으로 설치·관리합니다. Terraform에서는 `TF_VAR_enable_external_dns=true`일 때 `external-dns` 네임스페이스에 쓰기 전용(`data_wo`)으로 `external-dns-cloudflare` Secret(`api-token`, `domain-filter`)까지만 주입합니다.

- `Ingress` 리소스의 `host`와 ALB 주소를 감지해 Cloudflare에 DNS-only CNAME을 자동 생성·갱신·삭제(`policy: sync`)합니다.
- `txtOwnerId: winc-eks`, `txtPrefix: _externaldns.`로 소유권을 구분하므로 기존 수동 DNS 레코드는 건드리지 않습니다. *(기존에 같은 호스트명의 수동 레코드가 남아 있다면 최초 1회 삭제해야 ExternalDNS가 소유권을 가져갑니다.)*
- Cloudflare API 토큰이나 도메인을 바꿀 때는 `TF_VAR_external_dns_secret_revision` 값을 올려 다시 적용하세요.

### Cloudflare Tunnel + 내부 Traefik + ExternalDNS 구성 (ALB 비용 0원, GitOps 자동 노출)

`TF_VAR_enable_cloudflare_tunnel=true`와 `TF_VAR_enable_external_dns=true`를 함께 활성화하면 AWS ALB 없이 표준 Kubernetes `Ingress` 리소스만으로 앱을 자동 공개할 수 있습니다.

1. **Terraform (`cloudflare_tunnel` 모듈)**: Cloudflare Zero Trust에 Remotely-managed Tunnel(`WINC-eks`)을 생성하고, 기본(`TF_VAR_cloudflare_tunnel_wildcard_ingress=true`)으로 `*.<domain_name>` 트래픽을 클러스터 내부 Traefik(`ClusterIP`)으로 전달하도록 구성합니다. 또한 `cloudflared` 토큰 Secret과 `traefik/cloudflare-tunnel-endpoint` ConfigMap(`tunnel-cname`)을 주입합니다.
2. **Argo CD App-of-Apps**: [k8s/infra/apps/cloudflared.yaml](k8s/infra/apps/cloudflared.yaml), [k8s/infra/apps/traefik.yaml](k8s/infra/apps/traefik.yaml), [k8s/infra/apps/external-dns.yaml](k8s/infra/apps/external-dns.yaml)을 자동 배포합니다.
3. **자동 DNS 및 라우팅 흐름**: 앱에서 `ingressClassName: traefik` + `external-dns.kubernetes.io/cloudflare-proxied: "true"` 어노테이션으로 `Ingress`를 만들면, Traefik이 `Ingress.status`에 Tunnel CNAME을 채우고 ExternalDNS가 Cloudflare에 Proxied CNAME을 자동 생성·삭제합니다. (Terraform 재실행 불필요)

```yaml
apiVersion: networking.k8s.io/v1
kind: Ingress
metadata:
  name: my-app
  namespace: default
  annotations:
    external-dns.kubernetes.io/cloudflare-proxied: "true"
spec:
  ingressClassName: traefik
  rules:
    - host: app.example.com
      http:
        paths:
          - path: /
            pathType: Prefix
            backend:
              service:
                name: my-app
                port:
                  number: 80
```

- **Argo CD를 Tunnel로 노출**: `TF_VAR_argocd_public_ingress=false`, `TF_VAR_enable_cloudflare_tunnel=true`, `TF_VAR_cloudflare_tunnel_expose_argocd=true`로 설정하면 Argo CD도 동일한 `traefik` Ingress + ExternalDNS 경로로 노출됩니다.
- **필요한 앱만 선택적 AWS ALB 사용**: `TF_VAR_enable_shared_alb_ingress_class=true`를 켜 두면 공용 `IngressClass`(`eks-auto-alb`, 공유 그룹 `winc-shared`)가 등록됩니다. 참조하는 `Ingress`가 없으면 AWS ALB는 생성되지 않으며(비용 0원), 대용량 업로드나 직접 gRPC가 필요한 앱의 `Ingress`에서만 `ingressClassName: eks-auto-alb`(프록시 어노테이션 제거)로 지정하면 그 시점에만 공유 ALB 1대가 생성됩니다.

```sh
export TF_VAR_enable_external_dns=true
export TF_VAR_enable_cloudflare_tunnel=true
export TF_VAR_cloudflare_tunnel_expose_argocd=true
export TF_VAR_enable_shared_alb_ingress_class=true
```

*(참고: `TF_VAR_cloudflare_api_token`에 `Zone:Read`, `Zone:DNS:Edit`, `Account:Cloudflare One Connector: cloudflared:Edit` 권한이 필요합니다.)*

### Argo CD로 인프라 매니페스트 동기화 (App-of-Apps)

`TF_VAR_enable_argocd=true`로 Argo CD를 설치하면 공식 `argocd-apps` Helm 차트를 통해 루트 `Application`(`winc-infra`)이 자동으로 등록됩니다. 이후 Argo CD가 저장소의 [k8s/infra/apps](k8s/infra/apps) 아래 인프라 애플리케이션(`external-secrets`, `external-dns`, `cloudflared`, `traefik`, `ghcr-pull-secret`, `karpenter-nodepools`)을 자동으로 동기화합니다.

```sh
aws eks update-kubeconfig --name WINC-eks --region ap-northeast-2 --profile h-app --alias winc-h-app
kubectl --context winc-h-app -n argocd get applications
```

*(자동 부트스트랩을 끄려면 `TF_VAR_enable_argocd_infra_bootstrap=false`, 다른 브랜치를 추적하려면 `TF_VAR_argocd_infra_target_revision`을 설정하세요.)*

### EKS Auto Mode 워크로드 풀 사용

위 App-of-Apps 동기화(또는 `kubectl --context winc-h-app apply -k k8s/common/karpenter/base`)를 통해 `winc-apps`(온디맨드)와 `winc-spot`(스팟) NodePool이 생성됩니다. 두 풀 모두 기본 `general-purpose` 풀이 제공하는 `default` NodeClass를 사용합니다.

```sh
kubectl --context winc-h-app get nodepool winc-apps winc-spot
```

`winc-apps` 풀에서 워크로드를 실행하려면 Pod 스펙에 아래 필드를 설정하세요.

```yaml
nodeSelector:
  karpenter.sh/nodepool: winc-apps
tolerations:
  - key: node-pool
    operator: Equal
    value: winc-apps
    effect: NoSchedule
```

중단을 허용할 수 있는 워크로드는 `nodeSelector`와 `tolerations` 값에 모두 `winc-spot`을 지정하세요. `winc-spot`을 선택한 Pod는 스팟 용량이 없을 때 확보될 때까지 대기합니다.

### 인프라 삭제 (Destroy) 절차

EKS 클러스터를 바로 삭제하면 ExternalDNS가 관리하던 Cloudflare DNS 레코드(`CNAME`, `_externaldns.*` `TXT`)나 AWS ALB가 고아(orphan)로 남을 수 있고, `cloudflared` 커넥션이 열려 있는 상태에서는 Cloudflare Tunnel 삭제가 거부(`400 code 1022`)됩니다. 아래 순서로 정리하세요.

> **주의**: [terraform/terraform-authentik](terraform/terraform-authentik)은 Authentik IdP 설정을 관리하는 별도 루트입니다. EKS 테스트 환경을 내릴 때는 **`terraform/` 루트만** 삭제하세요.

1. **모든 `Ingress` 리소스 삭제 및 ExternalDNS·ALB 정리 확인**

```sh
kubectl --context winc-h-app delete ingress --all --all-namespaces
# ExternalDNS 동기화(최대 1분) 후 DNS 레코드 DELETE 로그 확인
kubectl --context winc-h-app -n external-dns logs -l app.kubernetes.io/name=external-dns --tail=20
# 사용 중이던 AWS ALB가 모두 내려갔는지 확인
aws elbv2 describe-load-balancers --profile h-app --region ap-northeast-2 --query 'length(LoadBalancers)' --output text
```

2. **`cloudflared` 커넥션 먼저 종료**

```sh
kubectl --context winc-h-app -n argocd patch application cloudflared --type=merge -p '{"spec":{"syncPolicy":{"automated":null}}}'
kubectl --context winc-h-app -n cloudflared scale deployment/cloudflared --replicas=0
kubectl --context winc-h-app -n cloudflared wait --for=delete pod -l app.kubernetes.io/name=cloudflared --timeout=60s
```

3. **Terraform Destroy 계획 확인 후 적용**

```sh
export AWS_PROFILE=h-app
export TF_VAR_argocd_oidc="$(terraform -chdir=terraform/terraform-authentik output -json argocd_oidc)"
export TF_VAR_argocd_oidc_client_secret="$(terraform -chdir=terraform/terraform-authentik output -raw argocd_client_secret)"

plan_file=$(mktemp)
terraform -chdir=terraform plan -destroy -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

*(참고: `cloudflared` 종료 직후 Cloudflare 엣지 커넥션 해제가 지연되어 `cloudflare_zero_trust_tunnel_cloudflared.this`만 남고 실패했다면, 1~2분 뒤 ACM 조회를 끄고 `TF_VAR_enable_shared_alb_ingress_class=false`로 `plan -destroy` → `apply`를 한 번 더 실행해 마무리하세요.)*

## 환경 변수

`.env.example` 및 Terraform 실행 시 사용하는 주요 환경 변수입니다.

| 이름 | 설명 | 기본값 | 필수 여부 | 비고 |
| --- | --- | --- | --- | --- |
| `AWS_PROFILE` | AWS CLI 및 Terraform에서 사용할 AWS 프로파일 | | 예 | 예: `h-app` |
| `TAILSCALE_AUTHKEY` | Bastion용 Tailscale 인증 키 | | SSM 저장 시 | `scripts/push_tailscale_to_ssm.sh`에서 사용 |
| `TF_VAR_cloudflare_api_token` | ACM DNS 검증 레코드 생성용 Cloudflare API 토큰 | | 예 | |
| `TF_VAR_cloudflare_zone_id` | Cloudflare DNS Zone ID | | 예 | |
| `TF_VAR_domain_name` | ACM 인증서 기본 도메인 | | 예 | |
| `TF_VAR_subject_alternative_names` | ACM 인증서 SAN 목록 | `[]` | 아니요 | 예: `'["*.domain.com"]'` |
| `TF_VAR_enable_argocd` | EKS에 Argo CD 설치 여부 | `false` | 아니요 | `true` / `false` |
| `TF_VAR_argocd_public_ingress` | Argo CD 공개 ALB Ingress 활성화 여부 | `false` | 아니요 | `true` / `false` |
| `TF_VAR_enable_external_secrets` | EKS에 External Secrets 시크릿 구성 여부 | `false` | 아니요 | `true` / `false` |
| `TF_VAR_enable_external_dns` | EKS에 ExternalDNS Cloudflare 시크릿 구성 여부 | `false` | 아니요 | `true` / `false` |
| `TF_VAR_external_dns_secret_revision` | ExternalDNS Cloudflare 시크릿 교체 시 올리는 쓰기 전용 리비전 | `1` | 아니요 | 양의 정수 |
| `TF_VAR_enable_cloudflare_tunnel` | Cloudflare Tunnel·DNS·토큰 시크릿 구성 여부 | `false` | 아니요 | `true` / `false` |
| `TF_VAR_cloudflare_tunnel_wildcard_ingress` | `*.<domain_name>` 와일드카드 트래픽을 내부 Traefik으로 전달할지 여부 | `true` | 아니요 | `true` / `false` |
| `TF_VAR_cloudflare_tunnel_expose_argocd` | Argo CD를 ALB 대신 Cloudflare Tunnel로 노출할지 여부 | `false` | 아니요 | `argocd_public_ingress`와 상호 배타 |
| `TF_VAR_cloudflare_tunnel_ingress_rules` | Cloudflare Tunnel에 직접 연결할 호스트명-서비스 라우팅 규칙 | `[]` | 아니요 | JSON 객체 배열 |
| `TF_VAR_enable_shared_alb_ingress_class` | 선택적 공유 AWS ALB용 공용 `IngressClass`(`eks-auto-alb`) 등록 여부 | `false` | 아니요 | Ingress 0개 시 ALB 미생성 |
| `TF_VAR_ghcr_github_app_id` | GHCR Pull용 GitHub App ID | | GHCR 자동 구성 시 | 숫자 형식 |
| `TF_VAR_ghcr_github_app_install_id` | GHCR Pull용 GitHub App Installation ID | | GHCR 자동 구성 시 | 숫자 형식 |
| `TF_VAR_ghcr_github_app_private_key_path` | GHCR Pull용 GitHub App Private Key(`.pem`) 파일 경로 | | GHCR 자동 구성 시 | `~/` 경로 지원 |
| `TF_VAR_ghcr_github_app_key_revision` | GHCR Private Key 교체 시 올리는 쓰기 전용 리비전 | `1` | 아니요 | 양의 정수 |
| `AUTHENTIK_URL` | Authentik 기본 URL | | `terraform-authentik` 사용 시 | 예: `https://authentik.example.com` |
| `AUTHENTIK_TOKEN` | Authentik API 토큰 | | `terraform-authentik` 사용 시 | |
| `TF_VAR_argocd_admin_usernames` | Argo CD 관리자 권한을 부여할 Authentik 사용자 목록 | | `terraform-authentik` 사용 시 | 1명 이상 필요 |
| `TF_VAR_argocd_viewer_usernames` | Argo CD 읽기 전용 권한을 부여할 Authentik 사용자 목록 | `[]` | 아니요 | |
| `TF_VAR_argocd_url` | Authentik OIDC 콜백 등록용 Argo CD 기본 URL | | `terraform-authentik` 사용 시 | 예: `https://argocd.example.com` |
| `TF_VAR_aws_iam_identity_center_acs_url` | AWS IAM Identity Center SAML ACS URL | | `terraform-authentik` 사용 시 | |
| `TF_VAR_aws_iam_identity_center_audience` | AWS IAM Identity Center SAML Audience URL | | `terraform-authentik` 사용 시 | |
| `TF_VAR_aws_iam_identity_center_usernames` | AWS IAM Identity Center 접근 권한을 부여할 사용자 목록 | | `terraform-authentik` 사용 시 | 1명 이상 필요 |
| `TF_VAR_dsm_url` | Synology DSM 기본 URL | | `terraform-authentik` 사용 시 | 예: `https://dsm.example.com` |
| `TF_VAR_dsm_slug` | Synology DSM Authentik 슬러그 및 OAuth 클라이언트 ID | `dsm` | 아니요 | |
| `TF_VAR_dsm_usernames` | Synology DSM 접근 권한을 부여할 사용자 목록 | | `terraform-authentik` 사용 시 | 1명 이상 필요 |
