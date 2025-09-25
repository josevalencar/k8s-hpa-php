#!/bin/bash

echo "Simple Test - Kubernetes HPA Demo"
echo "================================="

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() {
    echo -e "${BLUE}[INFO]${NC} $1"
}

print_success() {
    echo -e "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    echo -e "${RED}[ERROR]${NC} $1"
}

if ! kubectl get deployment php-apache -n autoscale-demo &> /dev/null; then
    print_error "Aplicação não encontrada. Execute ./scripts/deploy.sh primeiro."
    exit 1
fi

print_status "Iniciando port-forward..."
kubectl port-forward service/php-apache 8080:80 -n autoscale-demo &
PID=$!
sleep 3

cleanup() {
    kill $PID 2>/dev/null || true
}

trap cleanup EXIT

print_status "Testando aplicação..."

echo ""
echo "Teste 1 - Fibonacci 10 (baixa carga):"
curl -s "http://localhost:8080/?n=10"

echo ""
echo "Teste 2 - Fibonacci 25 (média carga):"
curl -s "http://localhost:8080/?n=25"

echo ""
echo "Teste 3 - Fibonacci 35 (alta carga):"
curl -s "http://localhost:8080/?n=35"

echo ""
print_status "Status do HPA:"
kubectl get hpa php-apache-hpa -n autoscale-demo

echo ""
print_success "Testes concluídos!"
print_status "Para testes de carga completos: ./scripts/load-test.sh"