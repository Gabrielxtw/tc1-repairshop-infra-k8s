output "cluster_name" {
  description = "EKS cluster name."
  value       = aws_eks_cluster.this.name
}

output "configure_kubectl" {
  description = "Command that adds the cluster to the local kubeconfig."
  value       = "aws eks update-kubeconfig --region ${var.aws_region} --name ${aws_eks_cluster.this.name}"
}

# Read by tc1-repairshop-infra-db through terraform_remote_state: the database is created in
# this VPC and only accepts connections from the cluster security group.

output "vpc_id" {
  description = "VPC ID, where the managed database is created."
  value       = aws_vpc.this.id
}

output "public_subnet_ids" {
  description = "Subnet IDs, one per Availability Zone, for the database subnet group."
  value       = aws_subnet.public[*].id
}

output "cluster_security_group_id" {
  description = "Security group that EKS attaches to the control plane and the managed nodes (and so to the pods); the database allows inbound traffic from it."
  value       = aws_eks_cluster.this.vpc_config[0].cluster_security_group_id
}
