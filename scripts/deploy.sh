#!/bin/bash

set -e

echo "Iniciando deploy do Kubernetes HPA Demo..."
echo "========================================"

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

print_status "Aplicando recursos do Kubernetes..."

print_status "Criando namespace..."
kubectl apply -f k8s/namespace.yaml
print_success "Namespace criado/atualizado!"

print_status "Aplicando ConfigMap..."
kubectl apply -f k8s/php-configmap.yaml
print_success "ConfigMap aplicado!"

print_status "Fazendo deploy da aplicação..."
kubectl apply -f k8s/deployment.yaml
print_success "Deployment aplicado!"

print_status "Criando service..."
kubectl apply -f k8s/service.yaml
print_success "Service criado!"

print_status "Configurando HPA..."
kubectl apply -f k8s/hpa.yaml
print_success "HPA configurado!"

print_status "Aguardando pods ficarem prontos..."
kubectl wait --for=condition=ready pod -l app=php-apache -n autoscale-demo --timeout=300s

print_success "Pods estão prontos!"

echo ""
echo "Status Final do Deploy:"
echo "======================"

print_status "Pods:"
kubectl get pods -n autoscale-demo

print_status "Services:"
kubectl get svc -n autoscale-demo

print_status "HPA:"
kubectl get hpa -n autoscale-demo

print_status "Deployment:"
kubectl get deployment -n autoscale-demo

echo ""
print_success "Deploy concluído com sucesso!"
echo ""
echo "Próximos passos:"
echo "   1. Executar testes de carga: ./scripts/load-test.sh"
echo "   2. Monitorar HPA: ./scripts/monitor.sh"
echo "   3. Testar aplicação: kubectl port-forward service/php-apache 8080:80 -n autoscale-demo"
echo ""
echo "Acessar aplicação:"
echo "   kubectl port-forward service/php-apache 8080:80 -n autoscale-demo"
echo "   Em seguida: http://localhost:8080/?n=35"
echo ""