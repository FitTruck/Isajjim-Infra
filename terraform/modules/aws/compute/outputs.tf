output "instance_id" {
  description = "백엔드 서버 인스턴스 ID"
  value       = aws_instance.backend.id
}

output "instance_arn" {
  description = "백엔드 서버 인스턴스 ARN"
  value       = aws_instance.backend.arn
}
