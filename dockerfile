# Dockerfile Unificado para Detecção de ArUco com RealSense D455
# Baseado no método de compilação do zero para máxima estabilidade.

# Usa a imagem oficial do ROS Noetic com ambiente de desktop completo
FROM osrf/ros:noetic-desktop-full-focal

# --- Configuração de ambiente para evitar prompts interativos ---
ARG DEBIAN_FRONTEND=noninteractive
ENV TZ=America/Sao_Paulo

# --- Instala todas as dependências do sistema e do ROS em um único passo ---
RUN apt-get update && apt-get install -y --no-install-recommends \
    # Ferramentas de sistema e build
    build-essential \
    cmake \
    git \
    usbutils \
    v4l-utils \
    wget \
    # Dependências para compilar librealsense
    libssl-dev \
    libusb-1.0-0-dev \
    pkg-config \
    libgtk-3-dev \
    libglfw3-dev \
    # Dependências Python
    python3-pip \
    python3-opencv \
    python3-yaml \
    # Pacotes ROS essenciais
    ros-noetic-catkin \
    ros-noetic-cv-bridge \
    ros-noetic-ddynamic-reconfigure \
    ros-noetic-image-transport \
    ros-noetic-tf \
    # Ferramentas de visualização e depuração
    ros-noetic-rqt* \
    ros-noetic-rviz \
    ros-noetic-tf2-tools \
    # Limpa o cache do apt para reduzir o tamanho da imagem
    && rm -rf /var/lib/apt/lists/*

# --- Passo 1: Compilar o driver librealsense (SDK) do zero ---
WORKDIR /
# Usando versões conhecidas e estáveis
RUN git clone --depth 1 --branch v2.50.0 https://github.com/IntelRealSense/librealsense.git && \
    cd librealsense && \
    mkdir build && cd build && \
    cmake ../ -DBUILD_EXAMPLES=false -DBUILD_GRAPHICAL_EXAMPLES=false -DCMAKE_BUILD_TYPE=Release && \
    make -j$(nproc) && \
    make install && \
    cd / && \
    rm -rf librealsense

# --- Passo 2: Configurar o workspace do ROS ---
RUN mkdir -p /ros_ws/src
WORKDIR /ros_ws/src

# --- Adiciona os pacotes ROS necessários (RealSense e ArUco) para serem compilados ---
RUN git clone --depth 1 --branch 2.3.2 https://github.com/IntelRealSense/realsense-ros.git
RUN git clone --depth 1 --branch noetic-devel https://github.com/pal-robotics/aruco_ros.git

# --- Cria um pacote para seus scripts e launch files customizados ---
RUN catkin_create_pkg aruco_project rospy sensor_msgs std_msgs tf geometry_msgs

# --- Copia os arquivos do seu projeto para dentro do contêiner ---
WORKDIR /ros_ws/src/aruco_project

# Copia seus scripts para a raiz do pacote ('.') e a pasta launch
COPY aruco_to_fiducial_publisher.py .
COPY launch ./launch/

# --- Dá permissão de execução ao script na raiz do pacote ---
RUN chmod +x ./aruco_to_fiducial_publisher.py

# --- Passo 3: Compila o workspace inteiro (realsense-ros, aruco_ros e seu pacote) ---
WORKDIR /ros_ws
RUN /bin/bash -c "source /opt/ros/noetic/setup.bash && rosdep update && rosdep install --from-paths src --ignore-src -r -y --skip-keys=librealsense2 && catkin_make"

# --- Configura o .bashrc para sourcing automático em terminais interativos ---
RUN echo "source /ros_ws/devel/setup.bash" >> ~/.bashrc

# --- Define o diretório de trabalho final e o comando padrão ---
WORKDIR /ros_ws
CMD ["bash"]
