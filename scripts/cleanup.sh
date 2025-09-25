#!/bin/bash

echo "Script de Limpeza - Kubernetes HPA Demo"
echo "======================================="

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
    print_error "kubectl não encontrado."
    exit 1
fi

if ! kubectl get namespace autoscale-demo &> /dev/null; then
    print_warning "Namespace 'autoscale-demo' não encontrado. Nada para limpar."
    exit 0
fi

print_status "Removendo recursos do Kubernetes..."

delete_resource() {
    local resource_type=$1
    local resource_name=$2
    local namespace=$3
    
    if kubectl get $resource_type $resource_name -n $namespace &> /dev/null; then
        print_status "Removendo $resource_type: $resource_name"
        kubectl delete $resource_type $resource_name -n $namespace
        print_success "$resource_type removido: $resource_name"
    else
        print_warning "$resource_type não encontrado: $resource_name"
    fi
}

echo ""
print_status "Verificando recursos existentes..."
kubectl get all -n autoscale-demo 2>/dev/null || echo "Nenhum recurso encontrado"

echo ""
print_warning "Esta operação irá remover TODOS os recursos da demo."
echo "Recursos que serão removidos:"
echo "  - HPA (php-apache-hpa)"
echo "  - Deployment (php-apache)"
echo "  - Service (php-apache)"
echo "  - ConfigMap (php-app)"
echo "  - Namespace (autoscale-demo)"
echo ""

read -p "Deseja continuar? (y/N): " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    print_status "Operação cancelada pelo usuário."
    exit 0
fi

echo ""
print_status "Iniciando limpeza..."

delete_resource "hpa" "php-apache-hpa" "autoscale-demo"
delete_resource "deployment" "php-apache" "autoscale-demo"
delete_resource "service" "php-apache" "autoscale-demo"
delete_resource "configmap" "php-app" "autoscale-demo"

print_status "Aguardando pods terminarem..."
kubectl wait --for=delete pod -l app=php-apache -n autoscale-demo --timeout=60s 2>/dev/null || true

print_status "Removendo namespace..."
kubectl delete namespace autoscale-demo

print_status "Aguardando namespace ser completamente removido..."
while kubectl get namespace autoscale-demo &> /dev/null; do
    echo -n "."
    sleep 2
done
echo ""

print_success "Namespace removido!"

echo ""
print_status "Verificação final..."
if kubectl get namespace autoscale-demo &> /dev/null; then
    print_warning "Namespace ainda existe (pode estar em processo de remoção)"
else
    print_success "Limpeza concluída com sucesso!"
fi

echo ""
print_status "Status atual do cluster:"
kubectl get namespaces | grep -E "(NAME|autoscale)" || echo "Namespace autoscale-demo não encontrado (removido)"

echo ""
print_success "Limpeza concluída!"
echo ""
print_status "Para executar a demo novamente:"
echo "   ./scripts/deploy.sh"
echo ""