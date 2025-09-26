#!/bin/bash

set -e

echo "Iniciando Testes de Carga HPA (Versão Melhorada)"
echo "================================================"

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

TIMESTAMP=$(date +"%Y%m%d-%H%M%S")
START_TIME=$(date +%s)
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

log_and_display "=== TESTE DE CARGA HPA MELHORADO - $(date) ==="
log_and_display "Log salvo em: $LOG_FILE"
log_and_display ""

# Variables for test control
TEST_DURATION=${TEST_DURATION:-180}
CONCURRENT_REQUESTS=${CONCURRENT_REQUESTS:-5}
FIBONACCI_N=${FIBONACCI_N:-35}

print_status "Configuração do teste:"
log_and_display "  - Duração: ${TEST_DURATION}s"
log_and_display "  - Requisições concorrentes: ${CONCURRENT_REQUESTS}"
log_and_display "  - Fibonacci N: ${FIBONACCI_N}"
log_and_display ""

# Check if application is available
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

# Port forward functions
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

# Improved cleanup function
cleanup() {
    print_status "Limpando recursos..."
    
    # Stop load test processes
    if [ ! -z "$LOAD_TEST_PID" ]; then
        print_status "Parando teste de carga..."
        kill $LOAD_TEST_PID 2>/dev/null || true
        wait $LOAD_TEST_PID 2>/dev/null || true
    fi
    
    # Stop monitoring
    if [ ! -z "$MONITOR_PID" ]; then
        print_status "Parando monitoramento..."
        kill $MONITOR_PID 2>/dev/null || true
        wait $MONITOR_PID 2>/dev/null || true
    fi
    
    stop_port_forward
    
    log_and_display ""
    log_and_display "=== TESTE FINALIZADO - $(date) ==="
    print_status "Status final do HPA:"
    kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
    print_status "Status final dos pods:"
    kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"
    kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || true
    
    print_success "Log salvo em: $LOG_FILE"
}

# Set up signal handlers for graceful shutdown
trap cleanup EXIT INT TERM

if ! start_port_forward; then
    exit 1
fi

# Wait for application to be ready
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

# Display initial status
log_and_display ""
print_status "Status inicial:"
kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"
kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || print_warning "Metrics ainda não disponíveis"

log_and_display ""
print_status "Iniciando teste de carga melhorado..."
print_warning "Este teste irá executar por ${TEST_DURATION} segundos"
print_status "Monitoramento em tempo real iniciado..."

log_and_display ""
log_and_display "Pressione Ctrl+C para parar o teste"
log_and_display ""

# Improved load test with better distribution
run_improved_load_test() {
    local duration=$TEST_DURATION
    local start_time=$(date +%s)
    local end_time=$((start_time + duration))
    
    log_and_display "Iniciando requisições de carga distribuída..."
    
    # Create controlled load to avoid fork errors
    local batch_count=0
    while [ $(date +%s) -lt $end_time ]; do
        # Create a batch of requests
        for i in $(seq 1 $CONCURRENT_REQUESTS); do
            # Vary the load to better test load balancing
            local n_value=$((FIBONACCI_N + (i % 5)))
            curl -s -H "Connection: close" "http://localhost:8080/?n=${n_value}" > /dev/null &
        done
        
        batch_count=$((batch_count + 1))
        if [ $((batch_count % 3)) -eq 0 ]; then
            wait
        fi
        
        sleep 0.5
        if [ -f "/tmp/stop_load_test" ]; then
            break
        fi
    done
    
    wait
    log_and_display "Requisições de carga finalizadas às $(date)"
}

# Enhanced monitoring function
monitor_hpa() {
    local counter=0
    while true; do
        if [ $((counter % 2)) -eq 0 ]; then
            log_and_display ""
            log_and_display "=== SNAPSHOT $(date) ==="
            kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
            kubectl get pods -n autoscale-demo -o wide | tee -a "$LOG_FILE"
            kubectl top pod -n autoscale-demo 2>/dev/null | tee -a "$LOG_FILE" || echo "Metrics não disponíveis" | tee -a "$LOG_FILE"
            
            log_and_display "=== ANÁLISE DE DISTRIBUIÇÃO DE CARGA ==="
            kubectl top pod -n autoscale-demo --no-headers 2>/dev/null | while read line; do
                pod_name=$(echo $line | awk '{print $1}')
                cpu_usage=$(echo $line | awk '{print $2}')
                log_and_display "Pod $pod_name: CPU $cpu_usage"
            done | tee -a "$LOG_FILE" || true
        fi
        
        clear
        echo "=== MONITORAMENTO HPA EM TEMPO REAL (MELHORADO) ==="
        date
        echo "Teste executando por: $(( $(date +%s) - START_TIME )) segundos"
        echo ""
        
        kubectl get hpa php-apache-hpa -n autoscale-demo
        echo ""
        
        print_status "Pods:"
        kubectl get pods -n autoscale-demo
        echo ""
        
        print_status "Uso de CPU/Memória dos pods:"
        kubectl top pod -n autoscale-demo 2>/dev/null || echo "Metrics ainda não disponíveis"
        echo ""
        
        echo "Log sendo salvo em: $LOG_FILE"
        echo "Pressione Ctrl+C para finalizar"
        
        sleep 5
        counter=$((counter + 1))
    done
}

# Start monitoring in background
monitor_hpa &
MONITOR_PID=$!

# Run the improved load test in background
run_improved_load_test &
LOAD_TEST_PID=$!

# Wait for load test to complete
wait $LOAD_TEST_PID

print_success "Teste de carga concluído com sucesso!"

# Final summary
log_and_display ""
print_status "=== RESUMO FINAL ==="
log_and_display "Teste executado por: ${TEST_DURATION} segundos"
log_and_display "Requisições concorrentes: ${CONCURRENT_REQUESTS}"
log_and_display "Fibonacci N usado: ${FIBONACCI_N}"
log_and_display ""

print_status "Status final:"
kubectl get hpa php-apache-hpa -n autoscale-demo | tee -a "$LOG_FILE"
kubectl get pods -n autoscale-demo | tee -a "$LOG_FILE"

log_and_display ""
print_status "Para executar novos testes:"
log_and_display "   TEST_DURATION=300 CONCURRENT_REQUESTS=30 ./scripts/load-test.sh"
log_and_display ""
print_status "Para limpar recursos:"
log_and_display "   ./scripts/cleanup.sh"