# Argo CD용 Authentik 설정

이 Terraform 루트는 기존 Authentik 인스턴스에 Argo CD용 OIDC 애플리케이션을 구성합니다. 클라이언트 시크릿을 사용하는 OAuth2 클라이언트와 접근 그룹 두 개를 생성합니다. 기본 그룹은 `argocd-admins`와 `argocd-viewers`이며, 두 그룹 중 하나에 속하면 애플리케이션에 접근할 수 있습니다. Terraform은 기존 Authentik 사용자의 사용자 이름을 받아 그룹 멤버십을 관리합니다.

## Authentik 애플리케이션 생성

Terraform 1.11 이상과 `goauthentik/authentik` 2026.8.0에 호환되는 Authentik 인스턴스를 사용합니다. `AUTHENTIK_URL`에는 Authentik 기본 URL을 지정하고, `AUTHENTIK_TOKEN`은 로컬 환경 변수로 전달합니다. 토큰에는 사용자, 플로우, 스코프 매핑, 서명 인증서 ID를 읽을 권한과 애플리케이션, OAuth2 Provider, 그룹, 바인딩을 관리할 권한이 필요합니다.

Argo CD의 기본 URL은 `https://argocd.hinco.dev`입니다. 다른 주소를 쓰면 `TF_VAR_argocd_url`을 설정하세요. 포트 포워딩으로 테스트할 때는 `https://localhost:8080`을 사용합니다. Authentik에는 기본 URL 뒤에 `/auth/callback`을 붙인 주소가 콜백으로 등록됩니다.

```sh
export AUTHENTIK_URL=https://authentik.example.com
export TF_VAR_argocd_admin_usernames='["existing-admin"]'
export TF_VAR_argocd_viewer_usernames='["existing-viewer"]'
terraform -chdir=terraform-authentik init

plan_file=$(mktemp)
terraform -chdir=terraform-authentik plan -out="$plan_file"
terraform -chdir=terraform-authentik apply "$plan_file"
rm "$plan_file"
```

읽기 전용 사용자 목록은 생략할 수 있습니다. 기본 앱이나 그룹 이름을 이미 쓰고 있다면 `TF_VAR_argocd_slug`를 다른 값으로 지정하세요. 이 루트는 기본적으로 별도의 로컬 state를 사용합니다. OAuth 클라이언트 시크릿이 이 state에 저장되므로 state와 저장된 plan의 접근 권한을 제한하세요. 서명 인증서는 메타데이터만 조회합니다.

## EKS의 Argo CD에 연결

EKS 클러스터가 활성화되면 Authentik Terraform 출력값을 EKS Terraform을 실행할 셸의 환경 변수로 가져옵니다. `plan`과 `apply`를 실행할 때 모두 해당 변수가 설정돼 있어야 합니다. Argo CD는 Authentik OIDC issuer에 HTTPS로 접속할 수 있어야 합니다.

```sh
export AWS_PROFILE=h-app
export TF_VAR_enable_argocd=true
export TF_VAR_argocd_public_ingress=true
export TF_VAR_argocd_github_sso=false
TF_VAR_argocd_oidc=$(terraform -chdir=terraform-authentik output -json argocd_oidc)
TF_VAR_argocd_oidc_client_secret=$(terraform -chdir=terraform-authentik output -raw argocd_client_secret)
export TF_VAR_argocd_oidc TF_VAR_argocd_oidc_client_secret

plan_file=$(mktemp)
terraform -chdir=terraform plan -out="$plan_file"
terraform -chdir=terraform apply "$plan_file"
rm "$plan_file"
```

포트 포워딩으로 테스트할 때는 `TF_VAR_argocd_public_ingress=false`로 설정하세요. 다른 공개 도메인을 쓰면 `TF_VAR_argocd_hostname`을 `TF_VAR_argocd_url`에 사용한 호스트 이름과 맞추세요. ACM과 DNS 설정은 [EKS Argo CD 설치 안내](../README.md#install-argo-cd-on-eks)를 참고하세요.

Argo CD는 Authentik 그룹을 `role:admin`과 `role:readonly`에 매핑합니다. 클라이언트 시크릿은 Terraform이 Kubernetes Secret에 직접 기록합니다. 초기 설정 중에는 Argo CD의 로컬 관리자 계정을 쓸 수 있습니다. Authentik 로그인을 확인한 뒤 `TF_VAR_argocd_oidc` JSON에서 `disable_local_admin`을 `true`로 설정하면 로컬 관리자 계정을 비활성화할 수 있습니다. 클라이언트 시크릿을 교체할 때는 같은 JSON의 `secret_revision`을 기본값 `1`에서 올려 Terraform이 Kubernetes Secret을 갱신하도록 하세요.
