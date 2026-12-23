output "repository_arn" {
  description = "ECR 저장소 ARN"
  value       = aws_ecr_repository.backend.arn
}

output "repository_url" {
  description = "Docker 이미지 저장소 URL"
  value       = aws_ecr_repository.backend.repository_url
}
