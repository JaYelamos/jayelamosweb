# Seguridad Zero Trust, Identidad IAM y Cumplimiento

La infraestructura en `iac/` aplica controles defensivos en profundidad alineados con la Skill `zero-trust-least-privilege`, eliminando credenciales estáticas siempre que es posible y acotando permisos a nivel de ARN.

---

## 1. Integración Segura con GitHub (Cero Secretos Estáticos)

El módulo `iac/modules/web/main.tf` soporta tres mecanismos jerárquicos para conectar el repositorio `https://github.com/JaYelamos/jayelamosweb` con AWS Amplify:

1. **Opción Recomendada — AWS Amplify GitHub App ($0/mes, Zero Trust)**:
   - `github_access_token = null` y `github_token_secret_arn = null`.
   - La autorización se delega en la GitHub App oficial de Amplify mediante tokens efímeros gestionados por AWS, sin almacenar PATs en variables ni en el estado de Terraform.
2. **Opción Gestionada — AWS Secrets Manager (`github_token_secret_arn`)**:
   - Lee dinámicamente la versión actual del secreto (`data.aws_secretsmanager_secret_version.github_token`) y habilita permiso puntual `secretsmanager:GetSecretValue` exclusivamente sobre ese ARN en el rol de Amplify.
3. **Opción Transitoria — Variable Sensible (`TF_VAR_github_access_token`)**:
   - Variable marcada como `sensitive = true`, nunca escrita en archivos versionados (`.gitignore` bloquea `*.tfvars` y `.env*`).

---

## 2. Identidad y Mínimo Privilegio (IAM)

### 2.1 Rol de Servicio de AWS Amplify (`iac/modules/web/identity.tf`)
- **Recurso**: `aws_iam_role.amplify_service` (`${var.app_name}-amplify-service-role`).
- **Política de Confianza (`AssumeRole`)**:
  - Principal exclusivo: `Service = "amplify.amazonaws.com"`.
  - Protección **Confused Deputy**: condición `StringEquals` sobre `aws:SourceAccount = data.aws_caller_identity.current.account_id`. *(Nota de diseño: se usa `aws:SourceAccount` en lugar de `aws:SourceArn` para evitar dependencia circular durante la creación de `aws_amplify_app`).*
- **Política Inline (`aws_iam_role_policy.amplify_least_privilege`)**:
  - **Transporte cifrado obligatorio**: Todas las sentencias exigen `Bool: { "aws:SecureTransport" = "true" }`.
  - **Creación acotada de grupo de logs**: `logs:CreateLogGroup` restringido a `arn:${partition}:logs:${region}:${account_id}:log-group:/aws/amplify/${var.app_name}*`.
  - **Escritura acotada de eventos**: `logs:CreateLogStream`, `logs:PutLogEvents` y `logs:DescribeLogStreams` restringidos estrictamente al ARN de `aws_cloudwatch_log_group.amplify` y sus streams (`:*`).
  - **Lectura opcional de secreto**: `secretsmanager:GetSecretValue` solo se renderiza cuando `var.github_token_secret_arn != null` y apunta únicamente a dicho ARN.

### 2.2 Federación OIDC Opcional para GitHub Actions (`iac/main.tf`)
Activada bajo demanda con `enable_github_oidc = true`:
- **Proveedor OIDC**: `https://token.actions.githubusercontent.com` con audiencia `sts.amazonaws.com`.
- **Rol IAM (`aws_iam_role.github_actions_ci`)**:
  - Condición `StringEquals` estricta sobre `token.actions.githubusercontent.com:aud = ["sts.amazonaws.com"]`.
  - Condición `StringEquals` estricta sobre `token.actions.githubusercontent.com:sub = ["repo:JaYelamos/jayelamosweb:ref:refs/heads/main"]` (derivada dinámicamente desde `var.repository_url` y `var.branch_name`, impidiendo que forks o ramas no autorizadas asuman el rol).
- **Permisos acotados (`aws_iam_role_policy.github_actions_amplify`)**:
  - Solo permite `amplify:GetApp`, `amplify:GetBranch`, `amplify:GetJob`, `amplify:ListJobs` y `amplify:StartJob`.
  - Recursos limitados al ARN de la aplicación Amplify, la rama `var.branch_name` y sus `jobs/*`, con condición `aws:SecureTransport = "true"`.

---

## 3. Endurecimiento de Cabeceras HTTP (`custom_headers`)

AWS Amplify inyecta en todas las rutas (`pattern: '**/*'`) las siguientes cabeceras de defensa en navegador:

| Cabecera HTTP | Valor Configurado | Objetivo de Seguridad |
| :--- | :--- | :--- |
| `Strict-Transport-Security` | `max-age=31536000; includeSubDomains; preload` | Fuerza HTTPS durante 1 año en dominio raíz y subdominios. |
| `Content-Security-Policy` | `default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; upgrade-insecure-requests` | Mitiga XSS, inyección de objetos, clickjacking y contenido mixto compatible con el tema `friend-ng`. |
| `X-Content-Type-Options` | `nosniff` | Impide MIME-sniffing en navegadores. |
| `X-Frame-Options` | `DENY` | Bloquea embebido en `<iframe>` (defensa adicional a `frame-ancestors 'none'`). |
| `Referrer-Policy` | `strict-origin-when-cross-origin` | Evita fuga de rutas completas hacia orígenes externos. |
| `Permissions-Policy` | `camera=(), microphone=(), geolocation=(), payment=()` | Deshabilita APIs sensibles del navegador innecesarias en un blog. |

---

## 4. Seguridad en la Cadena de Suministro (Supply Chain) y Validación de Entradas

- **Integridad de binarios en compilación**:
  - En cada ejecución sin caché, el `build_spec` descarga `hugo_extended` junto con `hugo_<version>_checksums.txt` oficial y ejecuta `sha256sum -c -` antes de instalar el binario.
  - Permite fijar hashes inmutables adicionales mediante las variables `hugo_sha256` y `dart_sass_sha256` (validadas por expresión regular `^[a-fA-F0-9]{64}$`).
- **Validación estricta en Terraform (`variables.tf`)**:
  - **100% de las variables** en raíz y en `modules/web` incluyen bloques `validation` (formato de región AWS, entornos permitidos, semver de Hugo/Dart Sass, ARNs de KMS/ACM/Secrets Manager y URL HTTPS de GitHub) para fallar en fase temprana (`plan`/`validate`) ante configuraciones inseguras o malformadas.

---

## 5. Observabilidad y Protección de Datos en Logs

- **CloudWatch Log Group**: `/aws/amplify/${var.app_name}` creado explícitamente en Terraform antes del despliegue para evitar retención infinita por defecto.
- **Retención controlada**: `14` días en `prod`/`staging` y `7` días en `dev`.
- **Cifrado en reposo**:
  - Por defecto utiliza el cifrado servidor gestionado por CloudWatch Logs ($0/mes).
  - Soporta clave gestionada por el cliente (**KMS CMK**) pasando `var.kms_key_arn`.
- **Higiene de secretos en repositorio**: `.gitignore` excluye `*.tfstate*`, `*.tfvars*`, `*.tfplan*`, `.env*`, `*.pem`, `*.key` y `*secret*`; las variables de correo (`budget_notification_emails`) y token (`github_access_token`) están declaradas con `sensitive = true`.
