#!/bin/bash

echo "Monitor HPA - Kubernetes Demo"
echo "============================="

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
LOG_DIR="logs"
LOG_FILE="$LOG_DIR/monitor-$TIMESTAMP.log"

mkdir -p "$LOG_DIR"
log_and_display() {
    echo -e "$1" | tee -a "$LOG_FILE"
}

print_status() {
    log_and_display "${BLUE}[INFO]${NC} $1"
}

print_error() {
    log_and_display "${RED}[ERROR]${NC} $1"
}

log_and_display "=== MONITOR HPA - $(date) ==="
log_and_display "Log salvo em: $LOG_FILE"
log_and_display ""

if ! kubectl get deployment php-apache -n autoscale-demo &> /dev/null; then
    print_error "Aplicação não encontrada. Execute ./scripts/deploy.sh primeiro."
    exit 1
fi

log_and_display ""
print_status "Monitoramento em tempo real - Pressione Ctrl+C para sair"
print_status "Dados sendo salvos em: $LOG_FILE"
log_and_display ""

cleanup() {
    log_and_display ""
    log_and_display "=== FIM DO MONITORAMENTO - $(date) ==="
    echo ""
    echo "Log salvo em: $LOG_FILE"
}

trap cleanup EXIT

counter=0
while true; do
    log_and_display ""
    log_and_display "=== SNAPSHOT #$counter - $(date) ==="
    
    log_and_display "HPA Status:"
    kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
    
    log_and_display ""
    log_and_display "Pods:"
    kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"
    
    log_and_display ""
    log_and_display "CPU Usage:"
    kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || log_and_display "Metrics ainda não disponíveis"
    
    log_and_display ""
    log_and_display "Deployment:"
    kubectl get deployment php-apache -n autoscale-demo | tee -a "$LOG_FILE"
    
    clear
    echo "=== MONITORAMENTO HPA EM TEMPO REAL ==="
    date
    echo ""
    
    echo "HPA Status:"
    kubectl get hpa php-apache-hpa -n autoscale-demo
    echo ""
    
    echo "Pods:"
    kubectl get pods -n autoscale-demo
    echo ""
    
    echo "CPU Usage:"
    kubectl top pod -n autoscale-demo 2>/dev/null || echo "Metrics ainda não disponíveis"
    echo ""
    
    echo "Deployment:"
    kubectl get deployment php-apache -n autoscale-demo
    echo ""
    
    echo "Salvando dados em: $LOG_FILE"
    echo "Snapshot #$counter - Próxima atualização em 5s..."
    
    sleep 5
    counter=$((counter + 1))
done