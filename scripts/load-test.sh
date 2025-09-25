#!/bin/bash

set -e

echo "Iniciando Testes de Carga HPA"
echo "============================="

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
LOG_DIR="logs"
LOG_FILE="$LOG_DIR/load-test-$TIMESTAMP.log"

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

print_warning() {
    log_and_display "${YELLOW}[WARNING]${NC} $1"
}

print_error() {
    log_and_display "${RED}[ERROR]${NC} $1"
}

log_and_display "=== TESTE DE CARGA HPA - $(date) ==="
log_and_display "Log salvo em: $LOG_FILE"
log_and_display ""

print_status "Verificando se aplicação está disponível..."
if ! kubectl get deployment php-apache -n autoscale-demo &> /dev/null; then
    print_error "Aplicação não encontrada. Execute ./scripts/deploy.sh primeiro."
    exit 1
fi

if ! kubectl get hpa php-apache-hpa -n autoscale-demo &> /dev/null; then
    print_error "HPA não encontrado. Execute ./scripts/deploy.sh primeiro."
    exit 1
fi

print_success "Aplicação e HPA encontrados!"

start_port_forward() {
    print_status "Iniciando port-forward..."
    kubectl port-forward service/php-apache 8080:80 -n autoscale-demo &
    PORT_FORWARD_PID=$!
    sleep 3
    
    if ps -p $PORT_FORWARD_PID > /dev/null; then
        print_success "Port-forward ativo na porta 8080"
        return 0
    else
        print_error "Falha ao iniciar port-forward"
        return 1
    fi
}

stop_port_forward() {
    if [ ! -z "$PORT_FORWARD_PID" ]; then
        print_status "Parando port-forward..."
        kill $PORT_FORWARD_PID 2>/dev/null || true
        wait $PORT_FORWARD_PID 2>/dev/null || true
    fi
}

cleanup() {
    print_status "Limpando recursos..."
    stop_port_forward
    if [ ! -z "$MONITOR_PID" ]; then
        kill $MONITOR_PID 2>/dev/null || true
    fi
    log_and_display ""
    log_and_display "=== FIM DO TESTE - $(date) ==="
}

trap cleanup EXIT

if ! start_port_forward; then
    exit 1
fi

wait_for_app() {
    print_status "Aguardando aplicação ficar disponível..."
    for i in {1..30}; do
        if curl -s http://localhost:8080/?n=10 > /dev/null 2>&1; then
            print_success "Aplicação respondendo!"
            return 0
        fi
        echo -n "."
        sleep 2
    done
    print_error "Aplicação não respondeu após 60 segundos"
    return 1
}

if ! wait_for_app; then
    exit 1
fi

log_and_display ""
print_status "Status inicial:"
kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"

kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_warning "Metrics ainda não disponíveis"

log_and_display ""
print_status "Iniciando teste de carga..."
print_warning "Este teste irá executar por 3 minutos"
print_status "Monitoramento em tempo real iniciado..."

log_and_display ""
log_and_display "Pressione Ctrl+C para parar o teste"
log_and_display ""

run_load_test() {
    local duration=180
    local start_time=$(date +%s)
    local end_time=$((start_time + duration))
    
    log_and_display "Iniciando requisições de carga..."
    
    while [ $(date +%s) -lt $end_time ]; do
        for i in {1..10}; do
            curl -s "http://localhost:8080/?n=${FIBONACCI_HEAVY:-40}" > /dev/null &
        done
        sleep 0.5
    done
    
    wait
    log_and_display "Requisições de carga finalizadas."
}

monitor_hpa() {
    local counter=0
    while true; do
        if [ $((counter % 2)) -eq 0 ]; then
            log_and_display ""
            log_and_display "=== SNAPSHOT $(date) ==="
            kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
            kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"
            kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || echo "Metrics não disponíveis" | tee -a "$LOG_FILE"
        fi
        
        clear
        echo "=== MONITORAMENTO HPA EM TEMPO REAL ==="
        date
        echo ""
        
        kubectl get hpa php-apache-hpa -n autoscale-demo
        echo ""
        
        print_status "Pods:"
        kubectl get pods -n autoscale-demo
        echo ""
        
        print_status "Uso de CPU dos pods:"
        kubectl top pod -n autoscale-demo 2>/dev/null || echo "Metrics ainda não disponíveis"
        echo ""
        
        echo "Log sendo salvo em: $LOG_FILE"
        
        sleep 5
        counter=$((counter + 1))
    done
}

monitor_hpa &
MONITOR_PID=$!

run_load_test

print_success "Teste de carga concluído!"
log_and_display ""
print_status "Status final:"
kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"

log_and_display ""
print_status "Resultados salvos em: $LOG_FILE"
log_and_display ""
print_status "Para executar novos testes:"
log_and_display "   ./scripts/load-test.sh"
log_and_display ""
print_status "Para limpar recursos:"
log_and_display "   ./scripts/cleanup.sh"