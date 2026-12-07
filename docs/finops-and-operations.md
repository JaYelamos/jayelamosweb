# Gobierno FinOps (~$0/mes), Etiquetado y Operación IaC

Este documento recoge las políticas de optimización económica (`cloud-resource-optimization`), etiquetado obligatorio, parametrización por entorno y guía operativa de `iac/`.

---

## 1. Estándar de Etiquetado FinOps (`iac/locals.tf`)

Todos los recursos AWS soportados reciben automáticamente las **6 etiquetas corporativas/personales** a través de `default_tags` en el proveedor `aws` y mediante el argumento `tags = local.common_tags` en módulos y recursos:

| Clave de Etiqueta | Variable / Origen | Valor por Defecto (`prod`) | Propósito |
| :--- | :--- | :--- | :--- |
| `Project` | `var.project_name` | `jayelamosweb` | Agrupación de costes por proyecto en Cost Explorer. |
| `Environment` | `var.environment` | `prod` | Segregación por ciclo de vida (`dev`, `staging`, `prod`). |
| `Owner` | `var.owner` | `JaYelamos` | Responsable técnico y operativo del recurso. |
| `CostCenter` | `var.cost_center` | `personal-web` | Imputación presupuestaria FinOps. |
| `ManagedBy` | Fijo en `locals.tf` | `Terraform` | Identificación de recursos gestionados por IaC frente a ClickOps. |
| `WorkloadTier` | `var.workload_tier` | `lightweight-static-web` | Clasificación arquitectónica de criticidad y perfil de consumo. |

---

## 2. Matriz de Configuración por Entorno (`local.environment_config`)

El comportamiento del submódulo `web` se ajusta automáticamente según `var.environment`:

| Entorno (`var.environment`) | `branch_stage` en Amplify | Retención CloudWatch (`log_retention_days`) | `enable_auto_build` |
| :--- | :--- | :--- | :--- |
| `dev` | `DEVELOPMENT` | `7` días | `true` |
| `staging` | `BETA` | `14` días | `true` |
| `prod` | `PRODUCTION` | `14` días | `true` |

---

## 3. Decisiones de Diseño para Coste Cercano a $0/mes

La arquitectura está deliberadamente ajustada para operar dentro de las capas gratuitas o de pago por uso mínimo de AWS:

1. **Certificado TLS gratuito (`AMPLIFY_MANAGED`)**: Configurado explícitamente en `certificate_settings` evitando costes de certificados privados; ACM público en `us-east-1` también es gratuito si se desea personalizar (`custom_certificate_arn`).
2. **Sin KMS CMK obligatoria (`kms_key_arn = null`)**: Ahorra ~$1,00 USD/mes + llamadas API usando el cifrado gestionado de AWS CloudWatch, dejando preparado el parámetro (`:key/<key-id>`) para entornos que exijan CMK.
3. **GitHub App frente a Secrets Manager (`github_token_secret_arn = null`)**: Ahorra $0,40 USD/mes fijos por secreto almacenado en Secrets Manager y elimina rotación manual de tokens.
4. **Sin CloudFront + WAF dedicado para sitio 100% estático**: Ahorra ~$15+/mes manteniendo protección AWS Shield Standard ($0/mes) y cabeceras HTTP estrictas (ver excepción documentada en `security-and-compliance.md`).
5. **Caché de binarios y artefactos Hugo en `build_spec`**: Evita descargar `Hugo` y `Dart Sass` en cada commit (revalidando integridad con `.verified_sha256`) y reutiliza `.hugo`, reduciendo los minutos facturables de compilación en AWS Amplify ($0,01 USD/min fuera de capa gratuita).
6. **Bloqueo de ramas efímeras y PR Previews**: `enable_auto_branch_creation = false` y `enable_pull_request_preview = false` evitan compilaciones accidentales en ramas secundarias.
7. **Retención corta de logs (7–14 días)**: Mantiene el almacenamiento de `/aws/amplify/jayelamosweb` muy por debajo de los 5 GB gratuitos de CloudWatch Logs.
8. **Cifrado nativo de estado local ($0/mes)**: `iac/encryption.tf.example` permite cifrar `terraform.tfstate` localmente con `PBKDF2` + `AES-GCM` en OpenTofu `>= 1.10.0` sin costes de almacenamiento remoto.

---

## 4. Control Presupuestario (`aws_budgets_budget.monthly_cost`)

Para prevenir cargos inesperados (por ejemplo, picos anómalos de transferencia CDN o builds en bucle), `iac/main.tf` incluye un presupuesto mensual activable sin coste adicional (los primeros presupuestos en AWS Budgets son gratuitos) junto con el bloque `check "cost_budget_requires_emails"` (que alerta si se habilita `enable_cost_budget = true` con `budget_notification_emails` vacío):

- **Activación**: `enable_cost_budget = true` + al menos un correo en `TF_VAR_budget_notification_emails`.
- **Importe por defecto**: `monthly_budget_limit_usd = "5.0"` USD/mes.
- **Alertas automáticas por email**:
  1. **80% del gasto real (`ACTUAL`)** superado.
  2. **100% del gasto previsto (`FORECASTED`)** superado.

---

## 5. Resumen de Interfaz IaC (`iac/`)

### Variables Principales de Configuración (`iac/terraform.tfvars.example`)
- **Identidad y Región**: `aws_region` (`eu-west-1`), `environment` (`prod`), `project_name`, `owner`, `cost_center`, `workload_tier`.
- **Repositorio y Dominio**: `app_name`, `repository_url`, `branch_name` (`main`), `domain_name` (`jayelamos.com`), `wait_for_domain_verification` (`false`), `custom_certificate_arn` (`null`).
- **Toolchain Hugo**: `hugo_version` (`0.139.3`), `dart_sass_version` (`1.81.0`), `hugo_sha256` (`null`), `dart_sass_sha256` (`null`).
- **Seguridad y FinOps Opcionales**: `github_access_token` (`null`), `github_token_secret_arn` (`null`), `kms_key_arn` (`null`), `enable_github_oidc` (`false`), `enable_cost_budget` (`false`), `monthly_budget_limit_usd` (`"5.0"`), `budget_notification_emails` (`[]`).

### Salidas Expuestas (`iac/outputs.tf`)
- `amplify_app_id` y `amplify_app_arn`
- `amplify_default_domain` y `production_branch_url`
- `custom_domain_certificate_verification_dns_record` (registro CNAME para verificación DNS del dominio)
- `amplify_service_role_arn` y `cloudwatch_log_group_name`
- `github_oidc_role_arn` (ARN del rol para configurar en GitHub Actions cuando `enable_github_oidc = true`)

---

## 6. Operación Habitual y Gobernanza Multi-Agente

### Comandos Estándar (OpenTofu `>= 1.10.0`)
```bash
cd iac
cp terraform.tfvars.example terraform.tfvars   # Solo la primera vez (ignorado por Git)

# Opcional: activar cifrado nativo local ($0/mes)
# cp encryption.tf.example encryption.tf
# export TF_VAR_state_encryption_passphrase="tu-frase-de-paso-larga-y-aleatoria"

# Exportar variables sensibles por entorno si se activan alertas de presupuesto:
export TF_VAR_budget_notification_emails='["tu-email@dominio.com"]'

tofu init
tofu fmt -check -recursive
tofu validate
tofu plan
```

### Flujo de Gobernanza IaC (`AGENTS.md`)
- Toda modificación sobre `iac/` sigue el flujo de agentes **Archie** (orquestación) → **Terri** (generación/refactorización IaC) → **Cibie** (análisis estático y seguridad) → **Revie** (auditoría procedimental sobre modelo independiente).
