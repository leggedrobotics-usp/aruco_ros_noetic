#!/bin/bash

# Script para construir e rodar o contêiner de calibração com ferramentas GUI

# Define a trap para limpeza ao pressionar Ctrl+C ou ao sair
trap cleanup INT TERM EXIT

echo "=== Iniciando Setup de Calibração de Câmera ROS ==="

# Habilita encaminhamento X11
echo "Habilitando encaminhamento X11..."
xhost +local:root

# Constrói a imagem Docker
echo "Construindo imagem Docker..."
docker build -t ros_camera_calibration .

# Limpa imagens Docker pendentes (dangling)
echo "Limpando imagens antigas..."
docker image prune --force

# Array para armazenar PIDs dos terminais para limpeza
TERMINAL_PIDS=()

# Função para abrir um novo terminal e executar um comando
open_terminal_tab() {
    local title="$1"
    local command="$2"
    local pid

    if command -v gnome-terminal > /dev/null 2>&1; then
        gnome-terminal --tab --title="$title" -- bash -c "$command; exec bash" &
        pid=$!
        TERMINAL_PIDS+=($pid)
    else
        echo "Aviso: gnome-terminal não encontrado. Tente instalar ou execute os comandos manualmente."
        echo "Comando para '$title': $command"
        return 1
    fi
}

# Função para limpar terminais e contêiner
cleanup() {
    echo ""
    echo "Limpando recursos..."

    # Mata todos os processos de terminal abertos
    for pid in "${TERMINAL_PIDS[@]}"; do
        if kill -0 $pid 2>/dev/null; then
            echo "Fechando terminal com PID: $pid"
            kill $pid 2>/dev/null
        fi
    done

    # Encontra e para o contêiner em execução
    local running_container=$(docker ps -q --filter "ancestor=ros_camera_calibration" | head -n 1)
    if [ ! -z "$running_container" ]; then
        echo "Parando o contêiner: $running_container"
        docker stop $running_container > /dev/null
    fi

    # Limpa encaminhamento X11
    xhost -local:root 2>/dev/null

    echo "Limpeza completa."
    exit 0
}

# Inicia o contêiner principal em um terminal interativo
echo "Iniciando o contêiner principal..."
# Comando roslaunch atualizado para usar Aruco_ros_noetic
MAIN_CONTAINER_CMD="docker run -it --rm --privileged -e DISPLAY=\$DISPLAY -v /tmp/.X11-unix:/tmp/.X11-unix ros_camera_calibration bash -c 'source /ros_ws/devel/setup.bash && roslaunch Aruco_ros_noetic realsense_calibration.launch & echo \"Launch iniciado em background. Pressione Ctrl+C para parar.\"; bash'"
open_terminal_tab "Contêiner Principal" "$MAIN_CONTAINER_CMD"

# Espera o contêiner iniciar
echo "Aguardando o contêiner iniciar..."
sleep 8

# Busca o ID do contêiner
echo "Procurando pelo contêiner em execução..."
CONTAINER_ID=""
for i in {1..15}; do
    CONTAINER_ID=$(docker ps -q --filter "ancestor=ros_camera_calibration" | head -n 1)
    if [ ! -z "$CONTAINER_ID" ]; then
        echo "Contêiner encontrado: $CONTAINER_ID"
        break
    fi
    echo "Tentativa $i/15 - Procurando pelo contêiner..."
    sleep 2
done

if [ -z "$CONTAINER_ID" ]; then
    echo "Erro: Não foi possível encontrar o ID do contêiner em execução."
    cleanup
fi

# Espera o ROS inicializar
echo "Aguardando o ROS inicializar completamente..."
sleep 5

# Abre o rqt_image_view
echo "Abrindo rqt_image_view..."
RQT_IMAGE_CMD="docker exec -it $CONTAINER_ID bash -c 'source /ros_ws/devel/setup.bash && rqt_image_view'"
open_terminal_tab "RQT Image View" "$RQT_IMAGE_CMD"
sleep 2

# Abre o rqt_service_caller
echo "Abrindo rqt_service_caller..."
RQT_SERVICE_CMD="docker exec -it $CONTAINER_ID bash -c 'source /ros_ws/devel/setup.bash && rqt --standalone rqt_service_caller'"
open_terminal_tab "RQT Service Caller" "$RQT_SERVICE_CMD"

echo -e "\n=== Setup Completo ===\n"
echo "Use a aba 'RQT Service Caller' para chamar o serviço /capture_frame e capturar imagens."
echo "Use a aba 'RQT Image View' para visualizar os tópicos /camera/color/image_raw e /calibration/debug_image."
echo "Pressione Ctrl+C neste terminal para encerrar tudo."
echo ""

# Mantém o script em execução para que a função de cleanup funcione
wait
