data "aws_caller_identity" "current" {}

data "aws_partition" "current" {}

data "aws_region" "current" {}

# Grupo de logs acotado en retención (14 días por defecto, dentro de capa gratuita) y cifrado opcional KMS CMK.
resource "aws_cloudwatch_log_group" "amplify" {
  name              = "/aws/amplify/${var.app_name}"
  retention_in_days = var.log_retention_days
  kms_key_id        = var.kms_key_arn

  tags = var.tags
}

data "aws_iam_policy_document" "amplify_assume_role" {
  statement {
    sid     = "AllowAmplifyServiceAssumeRole"
    effect  = "Allow"
    actions = ["sts:AssumeRole"]

    principals {
      type        = "Service"
      identifiers = ["amplify.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "aws:SourceAccount"
      values   = [data.aws_caller_identity.current.account_id]
    }
  }
}

resource "aws_iam_role" "amplify_service" {
  name               = "${var.app_name}-amplify-service-role"
  description        = "Rol de servicio dedicado con mínimo privilegio para AWS Amplify (${var.app_name})."
  assume_role_policy = data.aws_iam_policy_document.amplify_assume_role.json

  tags = var.tags
}

data "aws_iam_policy_document" "amplify_permissions" {
  statement {
    sid     = "AllowAmplifyCreateScopedLogGroup"
    effect  = "Allow"
    actions = ["logs:CreateLogGroup"]

    resources = [
      "arn:${data.aws_partition.current.partition}:logs:${data.aws_region.current.name}:${data.aws_caller_identity.current.account_id}:log-group:/aws/amplify/${var.app_name}*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["true"]
    }
  }

  statement {
    sid    = "AllowAmplifyWriteScopedCloudWatchLogs"
    effect = "Allow"

    actions = [
      "logs:CreateLogStream",
      "logs:PutLogEvents",
      "logs:DescribeLogStreams",
    ]

    resources = [
      aws_cloudwatch_log_group.amplify.arn,
      "${aws_cloudwatch_log_group.amplify.arn}:*",
    ]

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["true"]
    }
  }

  dynamic "statement" {
    for_each = var.github_token_secret_arn != null ? [var.github_token_secret_arn] : []

    content {
      sid       = "AllowReadGitHubTokenFromSecretsManager"
      effect    = "Allow"
      actions   = ["secretsmanager:GetSecretValue"]
      resources = [statement.value]

      condition {
        test     = "Bool"
        variable = "aws:SecureTransport"
        values   = ["true"]
      }
    }
  }
}

resource "aws_iam_role_policy" "amplify_least_privilege" {
  name   = "${var.app_name}-amplify-least-privilege"
  role   = aws_iam_role.amplify_service.id
  policy = data.aws_iam_policy_document.amplify_permissions.json
}
