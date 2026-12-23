# AWS에 접속하지 않고 배포 권한의 범위를 확인한다.
mock_provider "aws" {
  mock_resource "aws_iam_openid_connect_provider" {
    defaults = {
      arn = "arn:aws:iam::123456789012:oidc-provider/token.actions.githubusercontent.com"
    }
  }
  mock_resource "aws_ssm_document" {
    defaults = {
      arn = "arn:aws:ssm:ap-northeast-2:123456789012:document/isajjim-backend-deploy"
    }
  }
  # 가져오는(import) 리소스는 가짜 값을 따로 지정해야 한다.
  override_resource {
    target = module.compute.aws_instance.backend
  }
}

run "document_name_matches_backend_workflow" {
  command = plan

  assert {
    condition     = module.github_actions.document_name == "isajjim-backend-deploy"
    error_message = "백엔드 cd.yml의 SSM_DOCUMENT와 문서 이름이 다릅니다."
  }
}

run "rejects_shell_characters" {
  command = plan

  variables {
    github_repository  = "FitTruck/x'; id #"
    github_environment = "*"
    deploy_dir         = "/home/$(id)"
    nginx_host         = "a b"
    nginx_aliases      = ["a|b"]
  }

  expect_failures = [
    var.github_repository,
    var.github_environment,
    var.deploy_dir,
    var.nginx_host,
    var.nginx_aliases,
  ]
}

run "deploy_permissions" {
  module {
    source = "../../modules/aws/github_actions"
  }

  variables {
    project_name       = "isajjim"
    github_repository  = "FitTruck/Isajjim-Backend"
    github_environment = "dev"
    instance_arn       = "arn:aws:ec2:ap-northeast-2:123456789012:instance/i-071db18d23670d590"
    ecr_repository_arn = "arn:aws:ecr:ap-northeast-2:123456789012:repository/isajjim-backend"
    ecr_repository_url = "123456789012.dkr.ecr.ap-northeast-2.amazonaws.com/isajjim-backend"
    deploy_dir         = "/home/ubuntu/isajjim"
    nginx_host         = "isajjim-api.kro.kr"
    nginx_aliases      = ["api.isajjim.kro.kr"]
  }

  assert {
    condition = [for s in jsondecode(aws_iam_role.deploy.assume_role_policy).Statement : s.Condition] == [{
      StringEquals = {
        "token.actions.githubusercontent.com:aud" = "sts.amazonaws.com"
        "token.actions.githubusercontent.com:sub" = "repo:FitTruck/Isajjim-Backend:environment:dev"
      }
    }]
    error_message = "백엔드 저장소의 dev 환경만 배포 역할을 쓸 수 있어야 합니다."
  }

  assert {
    condition = {
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : s.Sid => s.Resource
      } == {
      EcrLogin          = "*"
      EcrPush           = var.ecr_repository_arn
      SendDeployCommand = [aws_ssm_document.deploy.arn, var.instance_arn]
      ReadDeployResult  = "*"
    }
    error_message = "배포 권한은 이 ECR 저장소, 배포 문서, 서버로 제한해야 합니다."
  }

  assert {
    condition = {
      for s in jsondecode(aws_iam_role_policy.deploy.policy).Statement : s.Sid => s.Action if s.Resource == "*"
      } == {
      EcrLogin         = "ecr:GetAuthorizationToken"
      ReadDeployResult = "ssm:GetCommandInvocation"
    }
    error_message = "리소스를 지정할 수 없는 두 권한만 전체(*)로 열 수 있습니다."
  }

  assert {
    condition = {
      for name, p in jsondecode(aws_ssm_document.deploy.content).parameters : name => p.allowedPattern
      } == {
      CommitSha   = "^[a-f0-9]{40}$"
      ImageDigest = "^sha256:[a-f0-9]{64}$"
    }
    error_message = "배포 문서는 커밋과 이미지 다이제스트 형식만 받아야 합니다."
  }
}
