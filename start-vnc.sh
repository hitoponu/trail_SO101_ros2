#!/usr/bin/env bash
# Launch a virtual X server (TigerVNC) with software OpenGL, a window manager,
# and a noVNC web bridge. Rendering happens inside the container via Mesa
# llvmpipe, so rviz2 / Gazebo work without a real GPU or XQuartz.
set -e

: "${VNC_DISPLAY:=:1}"
: "${VNC_PORT:=5901}"
: "${NOVNC_PORT:=6080}"
: "${VNC_GEOMETRY:=1440x900}"
: "${VNC_DEPTH:=24}"
: "${VNC_PASSWORD:=lerobot}"

export DISPLAY="${VNC_DISPLAY}"
export LIBGL_ALWAYS_SOFTWARE=1
export GALLIUM_DRIVER=llvmpipe

dnum="${VNC_DISPLAY#:}"
rm -f "/tmp/.X11-unix/X${dnum}" "/tmp/.X${dnum}-lock" 2>/dev/null || true
mkdir -p /var/log

# VNC password (macOS Screen Sharing / Apple's VNC client requires VncAuth;
# it does not support the "None" security type). noVNC uses the same password.
mkdir -p /root/.vnc
echo "${VNC_PASSWORD}" | vncpasswd -f > /root/.vnc/passwd
chmod 600 /root/.vnc/passwd

# 1) Virtual X server + VNC (GLX via llvmpipe), password-authenticated.
Xvnc "${VNC_DISPLAY}" -geometry "${VNC_GEOMETRY}" -depth "${VNC_DEPTH}" \
     -rfbport "${VNC_PORT}" -SecurityTypes VncAuth -PasswordFile /root/.vnc/passwd \
     -AlwaysShared -desktop lerobot_ws >/var/log/xvnc.log 2>&1 &

# Wait for the X server to accept connections.
for _ in $(seq 1 40); do
  xdpyinfo -display "${VNC_DISPLAY}" >/dev/null 2>&1 && break
  sleep 0.5
done
xhost + >/dev/null 2>&1 || true

# 2) Lightweight window manager.
fluxbox >/var/log/fluxbox.log 2>&1 &

# 3) noVNC web client (browser -> websockify -> VNC).
websockify --web=/usr/share/novnc/ "${NOVNC_PORT}" "localhost:${VNC_PORT}" \
     >/var/log/websockify.log 2>&1 &

echo "========================================================"
echo " noVNC (browser): http://localhost:${NOVNC_PORT}/vnc.html"
echo " VNC (Screen Sharing): vnc://localhost:${VNC_PORT}"
echo " Password: ${VNC_PASSWORD}"
echo " Open a terminal in the desktop (right-click) and run:"
echo "   ros2 launch lerobot_description so101_display.launch.py"
echo "========================================================"

# Keep the container in the foreground and surface logs.
exec tail -F /var/log/xvnc.log /var/log/websockify.log
