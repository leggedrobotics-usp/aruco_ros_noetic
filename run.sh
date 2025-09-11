#!/bin/bash

# Script para construir e rodar o ambiente de detecção de ArUco com RealSense.

# Define um nome fixo para o nosso contêiner de detecção.
CONTAINER_NAME="ros_aruco_container"
IMAGE_NAME="ros_aruco_detection"

# Define uma função para lidar com a limpeza quando o script é interrompido.
cleanup() {
    echo ""
    echo "--- Limpando recursos ---"
    
    echo "Parando e removendo o contêiner: $CONTAINER_NAME"
    # O '|| true' previne erros se o contêiner não existir.
    docker stop $CONTAINER_NAME > /dev/null 2>&1 || true
    docker rm $CONTAINER_NAME > /dev/null 2>&1 || true

    # Limpa as regras de encaminhamento X11.
    xhost -local:root 2>/dev/null

    echo "Limpeza completa."
    # Sai do script de forma limpa.
    exit 0
}

# Define a trap para chamar a função cleanup nos sinais de saída.
trap cleanup INT TERM EXIT

# --- Execução Principal do Script ---
echo "=== Iniciando Setup de Detecção de ArUco com ROS ==="

# 1. Habilita o encaminhamento X11 para aplicações GUI do contêiner.
echo "Habilitando encaminhamento X11..."
xhost +local:root

# 2. Constrói a imagem Docker.
#    Use --no-cache na primeira vez ou se alterar o Dockerfile.
echo "Construindo imagem Docker..."
docker build -t $IMAGE_NAME .

# 3. Garante que qualquer contêiner antigo com o mesmo nome seja removido.
echo "Removendo contêiner antigo (se existir)..."
docker stop $CONTAINER_NAME > /dev/null 2>&1 || true
docker rm $CONTAINER_NAME > /dev/null 2>&1 || true

# 4. Inicia o contêiner persistente em background.
echo "Iniciando o contêiner principal em background..."
docker run -d \
    --name $CONTAINER_NAME \
    --privileged \
    -e DISPLAY=$DISPLAY \
    -v /tmp/.X11-unix:/tmp/.X11-unix \
    # Mapeia a pasta 'calib' local para dentro do contêiner, onde o launch file espera encontrá-la.
    -v "$(pwd)/calib:/ros_ws/src/aruco_project/calib" \
    $IMAGE_NAME \
    tail -f /dev/null # Comando que mantém o contêiner vivo.

echo "Aguardando o contêiner inicializar..."
sleep 5

# 5. Define os comandos a serem executados nos novos terminais.
ROS_LAUNCH_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && roslaunch aruco_project full_aruco_pipeline.launch'"
RQT_IMAGE_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && rqt_image_view'"
ARUCO_TOPIC_CMD="docker exec -it $CONTAINER_NAME bash -c 'source /ros_ws/devel/setup.bash && rostopic echo /aruco_marker_publisher/markers'"

# 6. Abre os terminais de controle.
echo "Abrindo terminais de controle..."

# O '; exec bash' é crucial para manter a aba aberta se o comando principal sair.
gnome-terminal --tab --title="ROS Launch + RViz" -- bash -c "$ROS_LAUNCH_CMD; exec bash"
sleep 2
gnome-terminal --tab --title="RQT Image View" -- bash -c "$RQT_IMAGE_CMD; exec bash"
sleep 2
gnome-terminal --tab --title="ArUco Pose Data" -- bash -c "$ARUCO_TOPIC_CMD; exec bash"

# --- Passo Final: Manter o script principal vivo ---
echo -e "\n=== Setup Completo ===\n"
echo "Todas as janelas de controle foram lançadas."
echo "O RViz deve abrir automaticamente a partir da primeira aba."
echo "Use a terceira aba para ver os dados de pose dos marcadores."
echo "Pressione Ctrl+C NESTE terminal para parar o contêiner e limpar tudo."
echo ""

# Este loop mantém o script vivo até que Ctrl+C seja pressionado.
while true; do
    sleep 1
done
