output "role_arn" {
  description = "GitHub Actions 배포 역할 ARN"
  value       = aws_iam_role.deploy.arn
}

output "document_name" {
  description = "배포용 SSM 문서 이름"
  value       = aws_ssm_document.deploy.name
}
