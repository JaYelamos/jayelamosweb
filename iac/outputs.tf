output "amplify_app_id" {
  description = "Identificador único de la aplicación AWS Amplify."
  value       = module.web.amplify_app_id
}

output "amplify_app_arn" {
  description = "ARN completo de la aplicación AWS Amplify."
  value       = module.web.amplify_app_arn
}

output "amplify_default_domain" {
  description = "Dominio por defecto asignado por AWS Amplify."
  value       = module.web.amplify_default_domain
}

output "production_branch_url" {
  description = "URL HTTPS pública de la rama desplegada en AWS Amplify."
  value       = module.web.production_branch_url
}

output "custom_domain_certificate_verification_dns_record" {
  description = "Registro DNS CNAME para verificar la titularidad del dominio y emitir el certificado TLS gestionado."
  value       = module.web.custom_domain_certificate_verification_dns_record
}

output "amplify_service_role_arn" {
  description = "ARN del rol IAM de mínimo privilegio asignado a AWS Amplify."
  value       = module.web.amplify_service_role_arn
}

output "cloudwatch_log_group_name" {
  description = "Nombre del grupo de logs en Amazon CloudWatch con retención acotada para AWS Amplify."
  value       = module.web.cloudwatch_log_group_name
}

output "github_oidc_role_arn" {
  description = "ARN del rol IAM para GitHub Actions vía OIDC cuando enable_github_oidc = true."
  value       = var.enable_github_oidc ? aws_iam_role.github_actions_ci[0].arn : null
}
