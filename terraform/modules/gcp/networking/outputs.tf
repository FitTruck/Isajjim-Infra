output "ai_ip_address" {
  description = "AI 서버 고정 외부 IP"
  value       = google_compute_address.ai_ip.address
}

output "ai_subnet_self_link" {
  description = "AI 서버 전용 subnet self link"
  value       = google_compute_subnetwork.ai.self_link
}
