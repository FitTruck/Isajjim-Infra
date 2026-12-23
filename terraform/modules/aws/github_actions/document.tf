resource "aws_ssm_document" "deploy" {
  name            = "${var.project_name}-backend-deploy"
  document_type   = "Command"
  document_format = "JSON"

  content = jsonencode({
    schemaVersion = "2.2"
    description   = "백엔드 배포"
    parameters = {
      CommitSha = {
        type           = "String"
        description    = "배포할 커밋"
        allowedPattern = "^[a-f0-9]{40}$"
      }
      ImageDigest = {
        type           = "String"
        description    = "배포할 이미지 다이제스트"
        allowedPattern = "^sha256:[a-f0-9]{64}$"
      }
    }
    mainSteps = [{
      name   = "deploy"
      action = "aws:runShellScript"
      inputs = {
        timeoutSeconds = "1200"
        runCommand     = split("\n", local.deploy_script)
      }
    }]
  })
}

locals {
  # SSM은 이 스크립트를 root 권한으로 sh에서 실행한다.
  deploy_script = <<-EOT
    set -eu
    work_dir=$(mktemp -d)
    trap 'rm -rf "$work_dir"' EXIT
    cd "$work_dir"
    curl -fsSL --retry 3 --max-time 120 -o source.tar.gz 'https://codeload.github.com/${var.github_repository}/tar.gz/{{ CommitSha }}'
    mkdir source
    tar -xzf source.tar.gz -C source --strip-components=1
    export DEPLOY_DIR='${var.deploy_dir}'
    export IMAGE='${var.ecr_repository_url}@{{ ImageDigest }}'
    export NGINX_HOST='${var.nginx_host}'
    export NGINX_ALIASES='${join(" ", var.nginx_aliases)}'
    bash source/scripts/deploy-ec2.sh
  EOT
}
