output "github_actions_role_arn" {
  description = "GitHub 변수 AWS_DEPLOY_ROLE_ARN 값"
  value       = module.github_actions.role_arn
}

output "instance_id" {
  description = "GitHub 변수 AWS_INSTANCE_ID 값"
  value       = module.compute.instance_id
}

output "ecr_repository_url" {
  description = "GitHub 변수 ECR_REPOSITORY_URL 값"
  value       = module.registry.repository_url
}

output "deploy_document_name" {
  description = "배포용 SSM 문서 이름 (백엔드 cd.yml의 SSM_DOCUMENT와 같아야 한다)"
  value       = module.github_actions.document_name
}
