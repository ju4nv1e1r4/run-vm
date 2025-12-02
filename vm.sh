#!/bin/bash

# ================= CONFIGURAÇÕES =================
# Preencha com os dados da sua VM
VM_NAME="nome-da-sua-vm"     # Ex: dev-machine
ZONE="us-central1-a"         # Ex: us-central1-a
PROJECT="seu-id-do-projeto"  # ID do projeto no GCP
# =================================================

# Cores para output
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

function check_auth() {
    # Verifica se o gcloud está autenticado, senão tenta logar
    if ! gcloud auth list --filter=status:ACTIVE --format="value(account)" | grep -q "@"; then
        echo -e "${YELLOW}Não autenticado no gcloud. Iniciando login...${NC}"
        gcloud auth login
        gcloud config set project $PROJECT
    fi
}

function get_status() {
    gcloud compute instances describe $VM_NAME --zone=$ZONE --format="value(status)" 2>/dev/null
}

function get_ip() {
    gcloud compute instances describe $VM_NAME --zone=$ZONE --format='get(networkInterfaces[0].accessConfigs[0].natIP)' 2>/dev/null
}

function start_vm() {
    STATUS=$(get_status)
    if [ "$STATUS" == "RUNNING" ]; then
        IP=$(get_ip)
        echo -e "${GREEN}A VM '$VM_NAME' já está rodando no IP: $IP ${NC}"
    else
        echo -e "${YELLOW}Iniciando a VM '$VM_NAME'... (Isso pode levar alguns segundos)${NC}"
        gcloud compute instances start $VM_NAME --zone=$ZONE
        
        # Espera pegar IP
        sleep 5
        IP=$(get_ip)
        echo -e "${GREEN}VM iniciada com sucesso! IP Externo: $IP ${NC}"
        
        # Atualiza a config SSH para o VS Code pegar o IP novo (caso não seja estático)
        echo -e "Atualizando configurações SSH locais..."
        gcloud compute config-ssh --quiet
    fi
}

function stop_vm() {
    STATUS=$(get_status)
    if [ "$STATUS" == "TERMINATED" ]; then
        echo -e "${GREEN}A VM '$VM_NAME' já está parada.${NC}"
    else
        echo -e "${YELLOW}Parando a VM '$VM_NAME'...${NC}"
        gcloud compute instances stop $VM_NAME --zone=$ZONE
        echo -e "${GREEN}VM parada com sucesso. Custos de computação pausados.${NC}"
    fi
}

function ssh_vm() {
    STATUS=$(get_status)
    if [ "$STATUS" != "RUNNING" ]; then
        echo -e "${RED}A VM não está rodando. Iniciando primeiro...${NC}"
        start_vm
    fi
    echo -e "${GREEN}Conectando via SSH...${NC}"
    gcloud compute ssh $VM_NAME --zone=$ZONE
}

# Lógica principal dos argumentos
check_auth

case "$1" in
    start)
        start_vm
        ;;
    stop)
        stop_vm
        ;;
    restart)
        stop_vm
        start_vm
        ;;
    ssh)
        ssh_vm
        ;;
    status)
        STATUS=$(get_status)
        IP=$(get_ip)
        if [ "$STATUS" == "RUNNING" ]; then
            echo -e "Status: ${GREEN}$STATUS${NC} | IP: $IP"
        else
            echo -e "Status: ${RED}$STATUS${NC}"
        fi
        ;;
    *)
        echo "Uso: $0 {start|stop|restart|ssh|status}"
        exit 1
        ;;
esac
