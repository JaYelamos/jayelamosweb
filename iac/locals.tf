locals {
  common_tags = {
    Project      = var.project_name
    Environment  = var.environment
    Owner        = var.owner
    CostCenter   = var.cost_center
    ManagedBy    = "Terraform"
    WorkloadTier = var.workload_tier
  }

  environment_config = {
    dev = {
      branch_stage       = "DEVELOPMENT"
      log_retention_days = 7
      enable_auto_build  = true
    }
    staging = {
      branch_stage       = "BETA"
      log_retention_days = 14
      enable_auto_build  = true
    }
    prod = {
      branch_stage       = "PRODUCTION"
      log_retention_days = 14
      enable_auto_build  = true
    }
  }

  selected_env_config = local.environment_config[var.environment]

  github_repository_path = trimsuffix(trimsuffix(trimprefix(var.repository_url, "https://github.com/"), "/"), ".git")
  github_oidc_subject    = "repo:${local.github_repository_path}:ref:refs/heads/${var.branch_name}"
}
