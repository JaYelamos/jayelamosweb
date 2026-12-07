provider "aws" {
  region = var.aws_region

  default_tags {
    tags = local.common_tags
  }
}

module "web" {
  source = "./modules/web"

  app_name                     = var.app_name
  repository_url               = var.repository_url
  branch_name                  = var.branch_name
  branch_stage                 = local.selected_env_config.branch_stage
  domain_name                  = var.domain_name
  wait_for_domain_verification = var.wait_for_domain_verification
  custom_certificate_arn       = var.custom_certificate_arn
  hugo_version                 = var.hugo_version
  dart_sass_version            = var.dart_sass_version
  hugo_sha256                  = var.hugo_sha256
  dart_sass_sha256             = var.dart_sass_sha256
  github_access_token          = var.github_access_token
  github_token_secret_arn      = var.github_token_secret_arn
  kms_key_arn                  = var.kms_key_arn
  log_retention_days           = local.selected_env_config.log_retention_days
  enable_auto_build            = local.selected_env_config.enable_auto_build
  tags                         = local.common_tags
}

# Control presupuestario gratuito (coste $0/mes). Solo se aprovisiona al habilitar enable_cost_budget
# junto con correos proporcionados en local o vía TF_VAR_budget_notification_emails.
resource "aws_budgets_budget" "monthly_cost" {
  count = var.enable_cost_budget && nonsensitive(length(var.budget_notification_emails)) > 0 ? 1 : 0

  name         = "${var.project_name}-${var.environment}-monthly-budget"
  budget_type  = "COST"
  limit_amount = var.monthly_budget_limit_usd
  limit_unit   = "USD"
  time_unit    = "MONTHLY"

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 80
    threshold_type             = "PERCENTAGE"
    notification_type          = "ACTUAL"
    subscriber_email_addresses = var.budget_notification_emails
  }

  notification {
    comparison_operator        = "GREATER_THAN"
    threshold                  = 100
    threshold_type             = "PERCENTAGE"
    notification_type          = "FORECASTED"
    subscriber_email_addresses = var.budget_notification_emails
  }

  tags = local.common_tags
}

# Federación OIDC opcional y gratuita ($0/mes) para pipelines CI/CD en GitHub Actions sin secretos estáticos.
resource "aws_iam_openid_connect_provider" "github_actions" {
  count = var.enable_github_oidc ? 1 : 0

  url            = "https://token.actions.githubusercontent.com"
  client_id_list = ["sts.amazonaws.com"]

  tags = local.common_tags
}

data "aws_iam_policy_document" "github_oidc_assume_role" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    sid     = "AllowGitHubActionsOIDCAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRoleWithWebIdentity"]

    principals {
      type        = "Federated"
      identifiers = [aws_iam_openid_connect_provider.github_actions[0].arn]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:aud"
      values   = ["sts.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "token.actions.githubusercontent.com:sub"
      values   = [local.github_oidc_subject]
    }
  }
}

resource "aws_iam_role" "github_actions_ci" {
  count = var.enable_github_oidc ? 1 : 0

  name               = "${var.project_name}-${var.environment}-github-oidc-role"
  description        = "Rol IAM efímero federado por OIDC para despliegues de GitHub Actions sobre ${var.app_name}."
  assume_role_policy = data.aws_iam_policy_document.github_oidc_assume_role[0].json

  tags = local.common_tags
}

data "aws_iam_policy_document" "github_oidc_permissions" {
  count = var.enable_github_oidc ? 1 : 0

  statement {
    sid    = "AllowScopedAmplifyDeploymentActions"
    effect = "Allow"

    actions = [
      "amplify:GetApp",
      "amplify:GetBranch",
      "amplify:GetJob",
      "amplify:ListJobs",
      "amplify:StartJob",
    ]

    resources = [
      module.web.amplify_app_arn,
      "${module.web.amplify_app_arn}/branches/${var.branch_name}",
      "${module.web.amplify_app_arn}/branches/${var.branch_name}/jobs/*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["true"]
    }
  }
}

resource "aws_iam_role_policy" "github_actions_amplify" {
  count = var.enable_github_oidc ? 1 : 0

  name   = "${var.project_name}-${var.environment}-github-oidc-amplify"
  role   = aws_iam_role.github_actions_ci[0].id
  policy = data.aws_iam_policy_document.github_oidc_permissions[0].json
}

# Validación Zero Trust (H-01): evita configurar simultáneamente dos fuentes de token GitHub.
check "github_token_single_source" {
  assert {
    condition     = !(nonsensitive(var.github_access_token != null) && var.github_token_secret_arn != null)
    error_message = "Configura como máximo una fuente de token GitHub (github_access_token o github_token_secret_arn, preferiblemente ambos en null para usar AWS Amplify GitHub App)."
  }
}

# Control FinOps (H-09): alerta cuando enable_cost_budget está activo sin destinatarios de correo.
check "cost_budget_requires_emails" {
  assert {
    condition     = !(var.enable_cost_budget && nonsensitive(length(var.budget_notification_emails)) == 0)
    error_message = "enable_cost_budget = true requiere al menos una dirección en budget_notification_emails (p. ej. vía TF_VAR_budget_notification_emails) para aprovisionar aws_budgets_budget."
  }
}
