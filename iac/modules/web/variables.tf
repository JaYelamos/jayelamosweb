variable "app_name" {
  description = "Nombre de la aplicación en AWS Amplify Hosting."
  type        = string
  default     = "jayelamosweb"

  validation {
    condition     = length(var.app_name) >= 1 && length(var.app_name) <= 255 && can(regex("^[a-zA-Z0-9._-]+$", var.app_name))
    error_message = "app_name debe tener entre 1 y 255 caracteres alfanuméricos o '.', '_' y '-'."
  }
}

variable "repository_url" {
  description = "URL HTTPS del repositorio Git conectado a AWS Amplify."
  type        = string
  default     = "https://github.com/JaYelamos/jayelamosweb"

  validation {
    condition     = can(regex("^https://github\\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(\\.git)?/?$", var.repository_url))
    error_message = "repository_url debe ser una URL HTTPS válida de GitHub."
  }
}

variable "branch_name" {
  description = "Nombre de la rama Git asociada al despliegue en AWS Amplify."
  type        = string
  default     = "main"

  validation {
    condition     = length(trimspace(var.branch_name)) > 0 && can(regex("^[A-Za-z0-9._/-]+$", var.branch_name))
    error_message = "branch_name debe ser un nombre de rama válido."
  }
}

variable "branch_stage" {
  description = "Etapa de ciclo de vida de la rama en AWS Amplify (PRODUCTION, BETA, DEVELOPMENT, EXPERIMENTAL o PULL_REQUEST)."
  type        = string
  default     = "PRODUCTION"

  validation {
    condition     = contains(["PRODUCTION", "BETA", "DEVELOPMENT", "EXPERIMENTAL", "PULL_REQUEST"], var.branch_stage)
    error_message = "branch_stage debe ser PRODUCTION, BETA, DEVELOPMENT, EXPERIMENTAL o PULL_REQUEST."
  }
}

variable "domain_name" {
  description = "Dominio personalizado gestionado con certificado TLS automático de AWS Amplify."
  type        = string
  default     = "jayelamos.com"

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}$", var.domain_name))
    error_message = "domain_name debe ser un dominio FQDN válido en minúsculas."
  }
}

variable "wait_for_domain_verification" {
  description = "Indica si Terraform espera a la verificación DNS del dominio antes de finalizar."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.wait_for_domain_verification)
    error_message = "wait_for_domain_verification debe ser true o false."
  }
}

variable "custom_certificate_arn" {
  description = "ARN opcional de certificado ACM en us-east-1 (null deja que AWS Amplify gestione el certificado AMPLIFY_MANAGED)."
  type        = string
  default     = null

  validation {
    condition     = var.custom_certificate_arn == null ? true : can(regex("^arn:aws[a-z-]*:acm:us-east-1:[0-9]{12}:certificate/[A-Za-z0-9-]+$", var.custom_certificate_arn))
    error_message = "custom_certificate_arn debe ser null o un ARN válido de AWS Certificate Manager (ACM) en us-east-1."
  }
}

variable "hugo_version" {
  description = "Versión semántica de Hugo Extended descargada y verificada en preBuild."
  type        = string
  default     = "0.139.3"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.hugo_version))
    error_message = "hugo_version debe cumplir el formato MAJOR.MINOR.PATCH."
  }
}

variable "dart_sass_version" {
  description = "Versión semántica de Dart Sass descargada en preBuild."
  type        = string
  default     = "1.81.0"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.dart_sass_version))
    error_message = "dart_sass_version debe cumplir el formato MAJOR.MINOR.PATCH."
  }
}

variable "hugo_sha256" {
  description = "Hash SHA-256 opcional para verificación estricta adicional del paquete Hugo Extended."
  type        = string
  default     = null

  validation {
    condition     = var.hugo_sha256 == null ? true : can(regex("^[a-f0-9]{64}$", var.hugo_sha256))
    error_message = "hugo_sha256 debe ser null o una cadena SHA-256 hexadecimal de 64 caracteres."
  }
}

variable "dart_sass_sha256" {
  description = "Hash SHA-256 opcional para verificación estricta del paquete Dart Sass."
  type        = string
  default     = null

  validation {
    condition     = var.dart_sass_sha256 == null ? true : can(regex("^[a-f0-9]{64}$", var.dart_sass_sha256))
    error_message = "dart_sass_sha256 debe ser null o una cadena SHA-256 hexadecimal de 64 caracteres."
  }
}

variable "github_access_token" {
  description = "Token de GitHub opcional heredado durante la transición hacia AWS Amplify GitHub App."
  type        = string
  default     = null
  sensitive   = true

  validation {
    condition     = var.github_access_token == null ? true : length(trimspace(var.github_access_token)) > 0
    error_message = "github_access_token debe ser null o una cadena no vacía."
  }
}

variable "github_token_secret_arn" {
  description = "ARN opcional de AWS Secrets Manager que contiene el token de GitHub."
  type        = string
  default     = null

  validation {
    condition     = var.github_token_secret_arn == null ? true : can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:[A-Za-z0-9/_+=.@-]+$", var.github_token_secret_arn))
    error_message = "github_token_secret_arn debe ser null o un ARN válido de AWS Secrets Manager."
  }
}

variable "kms_key_arn" {
  description = "ARN opcional de clave KMS CMK (:key/...) para cifrar el grupo de logs de CloudWatch."
  type        = string
  default     = null

  validation {
    condition     = var.kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.kms_key_arn))
    error_message = "kms_key_arn debe ser null o un ARN de clave KMS válido con formato :key/<key-id> (CloudWatch Logs no acepta ARNs :alias/)."
  }
}

variable "log_retention_days" {
  description = "Días de retención en Amazon CloudWatch Logs para los registros de AWS Amplify."
  type        = number
  default     = 14

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days debe ser un periodo válido aceptado por Amazon CloudWatch Logs."
  }
}

variable "enable_auto_build" {
  description = "Habilita compilaciones automáticas al publicar commits en la rama configurada."
  type        = bool
  default     = true

  validation {
    condition     = contains([true, false], var.enable_auto_build)
    error_message = "enable_auto_build debe ser true o false."
  }
}

variable "tags" {
  description = "Mapa de etiquetas FinOps y gobernanza aplicadas a los recursos etiquetables del módulo."
  type        = map(string)
  default     = {}

  validation {
    condition     = alltrue([for k, v in var.tags : length(trimspace(k)) > 0 && length(trimspace(v)) > 0])
    error_message = "Todas las claves y valores en tags deben ser cadenas no vacías."
  }
}
