#!/bin/bash

set -e

echo "Deploying Kubernetes HPA Demo with Improvements"
echo "==============================================="

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_warning() {
    echo -e "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

if ! command -v kubectl &> /dev/null; then
    print_error "kubectl não encontrado. Instale o kubectl primeiro."
    exit 1
fi

print_status "Verificando conexão com o cluster..."
if ! kubectl cluster-info &> /dev/null; then
    print_error "Não foi possível conectar ao cluster Kubernetes."
    print_warning "Verifique se o cluster está rodando e kubectl está configurado."
    exit 1
fi

print_success "Conexão com cluster estabelecida!"

print_status "Verificando metrics-server..."
if ! kubectl get deployment metrics-server -n kube-system &> /dev/null; then
    print_warning "Metrics-server não encontrado. HPA pode não funcionar."
    print_status "Para instalar metrics-server:"
    echo "  - Minikube: minikube addons enable metrics-server"
    echo "  - Outros: kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml"
else
    print_success "Metrics-server encontrado!"
fi

# Change to script directory
cd "$(dirname "$0")/.."

print_status "Aplicando configurações melhoradas..."

# Clean up existing resources first
print_status "Removendo recursos existentes..."
kubectl delete hpa php-apache-hpa -n autoscale-demo --ignore-not-found=true
kubectl delete deployment php-apache -n autoscale-demo --ignore-not-found=true
kubectl delete service php-apache -n autoscale-demo --ignore-not-found=true

print_success "Recursos antigos removidos"

# Apply namespace (if not exists)
print_status "Criando namespace..."
kubectl apply -f k8s/namespace.yaml

# Apply ConfigMap
print_status "Aplicando ConfigMap..."
kubectl apply -f k8s/php-configmap.yaml

# Apply improved configurations
print_status "Aplicando Service melhorado..."
kubectl apply -f k8s/service.yaml

print_status "Aplicando Deployment melhorado..."
kubectl apply -f k8s/deployment.yaml

print_status "Aplicando HPA melhorado..."
kubectl apply -f k8s/hpa.yaml

# Wait for deployment to be ready
print_status "Aguardando deployment ficar pronto..."
kubectl wait --for=condition=available --timeout=300s deployment/php-apache -n autoscale-demo

print_status "Aguardando pods ficarem prontos..."
kubectl wait --for=condition=ready --timeout=300s pod -l app=php-apache -n autoscale-demo

print_success "Deploy concluído!"

echo ""
print_status "Status dos recursos:"
echo ""

print_status "Namespace:"
kubectl get namespace autoscale-demo

echo ""
print_status "Deployment:"
kubectl get deployment php-apache -n autoscale-demo

echo ""
print_status "Pods:"
kubectl get pods -n autoscale-demo -o wide

echo ""
print_status "Service:"
kubectl get service php-apache -n autoscale-demo

echo ""
print_status "HPA:"
kubectl get hpa php-apache-hpa -n autoscale-demo

echo ""
print_status "Recursos dos pods:"
kubectl top pod -n autoscale-demo 2>/dev/null || print_warning "Metrics ainda não disponíveis (aguarde alguns minutos)"

echo ""
print_success "Deploy concluído com sucesso!"
echo ""
print_status "Para testar:"
echo "   ./scripts/load-test.sh"
echo ""
print_status "Para teste rápido:"
echo "   ./scripts/simple-test.sh"
echo ""
print_status "Para monitoramento:"
echo "   ./scripts/monitor.sh"