output "ai_sa_email" {
  description = "AI 서버 서비스 계정 이메일"
  value       = google_service_account.ai.email
}
