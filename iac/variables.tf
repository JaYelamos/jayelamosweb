variable "aws_region" {
  description = "Región de AWS donde se despliega AWS Amplify y la observabilidad asociada."
  type        = string
  default     = "eu-west-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-[a-z]+)+-[0-9]+$", var.aws_region))
    error_message = "aws_region debe tener un formato de región AWS válido (ejemplo: eu-west-1)."
  }
}

variable "environment" {
  description = "Entorno de despliegue utilizado para parametrización y etiquetado FinOps."
  type        = string
  default     = "prod"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "environment debe ser uno de los valores permitidos: dev, staging o prod."
  }
}

variable "project_name" {
  description = "Nombre del proyecto utilizado en el etiquetado FinOps y recursos auxiliares."
  type        = string
  default     = "jayelamosweb"

  validation {
    condition     = length(trimspace(var.project_name)) > 0 && can(regex("^[a-zA-Z0-9._-]+$", var.project_name))
    error_message = "project_name debe ser una cadena no vacía con caracteres alfanuméricos, puntos, guiones o guiones bajos."
  }
}

variable "owner" {
  description = "Responsable o propietario técnico del proyecto para atribución FinOps."
  type        = string
  default     = "JaYelamos"

  validation {
    condition     = length(trimspace(var.owner)) > 0
    error_message = "owner debe indicar un propietario no vacío."
  }
}

variable "cost_center" {
  description = "Centro de coste para imputación financiera de los recursos AWS."
  type        = string
  default     = "personal-web"

  validation {
    condition     = length(trimspace(var.cost_center)) > 0
    error_message = "cost_center debe indicar un centro de coste no vacío."
  }
}

variable "workload_tier" {
  description = "Clasificación operativa de la carga de trabajo para gobernanza FinOps."
  type        = string
  default     = "lightweight-static-web"

  validation {
    condition     = length(trimspace(var.workload_tier)) >= 3 && can(regex("^[a-z0-9-]+$", var.workload_tier))
    error_message = "workload_tier debe usar minúsculas y guiones con una longitud mínima de 3 caracteres."
  }
}

variable "app_name" {
  description = "Nombre de la aplicación en AWS Amplify Hosting."
  type        = string
  default     = "jayelamosweb"

  validation {
    condition     = length(var.app_name) >= 1 && length(var.app_name) <= 255 && can(regex("^[a-zA-Z0-9._-]+$", var.app_name))
    error_message = "app_name debe tener entre 1 y 255 caracteres válidos (letras, números, '.', '_' o '-')."
  }
}

variable "repository_url" {
  description = "URL HTTPS del repositorio público de GitHub conectado a AWS Amplify."
  type        = string
  default     = "https://github.com/JaYelamos/jayelamosweb"

  validation {
    condition     = can(regex("^https://github\\.com/[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(\\.git)?/?$", var.repository_url))
    error_message = "repository_url debe ser una URL HTTPS válida de un repositorio en github.com."
  }
}

variable "branch_name" {
  description = "Rama principal de Git publicada mediante AWS Amplify."
  type        = string
  default     = "main"

  validation {
    condition     = length(trimspace(var.branch_name)) > 0 && can(regex("^[A-Za-z0-9._/-]+$", var.branch_name))
    error_message = "branch_name debe ser un nombre de rama Git válido y no vacío."
  }
}

variable "domain_name" {
  description = "Dominio personalizado asociado a la aplicación AWS Amplify."
  type        = string
  default     = "jayelamos.com"

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}$", var.domain_name))
    error_message = "domain_name debe ser un nombre de dominio FQDN válido en minúsculas (ejemplo: jayelamos.com)."
  }
}

variable "wait_for_domain_verification" {
  description = "Indica si Terraform debe esperar a que finalice la verificación DNS del dominio personalizado."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.wait_for_domain_verification)
    error_message = "wait_for_domain_verification debe ser explícitamente true o false."
  }
}

variable "custom_certificate_arn" {
  description = "ARN opcional de certificado ACM en us-east-1 para usar certificado propio en lugar de AMPLIFY_MANAGED (null usa AMPLIFY_MANAGED por defecto)."
  type        = string
  default     = null

  validation {
    condition     = var.custom_certificate_arn == null ? true : can(regex("^arn:aws[a-z-]*:acm:us-east-1:[0-9]{12}:certificate/[A-Za-z0-9-]+$", var.custom_certificate_arn))
    error_message = "custom_certificate_arn debe ser null o un ARN válido de AWS Certificate Manager (ACM) en us-east-1."
  }
}

