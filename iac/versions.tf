# Control de versiones alineado con OpenTofu >= 1.10.0 (bloqueo nativo S3 `use_lockfile` y cifrado de estado `encryption`).
# Para migrar a estado remoto cifrado en S3 con bloqueo nativo, revisa iac/backend.tf.example.
# Para cifrar el estado local sin costes adicionales ($0/mes), revisa iac/encryption.tf.example.
terraform {
  required_version = ">= 1.10.0, < 2.0.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.81"
    }
  }
}
