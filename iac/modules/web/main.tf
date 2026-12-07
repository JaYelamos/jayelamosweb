# Patrón Zero Trust recomendado ($0/mes): mantener github_access_token = null y github_token_secret_arn = null
# para autenticar mediante AWS Amplify GitHub App (tokens efímeros gestionados, sin secretos en tfstate).
# Nota técnica (OpenTofu >= 1.10 + hashicorp/aws 5.81.0): aws_amplify_app.access_token aún no es un atributo
# write-only en este proveedor, por lo que no acepta valores ephemeral "aws_secretsmanager_secret_version".
# Si se usa github_token_secret_arn o github_access_token, habilita cifrado de estado en iac/encryption.tf.example
# o estado remoto S3 KMS en iac/backend.tf.example.
data "aws_secretsmanager_secret_version" "github_token" {
  count = var.github_token_secret_arn != null ? 1 : 0

  secret_id = var.github_token_secret_arn
}

# Excepción arquitectónica/FinOps documentada para WAF (R-ELM-04 / R-OPT-02):
# Este blog es 100% estático e inmutable (Hugo, sin backend dinámico, APIs ni base de datos), protegido
# por CloudFront + AWS Shield Standard L3/L4 ($0/mes) y cabeceras HTTP estrictas (CSP sin unsafe-inline en JS,
# HSTS, form-action 'none', X-Frame-Options DENY). Añadir CloudFront propio + aws_wafv2_web_acl OWASP
# incrementaría el coste base en ~$15+/mes frente al objetivo FinOps de ~$0/mes. Si en el futuro se añaden
# rutas SSR o APIs dinámicas, deberá incorporarse aws_wafv2_web_acl en modo Block/Prevention.
resource "aws_amplify_app" "amplifyapp" {
  name                        = var.app_name
  repository                  = var.repository_url
  access_token                = var.github_token_secret_arn != null ? data.aws_secretsmanager_secret_version.github_token[0].secret_string : var.github_access_token
  iam_service_role_arn        = aws_iam_role.amplify_service.arn
  enable_auto_branch_creation = false
  enable_branch_auto_deletion = false

  custom_headers = <<-EOT
    customHeaders:
      - pattern: '**/*'
        headers:
          - key: 'Strict-Transport-Security'
            value: 'max-age=31536000; includeSubDomains; preload'
          - key: 'X-Content-Type-Options'
            value: 'nosniff'
          - key: 'X-Frame-Options'
            value: 'DENY'
          - key: 'Referrer-Policy'
            value: 'strict-origin-when-cross-origin'
          - key: 'Permissions-Policy'
            value: 'camera=(), microphone=(), geolocation=(), payment=()'
          - key: 'Content-Security-Policy'
            value: "default-src 'self'; script-src 'self'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'self'; form-action 'none'; frame-ancestors 'none'; upgrade-insecure-requests"
  EOT

  build_spec = <<-EOT
    version: 1
    env:
      variables:
        DART_SASS_VERSION: "${var.dart_sass_version}"
        HUGO_VERSION: "${var.hugo_version}"
        DART_SASS_SHA256: "${var.dart_sass_sha256 != null ? var.dart_sass_sha256 : ""}"
        HUGO_SHA256: "${var.hugo_sha256 != null ? var.hugo_sha256 : ""}"
        TZ: "Europe/Madrid"
        HUGO_CACHEDIR: "$${PWD}/.hugo"
        BIN_CACHEDIR: "$${PWD}/.bin-cache"
    frontend:
      phases:
        preBuild:
          commands:
            - |
              (
                set -euo pipefail
                unset -f cd 2>/dev/null || true

                LOCAL_BIN="$${HOME}/.local/bin"
                LOCAL_SASS_DIR="$${HOME}/.local/dart-sass"
                mkdir -p "$${LOCAL_BIN}" "$${BIN_CACHEDIR}"

                DART_CACHE="$${BIN_CACHEDIR}/dart-sass-$${DART_SASS_VERSION}"
                DART_NEED_DOWNLOAD="false"
                if [ ! -x "$${DART_CACHE}/sass" ] || [ ! -s "$${DART_CACHE}/.verified_sha256" ]; then
                  DART_NEED_DOWNLOAD="true"
                elif [ -n "$${DART_SASS_SHA256:-}" ]; then
                  CACHED_DART_SHA256="$(cat "$${DART_CACHE}/.verified_sha256" 2>/dev/null || true)"
                  if [ "$${CACHED_DART_SHA256}" != "$${DART_SASS_SHA256}" ]; then
                    DART_NEED_DOWNLOAD="true"
                  fi
                fi

                if [ "$${DART_NEED_DOWNLOAD}" = "true" ]; then
                  rm -rf "$${DART_CACHE}"
                  TMP_DART="$(mktemp -d)"
                  DART_TAR="dart-sass-$${DART_SASS_VERSION}-linux-x64.tar.gz"
                  curl --proto '=https' --tlsv1.2 -fsSL -o "$${TMP_DART}/$${DART_TAR}" "https://github.com/sass/dart-sass/releases/download/$${DART_SASS_VERSION}/$${DART_TAR}"
                  if [ -n "$${DART_SASS_SHA256:-}" ]; then
                    echo "$${DART_SASS_SHA256}  $${TMP_DART}/$${DART_TAR}" | sha256sum -c -
                    DART_VERIFIED_SHA256="$${DART_SASS_SHA256}"
                  else
                    echo "WARN: DART_SASS_SHA256 no definido; fija dart_sass_sha256 en producción para verificación estricta de integridad." >&2
                    DART_VERIFIED_SHA256="$(sha256sum "$${TMP_DART}/$${DART_TAR}" | awk '{print $1}')"
                  fi
                  mkdir -p "$${DART_CACHE}"
                  tar -xzf "$${TMP_DART}/$${DART_TAR}" --strip-components=1 -C "$${DART_CACHE}"
                  echo "$${DART_VERIFIED_SHA256}" > "$${DART_CACHE}/.verified_sha256"
                  rm -rf "$${TMP_DART}"
                fi
                rm -rf "$${LOCAL_SASS_DIR}"
                cp -a "$${DART_CACHE}" "$${LOCAL_SASS_DIR}"

                HUGO_CACHE="$${BIN_CACHEDIR}/hugo-$${HUGO_VERSION}"
                HUGO_NEED_DOWNLOAD="false"
                if [ ! -x "$${HUGO_CACHE}/hugo" ] || [ ! -s "$${HUGO_CACHE}/.verified_sha256" ]; then
                  HUGO_NEED_DOWNLOAD="true"
                elif [ -n "$${HUGO_SHA256:-}" ]; then
                  CACHED_HUGO_SHA256="$(cat "$${HUGO_CACHE}/.verified_sha256" 2>/dev/null || true)"
                  if [ "$${CACHED_HUGO_SHA256}" != "$${HUGO_SHA256}" ]; then
                    HUGO_NEED_DOWNLOAD="true"
                  fi
                fi

                if [ "$${HUGO_NEED_DOWNLOAD}" = "true" ]; then
                  rm -rf "$${HUGO_CACHE}"
                  TMP_HUGO="$(mktemp -d)"
                  HUGO_TAR="hugo_extended_$${HUGO_VERSION}_linux-amd64.tar.gz"
                  curl --proto '=https' --tlsv1.2 -fsSL -o "$${TMP_HUGO}/$${HUGO_TAR}" "https://github.com/gohugoio/hugo/releases/download/v$${HUGO_VERSION}/$${HUGO_TAR}"
                  curl --proto '=https' --tlsv1.2 -fsSL -o "$${TMP_HUGO}/hugo_checksums.txt" "https://github.com/gohugoio/hugo/releases/download/v$${HUGO_VERSION}/hugo_$${HUGO_VERSION}_checksums.txt"
                  HUGO_MATCH_COUNT="$(awk -v f="$${HUGO_TAR}" '$2 == f || $2 == "*"f { count++ } END { print count + 0 }' "$${TMP_HUGO}/hugo_checksums.txt")"
                  [ "$${HUGO_MATCH_COUNT}" -eq 1 ]
                  HUGO_OFFICIAL_SHA256="$(awk -v f="$${HUGO_TAR}" 'NF == 2 && ($2 == f || $2 == "*"f) { print $1 }' "$${TMP_HUGO}/hugo_checksums.txt")"
                  [ "$${#HUGO_OFFICIAL_SHA256}" -eq 64 ]
                  echo "$${HUGO_OFFICIAL_SHA256}" | grep -Eq '^[a-f0-9]{64}$'
                  echo "$${HUGO_OFFICIAL_SHA256}  $${TMP_HUGO}/$${HUGO_TAR}" | sha256sum -c -
                  HUGO_VERIFIED_SHA256="$${HUGO_OFFICIAL_SHA256}"
                  if [ -n "$${HUGO_SHA256:-}" ]; then
                    echo "$${HUGO_SHA256}  $${TMP_HUGO}/$${HUGO_TAR}" | sha256sum -c -
                    HUGO_VERIFIED_SHA256="$${HUGO_SHA256}"
                  fi
                  mkdir -p "$${HUGO_CACHE}"
                  tar -xzf "$${TMP_HUGO}/$${HUGO_TAR}" -C "$${HUGO_CACHE}" hugo
                  echo "$${HUGO_VERIFIED_SHA256}" > "$${HUGO_CACHE}/.verified_sha256"
                  rm -rf "$${TMP_HUGO}"
                fi
                cp -f "$${HUGO_CACHE}/hugo" "$${LOCAL_BIN}/hugo"
                chmod 0755 "$${LOCAL_BIN}/hugo"
              )
            - export PATH="$${HOME}/.local/bin:$${HOME}/.local/dart-sass:$${PATH}"
            - hugo version
            - sass --embedded --version
            - git config --add core.quotepath false
        build:
          commands:
            - export PATH="$${HOME}/.local/bin:$${HOME}/.local/dart-sass:$${PATH}"
            - hugo --source code/hugo --gc --minify
      artifacts:
        baseDirectory: code/hugo/public
        files:
          - '**/*'
      cache:
        paths:
          - $${HUGO_CACHEDIR}/**/*
          - $${BIN_CACHEDIR}/**/*
  EOT

  custom_rule {
    source = "/<*>"
    status = "404"
    target = "/404.html"
  }

  tags = var.tags
}

