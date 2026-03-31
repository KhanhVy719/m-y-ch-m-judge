#!/bin/bash
# ============================================================
# VNOJ Judge Server Auto-Setup Script
# Chạy trên Ubuntu 20.04/22.04 với quyền root
# Usage: bash setup_judge.sh <BRIDGE_HOST> <JUDGE_KEY>
# ============================================================

set -e

BRIDGE_HOST="${1:-}"
JUDGE_KEY="${2:-}"

# ---- Kiểm tra tham số ----
if [ -z "$BRIDGE_HOST" ] || [ -z "$JUDGE_KEY" ]; then
    echo ""
    echo "Usage: bash setup_judge.sh <BRIDGE_HOST> <JUDGE_KEY>"
    echo ""
    echo "  BRIDGE_HOST : IP hoặc hostname của máy chạy VNOJ site"
    echo "                (VD: 123.45.67.89 hoặc vnoj.example.com)"
    echo "  JUDGE_KEY   : Authentication key từ Admin Panel"
    echo "                (http://<BRIDGE_HOST>/admin/judge/judge/add/)"
    echo ""
    exit 1
fi

BRIDGE_PORT=9999
JUDGE_ID="judge-1"
JUDGE_DIR="/opt/dmoj-judge"
VENV_DIR="$JUDGE_DIR/venv"
PROBLEMS_DIR="$JUDGE_DIR/problems"
CONFIG_FILE="$JUDGE_DIR/judge.yml"

echo "======================================================"
echo " VNOJ Judge Server Setup"
echo " Bridge: $BRIDGE_HOST:$BRIDGE_PORT"
echo " Judge ID: $JUDGE_ID"
echo "======================================================"

# ---- 1. Cập nhật hệ thống ----
echo "[1/7] Cập nhật hệ thống..."
apt-get update -qq
apt-get upgrade -y -qq

# ---- 2. Cài các ngôn ngữ lập trình ----
echo "[2/7] Cài ngôn ngữ lập trình..."
apt-get install -y -qq \
    python3 python3-pip python3-dev python3-venv \
    gcc g++ \
    openjdk-17-jdk \
    libseccomp-dev \
    git curl wget \
    build-essential \
    libssl-dev libffi-dev

# Cài PyPy3
if ! command -v pypy3 &>/dev/null; then
    echo "  → Cài PyPy3..."
    PYPY_URL="https://downloads.python.org/pypy/pypy3.10-v7.3.15-linux64.tar.bz2"
    wget -q "$PYPY_URL" -O /tmp/pypy3.tar.bz2
    tar -xjf /tmp/pypy3.tar.bz2 -C /opt/
    PYPY_DIR=$(ls -d /opt/pypy3* | head -1)
    ln -sf "$PYPY_DIR/bin/pypy3" /usr/local/bin/pypy3
    rm /tmp/pypy3.tar.bz2
    echo "  → PyPy3 đã cài tại: $PYPY_DIR"
fi

# ---- 3. Tạo thư mục ----
echo "[3/7] Tạo thư mục..."
mkdir -p "$JUDGE_DIR" "$PROBLEMS_DIR"

# ---- 4. Cài dmoj-judge ----
echo "[4/7] Cài dmoj-judge..."
python3 -m venv "$VENV_DIR"
source "$VENV_DIR/bin/activate"
pip install --upgrade pip -q
pip install dmoj -q
deactivate

# Kiểm tra version
DMOJ_VERSION=$("$VENV_DIR/bin/dmoj-judge" --version 2>/dev/null || echo "installed")
echo "  → dmoj-judge: $DMOJ_VERSION"

# ---- 5. Tạo file config ----
echo "[5/7] Tạo config..."

# Detect các runtime có sẵn
GCC_PATH=$(which gcc || echo "")
GPP_PATH=$(which g++ || echo "")
PYTHON3_PATH=$(which python3 || echo "")
JAVA_PATH=$(which java || echo "")
PYPY3_PATH=$(which pypy3 || echo "")

cat > "$CONFIG_FILE" << EOF
id: $JUDGE_ID
key: $JUDGE_KEY

problem_storage_globs:
  - $PROBLEMS_DIR/*

# Giới hạn bộ nhớ mặc định (MB)
# memory_limit: 256

runtime:
EOF

[ -n "$GCC_PATH" ]     && echo "  gcc:     $GCC_PATH" >> "$CONFIG_FILE"
[ -n "$GPP_PATH" ]     && echo "  gpp:     $GPP_PATH" >> "$CONFIG_FILE"
[ -n "$PYTHON3_PATH" ] && echo "  python3: $PYTHON3_PATH" >> "$CONFIG_FILE"
[ -n "$JAVA_PATH" ]    && echo "  java:    $JAVA_PATH" >> "$CONFIG_FILE"
[ -n "$PYPY3_PATH" ]   && echo "  pypy3:   $PYPY3_PATH" >> "$CONFIG_FILE"

echo ""
echo "  Config đã tạo tại: $CONFIG_FILE"
cat "$CONFIG_FILE"

# ---- 6. Tạo systemd service ----
echo ""
echo "[6/7] Tạo systemd service..."

cat > /etc/systemd/system/dmoj-judge.service << EOF
[Unit]
Description=DMOJ Judge Server
After=network.target
Wants=network-online.target

[Service]
Type=simple
User=root
WorkingDirectory=$JUDGE_DIR
Environment="PATH=$VENV_DIR/bin:/usr/local/bin:/usr/bin:/bin"
ExecStart=$VENV_DIR/bin/dmoj-judge -c $CONFIG_FILE --host $BRIDGE_HOST --port $BRIDGE_PORT
Restart=always
RestartSec=10
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=multi-user.target
EOF

systemctl daemon-reload
systemctl enable dmoj-judge

# ---- 7. Khởi động ----
echo "[7/7] Khởi động judge..."
systemctl start dmoj-judge
sleep 3

STATUS=$(systemctl is-active dmoj-judge)
if [ "$STATUS" = "active" ]; then
    echo ""
    echo "======================================================"
    echo " ✅ Judge server đang chạy!"
    echo "======================================================"
    echo ""
    echo " Xem logs: journalctl -u dmoj-judge -f"
    echo " Dừng:     systemctl stop dmoj-judge"
    echo " Restart:  systemctl restart dmoj-judge"
    echo ""
    echo " Vào Admin Panel để kiểm tra judge online:"
    echo " http://$BRIDGE_HOST/admin/judge/judge/"
    echo ""
else
    echo ""
    echo "======================================================"
    echo " ❌ Judge chưa chạy! Xem logs để debug:"
    echo " journalctl -u dmoj-judge -n 50"
    echo "======================================================"
    journalctl -u dmoj-judge -n 30 --no-pager
fi
