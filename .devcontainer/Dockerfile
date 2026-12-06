FROM osrf/ros:jazzy-desktop

ENV DEBIAN_FRONTEND=noninteractive

# Core C++ / ROS 2 dev tools, sudo, Mesa D3D12 (WSLg GPU acceleration), and network tools
RUN apt-get update && apt-get install -y --no-install-recommends \
    sudo \
    bash-completion \
    build-essential cmake gdb git \
    wget curl ca-certificates procps \
    python3-colcon-common-extensions \
    python3-rosdep \
    mesa-utils \
    mesa-vulkan-drivers \
    mesa-va-drivers \
    libgl1 \
    libglx-mesa0 \
    libgl1-mesa-dri \
    libegl-mesa0 \
    vainfo \
    x11-apps \
    fonts-dejavu-core \
    iproute2 \
    net-tools \
    iputils-ping \
    dnsutils \
    traceroute \
    tcpdump \
    netcat-openbsd \
    socat \
    nmap \
    iperf3 \
    mtr-tiny \
    ethtool \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user with sudo privileges (password: pass)
ARG USERNAME=dev
ARG USER_UID=1000
ARG USER_GID=1000

RUN if id -u ubuntu >/dev/null 2>&1; then \
      userdel -r ubuntu || true; \
    fi \
    && if getent group ${USER_GID} >/dev/null 2>&1; then \
      groupdel "$(getent group ${USER_GID} | cut -d: -f1)" || true; \
    fi \
    && groupadd --gid ${USER_GID} ${USERNAME} \
    && useradd --uid ${USER_UID} --gid ${USER_GID} -m -s /bin/bash ${USERNAME} \
    && usermod -aG sudo,video ${USERNAME} \
    && (getent group render >/dev/null && usermod -aG render ${USERNAME} || true) \
    && echo "${USERNAME}:pass" | chpasswd \
    && printf '\nsource /opt/ros/jazzy/setup.bash\nif [ -f /workspaces/ros2-dev/ros2_ws/install/setup.bash ]; then\n  source /workspaces/ros2-dev/ros2_ws/install/setup.bash\nfi\n' >> /home/${USERNAME}/.bashrc \
    && chown ${USERNAME}:${USERNAME} /home/${USERNAME}/.bashrc

COPY --chown=${USERNAME}:${USERNAME} inputrc /home/${USERNAME}/.inputrc

USER ${USERNAME}
WORKDIR /workspaces/ros2-dev
