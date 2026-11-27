data "aws_secretsmanager_secret_version" "github_token" {
  count = var.github_token_secret_arn != null ? 1 : 0

  secret_id = var.github_token_secret_arn
}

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
            value: "default-src 'self'; script-src 'self' 'unsafe-inline'; style-src 'self' 'unsafe-inline'; img-src 'self' data: https:; font-src 'self' data:; connect-src 'self'; object-src 'none'; base-uri 'self'; frame-ancestors 'none'; upgrade-insecure-requests"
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
              set -euo pipefail
              LOCAL_BIN="$${HOME}/.local/bin"
              LOCAL_SASS_DIR="$${HOME}/.local/dart-sass"
              mkdir -p "$${LOCAL_BIN}" "$${BIN_CACHEDIR}"

              DART_CACHE="$${BIN_CACHEDIR}/dart-sass-$${DART_SASS_VERSION}"
              if [ ! -x "$${DART_CACHE}/sass" ]; then
                TMP_DART="$(mktemp -d)"
                DART_TAR="dart-sass-$${DART_SASS_VERSION}-linux-x64.tar.gz"
                curl -fsSL -o "$${TMP_DART}/$${DART_TAR}" "https://github.com/sass/dart-sass/releases/download/$${DART_SASS_VERSION}/$${DART_TAR}"
                if [ -n "$${DART_SASS_SHA256:-}" ]; then
                  (cd "$${TMP_DART}" && printf '%s  %s\n' "$${DART_SASS_SHA256}" "$${DART_TAR}" | sha256sum -c -)
                fi
                mkdir -p "$${DART_CACHE}"
                tar -xzf "$${TMP_DART}/$${DART_TAR}" --strip-components=1 -C "$${DART_CACHE}"
                rm -rf "$${TMP_DART}"
              fi
              rm -rf "$${LOCAL_SASS_DIR}"
              cp -a "$${DART_CACHE}" "$${LOCAL_SASS_DIR}"

              HUGO_CACHE="$${BIN_CACHEDIR}/hugo-$${HUGO_VERSION}"
              if [ ! -x "$${HUGO_CACHE}/hugo" ]; then
                TMP_HUGO="$(mktemp -d)"
                HUGO_TAR="hugo_extended_$${HUGO_VERSION}_linux-amd64.tar.gz"
                curl -fsSL -o "$${TMP_HUGO}/$${HUGO_TAR}" "https://github.com/gohugoio/hugo/releases/download/v$${HUGO_VERSION}/$${HUGO_TAR}"
                curl -fsSL -o "$${TMP_HUGO}/hugo_checksums.txt" "https://github.com/gohugoio/hugo/releases/download/v$${HUGO_VERSION}/hugo_$${HUGO_VERSION}_checksums.txt"
                (cd "$${TMP_HUGO}" && grep "hugo_extended_$${HUGO_VERSION}_linux-amd64.tar.gz$" hugo_checksums.txt | sha256sum -c -)
                if [ -n "$${HUGO_SHA256:-}" ]; then
                  (cd "$${TMP_HUGO}" && printf '%s  %s\n' "$${HUGO_SHA256}" "$${HUGO_TAR}" | sha256sum -c -)
                fi
                mkdir -p "$${HUGO_CACHE}"
                tar -xzf "$${TMP_HUGO}/$${HUGO_TAR}" -C "$${HUGO_CACHE}" hugo
                rm -rf "$${TMP_HUGO}"
              fi
              cp -f "$${HUGO_CACHE}/hugo" "$${LOCAL_BIN}/hugo"
              chmod 0755 "$${LOCAL_BIN}/hugo"

              export PATH="$${LOCAL_BIN}:$${LOCAL_SASS_DIR}:$${PATH}"
              hugo version
              sass --embedded --version
              git config --add core.quotepath false
        build:
          commands:
            - set -euo pipefail
            - export PATH="$${HOME}/.local/bin:$${HOME}/.local/dart-sass:$${PATH}"
            - cd code/hugo/
            - hugo --gc --minify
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

resource "aws_amplify_branch" "main" {
  app_id                      = aws_amplify_app.amplifyapp.id
  branch_name                 = var.branch_name
  framework                   = "Web"
  stage                       = var.branch_stage
  enable_auto_build           = var.enable_auto_build
  enable_pull_request_preview = false

  tags = var.tags
}

resource "aws_amplify_domain_association" "customDomain" {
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

  dynamic "certificate_settings" {
    for_each = var.custom_certificate_arn != null ? [var.custom_certificate_arn] : []

    content {
      type                   = "CUSTOM"
      custom_certificate_arn = certificate_settings.value
    }
  }
}
