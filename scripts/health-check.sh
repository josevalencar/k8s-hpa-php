#!/bin/bash

echo "Health Check - Kubernetes HPA Demo"
echo "=================================="

RED='\033[0;31m'
GREEN='\033[0;32m'
BLUE='\033[0;34m'
NC='\033[0m'

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
LOG_DIR="logs"
LOG_FILE="$LOG_DIR/health-check-$TIMESTAMP.log"

mkdir -p "$LOG_DIR"
log_and_display() {
    echo -e "$1" | tee -a "$LOG_FILE"
}

print_status() {
    log_and_display "${BLUE}[INFO]${NC} $1"
}

print_success() {
    log_and_display "${GREEN}[SUCCESS]${NC} $1"
}

print_error() {
    log_and_display "${RED}[ERROR]${NC} $1"
}

log_and_display "=== HEALTH CHECK - $(date) ==="
log_and_display "Log salvo em: $LOG_FILE"
log_and_display ""

print_status "Verificando status dos recursos..."

log_and_display ""
log_and_display "Namespace:"
kubectl get namespace autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "Namespace não encontrado"

log_and_display ""
log_and_display "Deployment:"
kubectl get deployment php-apache -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "Deployment não encontrado"

log_and_display ""
log_and_display "Service:"
kubectl get service php-apache -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "Service não encontrado"

log_and_display ""
log_and_display "HPA:"
kubectl get hpa php-apache-hpa -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "HPA não encontrado"

log_and_display ""
log_and_display "Pods:"
kubectl get pods -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "Pods não encontrados"

log_and_display ""
log_and_display "ConfigMap:"
kubectl get configmap php-app -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_error "ConfigMap não encontrado"

log_and_display ""
print_status "Testando conectividade da aplicação..."
kubectl port-forward service/php-apache 8080:80 -n autoscale-demo &
PID=$!
sleep 3

if curl -s http://localhost:8080/?n=10 > /dev/null 2>&1; then
    print_success "Aplicação respondendo corretamente"
else
    print_error "Aplicação não está respondendo"
fi

kill $PID 2>/dev/null || true

log_and_display ""
print_status "Health check concluído"
log_and_display "Resultados salvos em: $LOG_FILE"
log_and_display ""
log_and_display "=== FIM DO HEALTH CHECK - $(date) ==="