# Authentik 애플리케이션 설정

이 Terraform 루트는 기존 Authentik 인스턴스에 아래 애플리케이션과 접근 권한을 구성합니다.

- **Argo CD (OIDC)**: 클라이언트 시크릿을 사용하는 OAuth2 클라이언트와 접근 그룹(`argocd-admins`, `argocd-viewers`)
- **AWS IAM IdentityCenter (SAML)**: AWS IAM Identity Center용 SAML 2.0 Provider, 애플리케이션, 사용자 접근 바인딩
- **Synology DSM (OIDC)**: Synology DSM용 OAuth2/OIDC Provider(`sub_mode = "user_username"`), 애플리케이션, 사용자 접근 바인딩

## Authentik 애플리케이션 생성

Terraform 1.11 이상과 `goauthentik/authentik` 2026.8.0에 호환되는 Authentik 인스턴스를 사용합니다. `AUTHENTIK_URL`에는 Authentik 기본 URL을 지정하고, `AUTHENTIK_TOKEN`은 로컬 환경 변수로 전달합니다. 토큰에는 사용자, 플로우, 스코프/SAML 프로퍼티 매핑, 서명 인증서 ID를 읽을 권한과 애플리케이션, OAuth2/SAML Provider, 그룹, 바인딩을 관리할 권한이 필요합니다.

Argo CD와 DSM의 기본 URL(`TF_VAR_argocd_url`, `TF_VAR_dsm_url`), AWS IAM Identity Center의 ACS URL과 Audience(Issuer URL)는 환경 변수로 전달합니다.

```sh
export AWS_PROFILE=h-app
export AUTHENTIK_URL=https://authentik.example.com
export TF_VAR_argocd_url='https://argocd.example.com'
export TF_VAR_argocd_admin_usernames='["existing-admin"]'
export TF_VAR_argocd_viewer_usernames='["existing-viewer"]'
export TF_VAR_aws_iam_identity_center_acs_url='https://ap-northeast-2.signin.aws/platform/saml/acs/...'
export TF_VAR_aws_iam_identity_center_audience='https://ap-northeast-2.signin.aws.amazon.com/platform/saml/d-...'
export TF_VAR_aws_iam_identity_center_usernames='["existing-user"]'
export TF_VAR_dsm_url='https://dsm.example.com'
export TF_VAR_dsm_usernames='["existing-user"]'
terraform -chdir=terraform/terraform-authentik init -backend-config=../backend.hcl

plan_file=$(mktemp)
terraform -chdir=terraform/terraform-authentik plan -out="$plan_file"
terraform -chdir=terraform/terraform-authentik apply "$plan_file"
rm "$plan_file"
```

읽기 전용 사용자 목록은 생략할 수 있습니다. 기본 앱이나 그룹 이름을 이미 쓰고 있다면 `TF_VAR_argocd_slug`, `TF_VAR_aws_iam_identity_center_slug`, `TF_VAR_dsm_slug`를 다른 값으로 지정하거나 기존 수동 리소스를 정리한 뒤 적용하세요. 이 루트는 `terraform/backend.hcl`의 S3 버킷(`winc/authentik/terraform.tfstate`, SSE-S3 암호화 + S3 네이티브 락)을 사용하므로 `AWS_PROFILE` 세션이 필요합니다. OAuth 클라이언트 시크릿이 state에 저장되므로 S3 버킷 접근 권한과 임시 plan 파일 관리에 유의하세요. 서명 인증서는 메타데이터만 조회합니다.

적용 후 AWS IAM Identity Center와 Synology DSM에 새 설정을 반영할 때는 아래 출력값을 사용할 수 있습니다.

```sh
# AWS IAM Identity Center에 업로드할 SAML IdP 메타데이터 XML 저장
terraform -chdir=terraform/terraform-authentik output -raw aws_iam_identity_center_saml_metadata > aws-idp-metadata.xml

# Synology DSM OIDC 설정값 및 클라이언트 시크릿 확인
terraform -chdir=terraform/terraform-authentik output -json dsm_oidc
terraform -chdir=terraform/terraform-authentik output -raw dsm_client_secret
```

## EKS의 Argo CD에 연결

EKS 클러스터가 활성화되면 Authentik Terraform 출력값을 EKS Terraform을 실행할 셸의 환경 변수로 가져옵니다. `plan`과 `apply`를 실행할 때 모두 해당 변수가 설정돼 있어야 합니다. Argo CD는 Authentik OIDC issuer에 HTTPS로 접속할 수 있어야 합니다.

```sh
export AWS_PROFILE=h-app
export TF_VAR_enable_argocd=true
export TF_VAR_argocd_public_ingress=true
TF_VAR_argocd_oidc=$(terraform -chdir=terraform/terraform-authentik output -json argocd_oidc)
TF_VAR_argocd_oidc_client_secret=$(terraform -chdir=terraform/terraform-authentik output -raw argocd_client_secret)
export TF_VAR_argocd_oidc TF_VAR_argocd_oidc_client_secret

plan_file=$(mktemp)
terraform -chdir=terraform plan -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

포트 포워딩으로 테스트할 때는 `TF_VAR_argocd_public_ingress=false`로 설정하세요. 다른 공개 도메인을 쓰면 `TF_VAR_argocd_hostname`을 `TF_VAR_argocd_url`에 사용한 호스트 이름과 맞추세요. ACM과 DNS 설정은 [EKS Argo CD 설치 안내](../../README.md#eks에-argo-cd-설치)를 참고하세요.

Argo CD는 Authentik 그룹을 `role:admin`과 `role:readonly`에 매핑합니다. 클라이언트 시크릿은 Terraform이 Kubernetes Secret에 직접 기록합니다. 초기 설정 중에는 Argo CD의 로컬 관리자 계정을 쓸 수 있습니다. Authentik 로그인을 확인한 뒤 `TF_VAR_argocd_oidc` JSON에서 `disable_local_admin`을 `true`로 설정하면 로컬 관리자 계정을 비활성화할 수 있습니다. 클라이언트 시크릿을 교체할 때는 같은 JSON의 `secret_revision`을 기본값 `1`에서 올려 Terraform이 Kubernetes Secret을 갱신하도록 하세요.
