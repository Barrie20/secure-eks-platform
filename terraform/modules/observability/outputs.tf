output "eks_kms_key_arn" {
  value = aws_kms_key.eks.arn
}

output "ecr_kms_key_arn" {
  value = aws_kms_key.ecr.arn
}
