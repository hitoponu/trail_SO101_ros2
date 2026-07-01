# osrf/ros:jazzy-desktop-full is only published for linux/amd64.
# On Apple Silicon it runs under emulation (qemu); pin the platform so the
# build is explicit instead of relying on the fallback warning.
FROM --platform=linux/amd64 osrf/ros:jazzy-desktop-full

# Use bash so we can `source` the ROS setup scripts during build.
SHELL ["/bin/bash", "-c"]
ENV DEBIAN_FRONTEND=noninteractive

# ---------------------------------------------------------------------------
# System + ROS runtime dependencies for the lerobot_ws packages.
# apt-get update is required first: a fresh image ships without package lists,
# which is why `apt-get install ros-jazzy-...` previously failed with
# "Unable to locate package".
# ---------------------------------------------------------------------------
RUN apt-get update && apt-get install -y --no-install-recommends \
    git curl make sudo xauth nano \
    python3-colcon-common-extensions \
    ros-jazzy-joint-state-publisher \
    ros-jazzy-joint-state-publisher-gui \
    ros-jazzy-xacro \
    ros-jazzy-robot-state-publisher \
    ros-jazzy-ros2-control \
    ros-jazzy-ros2-controllers \
    ros-jazzy-controller-manager \
    ros-jazzy-moveit \
    ros-jazzy-ros-gz \
    ros-jazzy-gz-ros2-control \
    ros-jazzy-teleop-twist-keyboard \
    '~nros-jazzy-rqt*' \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app/
COPY ./lerobot_ws/ /app/lerobot_ws/
COPY ./lerobot-ros/ /app/lerobot-ros/

# ---------------------------------------------------------------------------
# Resolve any remaining rosdep keys (best effort; network to raw.github may be
# flaky) and build the workspace.
# ---------------------------------------------------------------------------
WORKDIR /app/lerobot_ws
RUN source /opt/ros/jazzy/setup.bash \
    && (rosdep update --rosdistro jazzy || echo "rosdep update skipped (offline)") \
    && (rosdep install --from-paths src --ignore-src -r -y || echo "rosdep install: some keys unresolved, continuing") \
    && colcon build --symlink-install

# Source the built workspace automatically in interactive shells.
# install/setup.bash chains the underlay (/opt/ros/jazzy), and docker run also
# sources it via ros_entrypoint.sh, so one line is enough here.
RUN echo "source /app/lerobot_ws/install/setup.bash" >> /root/.bashrc
