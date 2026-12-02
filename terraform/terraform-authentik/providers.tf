terraform {
  required_version = ">= 1.11.0"

  backend "s3" {
    key          = "winc/authentik/terraform.tfstate"
    region       = "ap-northeast-2"
    encrypt      = true
    use_lockfile = true
  }

  required_providers {
    authentik = {
      source  = "goauthentik/authentik"
      version = "2026.8.0"
    }
  }
}

provider "authentik" {}