variable "hugo_version" {
  description = "Versión semántica de Hugo Extended utilizada durante la compilación en AWS Amplify."
  type        = string
  default     = "0.139.3"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.hugo_version))
    error_message = "hugo_version debe respetar el formato semántico MAJOR.MINOR.PATCH (ejemplo: 0.139.3)."
  }
}

variable "dart_sass_version" {
  description = "Versión semántica de Dart Sass utilizada por Hugo para compilar hojas de estilo."
  type        = string
  default     = "1.81.0"

  validation {
    condition     = can(regex("^[0-9]+\\.[0-9]+\\.[0-9]+$", var.dart_sass_version))
    error_message = "dart_sass_version debe respetar el formato semántico MAJOR.MINOR.PATCH (ejemplo: 1.81.0)."
  }
}

variable "hugo_sha256" {
  description = "Hash SHA-256 opcional de 64 caracteres hexadecimales para fijar adicionalmente el tarball de Hugo Extended."
  type        = string
  default     = null

  validation {
    condition     = var.hugo_sha256 == null ? true : can(regex("^[a-f0-9]{64}$", var.hugo_sha256))
    error_message = "hugo_sha256 debe ser null o un hash SHA-256 hexadecimal en minúsculas de 64 caracteres."
  }
}

variable "dart_sass_sha256" {
  description = "Hash SHA-256 opcional de 64 caracteres hexadecimales para validar el tarball de Dart Sass."
  type        = string
  default     = null

  validation {
    condition     = var.dart_sass_sha256 == null ? true : can(regex("^[a-f0-9]{64}$", var.dart_sass_sha256))
    error_message = "dart_sass_sha256 debe ser null o un hash SHA-256 hexadecimal en minúsculas de 64 caracteres."
  }
}

variable "github_access_token" {
  description = "Token de acceso de GitHub opcional (mantener null al usar AWS Amplify GitHub App o inyectar vía TF_VAR_github_access_token)."
  type        = string
  default     = null
  sensitive   = true

  validation {
    condition     = var.github_access_token == null ? true : length(trimspace(var.github_access_token)) > 0
    error_message = "github_access_token debe ser null o una cadena de token no vacía."
  }
}

variable "github_token_secret_arn" {
  description = "ARN opcional de AWS Secrets Manager que almacena el token de GitHub para evitar tokens en variables."
  type        = string
  default     = null

  validation {
    condition     = var.github_token_secret_arn == null ? true : can(regex("^arn:aws[a-z-]*:secretsmanager:[a-z0-9-]+:[0-9]{12}:secret:[A-Za-z0-9/_+=.@-]+$", var.github_token_secret_arn))
    error_message = "github_token_secret_arn debe ser null o un ARN válido de AWS Secrets Manager."
  }
}

variable "kms_key_arn" {
  description = "ARN opcional de clave KMS CMK (:key/...) para cifrar el grupo de logs de CloudWatch (null mantiene cifrado gestionado sin coste mensual adicional)."
  type        = string
  default     = null

  validation {
    condition     = var.kms_key_arn == null ? true : can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/[A-Za-z0-9-]+$", var.kms_key_arn))
    error_message = "kms_key_arn debe ser null o un ARN de clave KMS válido con formato :key/<key-id> (CloudWatch Logs no acepta ARNs :alias/)."
  }
}

variable "enable_github_oidc" {
  description = "Activa opcionalmente el proveedor OIDC de GitHub Actions y su rol IAM efímero sin costes fijos."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_github_oidc)
    error_message = "enable_github_oidc debe ser explícitamente true o false."
  }
}

variable "enable_cost_budget" {
  description = "Activa opcionalmente una alerta presupuestaria gratuita en AWS Budgets cuando se configuren correos destinatarios."
  type        = bool
  default     = false

  validation {
    condition     = contains([true, false], var.enable_cost_budget)
    error_message = "enable_cost_budget debe ser explícitamente true o false."
  }
}

variable "monthly_budget_limit_usd" {
  description = "Límite mensual en USD para las notificaciones proactivas de AWS Budgets."
  type        = string
  default     = "5.0"

  validation {
    condition     = can(regex("^[0-9]+(\\.[0-9]{1,2})?$", var.monthly_budget_limit_usd)) && tonumber(var.monthly_budget_limit_usd) > 0
    error_message = "monthly_budget_limit_usd debe ser un importe positivo con hasta dos decimales (ejemplo: \"5.0\")."
  }
}

variable "budget_notification_emails" {
  description = "Lista de correos electrónicos para alertas de AWS Budgets (mantener vacía en el repositorio público)."
  type        = list(string)
  default     = []
  sensitive   = true

  validation {
    condition     = alltrue([for email in var.budget_notification_emails : can(regex("^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$", email))])
    error_message = "Todos los elementos de budget_notification_emails deben ser direcciones de correo electrónico válidas."
  }
}
