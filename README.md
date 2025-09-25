# Kubernetes HPA Demo

Demonstração prática do Horizontal Pod Autoscaler (HPA) com aplicação PHP.

## Pré-requisitos

- Kubernetes cluster rodando
- kubectl configurado
- Metrics-server habilitado

## Estrutura do Projeto

```
k8s-hpa-php/
├── README.md
├── config.env              # Configurações do ambiente
├── k8s/                    # Arquivos Kubernetes
│   ├── namespace.yaml      # Namespace da aplicação
│   ├── deployment.yaml     # Deployment da aplicação PHP
│   ├── service.yaml        # Service para exposição
│   ├── hpa.yaml           # Configuração do HPA
│   ├── hpa-enhanced.yaml  # HPA avançado (múltiplas métricas)
│   └── php-configmap.yaml # ConfigMap com código PHP
├── scripts/               # Scripts de automação
│   ├── deploy.sh         # Deploy automatizado
│   ├── load-test.sh      # Testes de carga (salva logs)
│   ├── monitor.sh        # Monitoramento (salva logs)
│   ├── health-check.sh   # Verificação de saúde (salva logs)
│   ├── simple-test.sh    # Teste simples
│   └── cleanup.sh        # Limpeza
├── logs/                  # Logs automáticos dos testes
│   ├── load-test-YYYYMMDD-HHMMSS.log
│   ├── monitor-YYYYMMDD-HHMMSS.log
│   └── health-check-YYYYMMDD-HHMMSS.log
└── results/
    └── scaling-behavior.md # Template de resultados
```

## Setup Rápido

### 1. Deploy Automatizado (Recomendado)

**IMPORTANTE**: Execute todos os scripts do diretório raiz do projeto!

```bash
# Certifique-se de estar no diretório raiz
cd k8s-hpa-php

# Execute o deploy
./scripts/deploy.sh
```

### 2. Deploy Manual

```bash
# Criar namespace
kubectl apply -f k8s/namespace.yaml

# Aplicar ConfigMap
kubectl apply -f k8s/php-configmap.yaml

# Deploy da aplicação
kubectl apply -f k8s/deployment.yaml

# Criar service
kubectl apply -f k8s/service.yaml

# Configurar HPA
kubectl apply -f k8s/hpa.yaml

# Verificar status
kubectl get all -n autoscale-demo
```

### 3. Configurar Metrics-server (se necessário)

```bash
# Para Minikube
minikube addons enable metrics-server

# Para outros clusters
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
```

## Testando o HPA

### 1. Verificar Status Inicial

```bash
kubectl get hpa -n autoscale-demo
kubectl get pods -n autoscale-demo
```

### 2. Teste Simples

```bash
./scripts/simple-test.sh
```

### 3. Teste de Carga Completo

```bash
./scripts/load-test.sh
```

### 4. Monitoramento em Tempo Real

```bash
./scripts/monitor.sh
```

## Acesso à Aplicação

```bash
# Port-forward
kubectl port-forward service/php-apache 8080:80 -n autoscale-demo

# Testar no navegador
http://localhost:8080/?n=35
```

## Configuração do HPA

- **Min Replicas**: 2
- **Max Replicas**: 10
- **CPU Target**: 60%
- **Aplicação**: PHP com cálculo de Fibonacci

## Parâmetros de Teste

| Parâmetro | Complexidade | CPU Esperado |
|-----------|--------------|--------------|
| n=10      | Muito baixa  | < 20%        |
| n=25      | Baixa        | 20-40%       |
| n=35      | Média        | 40-70%       |
| n=40      | Alta         | > 70%        |

## Verificação de Saúde

```bash
./scripts/health-check.sh
```

## Limpeza

```bash
./scripts/cleanup.sh
```

## Variáveis de Ambiente

```bash
# Carregar configurações
source config.env

# Configurações disponíveis:
# NAMESPACE=autoscale-demo
# APP_NAME=php-apache
# HPA_MIN_REPLICAS=2
# HPA_MAX_REPLICAS=10
# HPA_CPU_TARGET=60
# PORT_FORWARD=8080
# FIBONACCI_LIGHT=30
# FIBONACCI_MEDIUM=35
# FIBONACCI_HEAVY=40
```

## Troubleshooting

### HPA não está escalando

1. Verificar se metrics-server está rodando:
   ```bash
   kubectl get pods -n kube-system | grep metrics
   ```

2. Verificar se aplicação tem resource requests definidos:
   ```bash
   kubectl describe deployment php-apache -n autoscale-demo
   ```

3. Verificar métricas dos pods:
   ```bash
   kubectl top pods -n autoscale-demo
   ```

### Aplicação não responde

1. Verificar status dos pods:
   ```bash
   kubectl get pods -n autoscale-demo
   kubectl logs -l app=php-apache -n autoscale-demo
   ```

2. Verificar service:
   ```bash
   kubectl get svc -n autoscale-demo
   ```

### Port-forward não funciona

1. Verificar se service existe:
   ```bash
   kubectl get svc php-apache -n autoscale-demo
   ```

2. Verificar se pods estão ready:
   ```bash
   kubectl get pods -n autoscale-demo
   ```

## Scripts Disponíveis

- `deploy.sh`: Deploy completo da aplicação
- `load-test.sh`: Executa teste de carga por 3 minutos (**salva logs automaticamente**)
- `monitor.sh`: Monitoramento contínuo do HPA (**salva logs automaticamente**)
- `health-check.sh`: Verifica saúde de todos os componentes (**salva logs automaticamente**)
- `simple-test.sh`: Teste rápido da aplicação
- `cleanup.sh`: Remove todos os recursos criados

### Logs Automáticos

Os scripts principais agora salvam logs automaticamente em `logs/`:

```bash
# Executar teste - logs salvos automaticamente
./scripts/load-test.sh
# Arquivo: logs/load-test-20241225-143022.log

# Monitorar HPA - logs salvos automaticamente  
./scripts/monitor.sh
# Arquivo: logs/monitor-20241225-143022.log

# Health check - logs salvos automaticamente
./scripts/health-check.sh
# Arquivo: logs/health-check-20241225-143022.log
```

## Observações

- O HPA pode levar 30-60 segundos para detectar mudanças de CPU
- Scale up: ~30 segundos
- Scale down: ~5 minutos (padrão do Kubernetes)
- Métricas são coletadas a cada 15 segundos
- Para melhor observação, mantenha carga constante por pelo menos 2 minutos