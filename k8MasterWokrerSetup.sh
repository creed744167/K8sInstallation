#!/bin/bash
# K8S Control Plane Pre-setup Script (Ubuntu/Debian)

# Exit immediately if a command exits with a non-zero status.
set -e

echo "--- 1. Disabling Swap and Adding Kernel Modules ---"
swapoff -a
sed -i '/ swap / s/^\(.*\)$/#\1/g' /etc/fstab

cat <<EOF | tee /etc/modules-load.d/k8s.conf
overlay
br_netfilter
EOF
modprobe overlay
modprobe br_netfilter

echo "--- 2. Installing Containerd and Dependencies ---"
apt-get update -y
apt-get install -y ca-certificates curl gnupg lsb-release

# Add Docker’s official GPG key:
mkdir -p /etc/apt/keyrings
curl -fsSL https://download.docker.com/linux/ubuntu/gpg | gpg --dearmor -o /etc/apt/keyrings/docker.gpg

# Set up the Docker repository:
echo "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.gpg] https://download.docker.com/linux/ubuntu $(lsb_release -cs) stable" | tee /etc/apt/sources.list.d/docker.list > /dev/null

# Install containerd
apt-get update -y
apt-get install -y containerd.io

echo "--- 3. Configuring Containerd and Restarting ---"
# Generate default configuration file and enable SystemdCgroup
containerd config default > /etc/containerd/config.toml
sed -i 's/SystemdCgroup = false/SystemdCgroup = true/g' /etc/containerd/config.toml

systemctl restart containerd
systemctl enable containerd

echo "--- 4. Adding Final Kernel Settings (CNI Prerequisites) ---"
# Configure sysctl parameters for CNI networking
cat <<EOF | tee /etc/sysctl.d/k8s.conf
net.bridge.bridge-nf-call-iptables  = 1
net.bridge.bridge-nf-call-ip6tables = 1
net.ipv4.ip_forward                 = 1
EOF

sysctl --system

echo "--- 5. Installing kubeadm, kubelet, and kubectl ---"
# Update apt and install packages needed for Kubernetes repository
apt-get update -y
apt-get install -y apt-transport-https ca-certificates curl gpg

# Download the Google Cloud public signing key:
curl -fsSL https://pkgs.k8s.io/core:/stable:/v1.33/deb/Release.key | gpg --dearmor -o /etc/apt/keyrings/kubernetes-apt-keyring.gpg

# Add the Kubernetes apt repository:
echo 'deb [signed-by=/etc/apt/keyrings/kubernetes-apt-keyring.gpg] https://pkgs.k8s.io/core:/stable:/v1.33/deb/ /' | tee /etc/apt/sources.list.d/kubernetes.list

# Install Kubernetes components and pin version
apt-get update
apt-get install -y kubelet kubeadm kubectl

# Hold packages to prevent accidental upgrades
apt-mark hold kubelet kubeadm kubectl

echo "--- 6. Enabling and Starting Kubelet ---"
systemctl daemon-reload
systemctl enable kubelet.service
systemctl start kubelet

echo "--- Kubernetes Setup Prerequisites Complete ---"
