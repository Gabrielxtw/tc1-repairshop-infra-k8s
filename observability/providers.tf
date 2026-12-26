terraform {
  # 1.11+ is required for S3 native state locking (use_lockfile).
  required_version = "~> 1.11"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.69"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "~> 3.0"
    }
    datadog = {
      source  = "DataDog/datadog"
      version = "~> 3.60"
    }
  }

  # Same bucket as cluster/, with its own key. The bucket name includes the AWS account ID,
  # so it is passed at init time:
  #   terraform init -backend-config="bucket=tc1-repairshop-tfstate-<account-id>"
  backend "s3" {
    key          = "tc1-repairshop/observability.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}

provider "aws" {
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "tc1-repairshop"
      ManagedBy = "terraform"
    }
  }
}

data "aws_caller_identity" "current" {}

# The cluster created by cluster/, which must be applied first.
data "terraform_remote_state" "cluster" {
  backend = "s3"

  config = {
    bucket = "tc1-repairshop-tfstate-${data.aws_caller_identity.current.account_id}"
    key    = "tc1-repairshop/k8s.tfstate"
    region = var.aws_region
  }
}

data "aws_eks_cluster" "this" {
  name = data.terraform_remote_state.cluster.outputs.cluster_name
}

# Short-lived token from the AWS CLI, so no kubeconfig is needed (locally or in CI).
provider "helm" {
  kubernetes = {
    host                   = data.aws_eks_cluster.this.endpoint
    cluster_ca_certificate = base64decode(data.aws_eks_cluster.this.certificate_authority[0].data)
    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", data.aws_eks_cluster.this.name, "--region", var.aws_region]
    }
  }
}

provider "datadog" {
  api_key = var.datadog_api_key
  app_key = var.datadog_app_key
  api_url = "https://api.${var.datadog_site}/"
}
