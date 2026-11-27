# Control de versiones para mantener compatibilidad con el estado local actual.
# Para migrar a estado remoto cifrado en S3 con bloqueo nativo, revisa iac/backend.tf.example.
terraform {
  required_version = ">= 1.8.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.81"
    }
  }
}
