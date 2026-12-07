output "amplify_app_id" {
  description = "Identificador único de la aplicación AWS Amplify."
  value       = aws_amplify_app.amplifyapp.id
}

output "amplify_app_arn" {
  description = "ARN completo de la aplicación AWS Amplify."
  value       = aws_amplify_app.amplifyapp.arn
}

output "amplify_default_domain" {
  description = "Dominio por defecto asignado por AWS Amplify."
  value       = aws_amplify_app.amplifyapp.default_domain
}

output "production_branch_url" {
  description = "URL HTTPS de la rama principal desplegada en AWS Amplify."
  value       = "https://${aws_amplify_branch.main.branch_name}.${aws_amplify_app.amplifyapp.default_domain}"
}

output "custom_domain_certificate_verification_dns_record" {
  description = "Registro DNS CNAME para verificar la titularidad del dominio y el certificado TLS."
  value       = aws_amplify_domain_association.custom_domain.certificate_verification_dns_record
}

output "amplify_service_role_arn" {
  description = "ARN del rol IAM de servicio asignado a AWS Amplify."
  value       = aws_iam_role.amplify_service.arn
}

output "cloudwatch_log_group_name" {
  description = "Nombre del grupo de logs en Amazon CloudWatch para AWS Amplify."
  value       = aws_cloudwatch_log_group.amplify.name
}