# Advertencia de cadena de suministro (R-ANA-03): recomienda fijar dart_sass_sha256 en producción
# sin inventar hashes ni interrumpir despliegues existentes.
check "supply_chain_dart_sass_sha256" {
  assert {
    condition     = var.dart_sass_sha256 != null
    error_message = "Recomendación Supply Chain (R-ANA-03): fija var.dart_sass_sha256 con el SHA-256 verificado del tarball de Dart Sass en producción."
  }
}

resource "aws_amplify_branch" "main" {
  app_id                      = aws_amplify_app.amplifyapp.id
  branch_name                 = var.branch_name
  framework                   = "Web"
  stage                       = var.branch_stage
  enable_auto_build           = var.enable_auto_build
  enable_pull_request_preview = false

  tags = var.tags
}

moved {
  from = aws_amplify_domain_association.customDomain
  to   = aws_amplify_domain_association.custom_domain
}

resource "aws_amplify_domain_association" "custom_domain" {
  app_id                = aws_amplify_app.amplifyapp.id
  domain_name           = var.domain_name
  wait_for_verification = var.wait_for_domain_verification

  # Dominio raíz (https://jayelamos.com)
  sub_domain {
    branch_name = aws_amplify_branch.main.branch_name
    prefix      = ""
  }

  # Subdominio www (https://www.jayelamos.com)
  sub_domain {
    branch_name = aws_amplify_branch.main.branch_name
    prefix      = "www"
  }

  certificate_settings {
    type                   = var.custom_certificate_arn != null ? "CUSTOM" : "AMPLIFY_MANAGED"
    custom_certificate_arn = var.custom_certificate_arn
  }
}
