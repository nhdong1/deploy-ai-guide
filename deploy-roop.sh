#!/bin/bash
# =============================================================================
# Roop Face Swap + Automatic1111 Stable Diffusion WebUI Deployment Script
# =============================================================================
# This script sets up a complete environment for AI face swapping using Roop
# integrated with Automatic1111's Stable Diffusion WebUI
# =============================================================================

set -e

# Configuration
INSTALL_DIR="${INSTALL_DIR:-$HOME/stable-diffusion-webui}"
ROOP_REPO="https://github.com/s0md3v/sd-webui-roop.git"
A1111_REPO="https://github.com/AUTOMATIC1111/stable-diffusion-webui.git"
MODELS_DIR="$INSTALL_DIR/models"
EXTENSIONS_DIR="$INSTALL_DIR/extensions"

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

log_info() { echo -e "${BLUE}[INFO]${NC} $1"; }
log_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
log_warn() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
log_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# =============================================================================
# System Check
# =============================================================================
check_system() {
    log_info "Checking system requirements..."

    # Check Python version
    if command -v python3 &> /dev/null; then
        PYTHON_VERSION=$(python3 --version 2>&1 | awk '{print $2}')
        log_info "Python version: $PYTHON_VERSION"
    else
        log_error "Python 3 is required but not installed."
        exit 1
    fi

    # Check Git
    if ! command -v git &> /dev/null; then
        log_error "Git is required but not installed."
        exit 1
    fi

    # Check for NVIDIA GPU (optional but recommended)
    if command -v nvidia-smi &> /dev/null; then
        log_success "NVIDIA GPU detected"
        nvidia-smi --query-gpu=name,memory.total --format=csv,noheader
    else
        log_warn "No NVIDIA GPU detected. CPU mode will be used (slower)."
    fi

    # Check disk space (need at least 20GB)
    AVAILABLE_SPACE=$(df -BG "$HOME" | awk 'NR==2 {print $4}' | sed 's/G//')
    if [ "$AVAILABLE_SPACE" -lt 20 ]; then
        log_warn "Less than 20GB available. Recommended: 50GB+"
    fi
}

# =============================================================================
# Install System Dependencies
# =============================================================================
install_dependencies() {
    log_info "Installing system dependencies..."

    if [ -f /etc/debian_version ]; then
        # Debian/Ubuntu
        sudo apt-get update
        sudo apt-get install -y \
            wget \
            git \
            python3 \
            python3-venv \
            python3-pip \
            libgl1-mesa-glx \
            libglib2.0-0 \
            libsm6 \
            libxext6 \
            libxrender-dev \
            ffmpeg \
            libavcodec-extra
    elif [ -f /etc/redhat-release ]; then
        # CentOS/RHEL/Fedora
        sudo dnf install -y \
            wget \
            git \
            python3 \
            python3-pip \
            mesa-libGL \
            glib2 \
            libSM \
            libXext \
            libXrender \
            ffmpeg
    else
        log_warn "Unknown OS. Please install dependencies manually."
    fi

    log_success "System dependencies installed"
}

# =============================================================================
# Install Automatic1111 WebUI
# =============================================================================
install_a1111() {
    log_info "Installing Automatic1111 Stable Diffusion WebUI..."

    if [ -d "$INSTALL_DIR" ]; then
        log_warn "Installation directory exists. Updating..."
        cd "$INSTALL_DIR"
        git pull
    else
        git clone "$A1111_REPO" "$INSTALL_DIR"
        cd "$INSTALL_DIR"
    fi

    # Create virtual environment
    if [ ! -d "venv" ]; then
        python3 -m venv venv
    fi

    # Activate venv and install requirements
    source venv/bin/activate
    pip install --upgrade pip
    pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118

    log_success "Automatic1111 WebUI installed"
}

# =============================================================================
# Install Roop Extension
# =============================================================================
install_roop() {
    log_info "Installing Roop extension..."

    cd "$INSTALL_DIR"
    mkdir -p "$EXTENSIONS_DIR"

    if [ -d "$EXTENSIONS_DIR/sd-webui-roop" ]; then
        log_info "Roop extension exists. Updating..."
        cd "$EXTENSIONS_DIR/sd-webui-roop"
        git pull
    else
        cd "$EXTENSIONS_DIR"
        git clone "$ROOP_REPO"
    fi

    # Install Roop dependencies
    cd "$EXTENSIONS_DIR/sd-webui-roop"
    source "$INSTALL_DIR/venv/bin/activate"

    if [ -f "requirements.txt" ]; then
        pip install -r requirements.txt
    fi

    # Install additional Roop dependencies
    pip install onnxruntime-gpu insightface opencv-python-headless

    log_success "Roop extension installed"
}

# =============================================================================
# Download Face Swap Models
# =============================================================================
download_models() {
    log_info "Downloading required models..."

    ROOP_MODELS_DIR="$INSTALL_DIR/models/roop"
    mkdir -p "$ROOP_MODELS_DIR"

    # Download inswapper_128.onnx model
    INSWAPPER_URL="https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"
    INSWAPPER_PATH="$ROOP_MODELS_DIR/inswapper_128.onnx"

    if [ ! -f "$INSWAPPER_PATH" ]; then
        log_info "Downloading inswapper_128.onnx..."
        wget -O "$INSWAPPER_PATH" "$INSWAPPER_URL" || {
            log_warn "Auto-download failed. Please manually download from:"
            log_warn "  https://huggingface.co/deepinsight/inswapper/tree/main"
            log_warn "  Place inswapper_128.onnx in: $ROOP_MODELS_DIR"
        }
    else
        log_info "inswapper_128.onnx already exists"
    fi

    # Download face detection model (optional enhancement)
    log_info "Models directory: $ROOP_MODELS_DIR"
    log_success "Model setup complete"
}

# =============================================================================
# Configure Roop Settings
# =============================================================================
configure_roop() {
    log_info "Configuring Roop settings..."

    # Create config file for optimal settings
    CONFIG_FILE="$INSTALL_DIR/roop_config.json"
    cat > "$CONFIG_FILE" << 'EOF'
{
    "face_swapper": {
        "model": "inswapper_128.onnx",
        "face_restore": true,
        "upscaler": "ESRGAN_4x",
        "upscale_visibility": 1.0,
        "face_upscaler": "GFPGAN",
        "face_restorer_visibility": 1.0
    },
    "performance": {
        "execution_provider": "cuda",
        "execution_threads": 4,
        "video_quality": 18,
        "max_memory": null
    },
    "video_processing": {
        "keep_fps": true,
        "keep_audio": true,
        "output_video_encoder": "libx264",
        "output_video_quality": 18
    }
}
EOF

    log_success "Configuration saved to $CONFIG_FILE"
}

# =============================================================================
# Create Launch Script
# =============================================================================
create_launch_script() {
    log_info "Creating launch script..."

    LAUNCH_SCRIPT="$INSTALL_DIR/launch_roop.sh"
    cat > "$LAUNCH_SCRIPT" << 'EOF'
#!/bin/bash
# Launch Automatic1111 WebUI with Roop enabled

cd "$(dirname "$0")"
source venv/bin/activate

# Set environment variables for GPU
export CUDA_VISIBLE_DEVICES=0
export PYTORCH_CUDA_ALLOC_CONF=max_split_size_mb:512

# Launch with recommended settings
python launch.py \
    --listen \
    --port 7860 \
    --enable-insecure-extension-access \
    --xformers \
    --api \
    --cors-allow-origins=* \
    "$@"
EOF

    chmod +x "$LAUNCH_SCRIPT"
    log_success "Launch script created: $LAUNCH_SCRIPT"
}

# =============================================================================
# Create Systemd Service (optional)
# =============================================================================
create_systemd_service() {
    log_info "Creating systemd service..."

    SERVICE_FILE="/etc/systemd/system/roop-webui.service"

    sudo tee "$SERVICE_FILE" > /dev/null << EOF
[Unit]
Description=Roop Face Swap WebUI
After=network.target

[Service]
Type=simple
User=$USER
WorkingDirectory=$INSTALL_DIR
ExecStart=$INSTALL_DIR/launch_roop.sh
Restart=on-failure
RestartSec=10

[Install]
WantedBy=multi-user.target
EOF

    sudo systemctl daemon-reload
    log_success "Systemd service created. Enable with: sudo systemctl enable roop-webui"
}

# =============================================================================
# Docker Deployment Option
# =============================================================================
create_dockerfile() {
    log_info "Creating Dockerfile for containerized deployment..."

    cat > "$INSTALL_DIR/Dockerfile" << 'EOF'
FROM nvidia/cuda:11.8-cudnn8-runtime-ubuntu22.04

ENV DEBIAN_FRONTEND=noninteractive
ENV PYTHONUNBUFFERED=1

# Install system dependencies
RUN apt-get update && apt-get install -y \
    git \
    python3.10 \
    python3.10-venv \
    python3-pip \
    wget \
    libgl1-mesa-glx \
    libglib2.0-0 \
    libsm6 \
    libxext6 \
    libxrender-dev \
    ffmpeg \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /app

# Clone Automatic1111 WebUI
RUN git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git .

# Clone Roop extension
RUN git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

# Create virtual environment and install dependencies
RUN python3.10 -m venv venv && \
    . venv/bin/activate && \
    pip install --upgrade pip && \
    pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118

# Install Roop dependencies
RUN . venv/bin/activate && \
    pip install onnxruntime-gpu insightface opencv-python-headless

# Create models directory
RUN mkdir -p models/roop

# Expose port
EXPOSE 7860

# Launch script
CMD ["bash", "-c", "source venv/bin/activate && python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api"]
EOF

    cat > "$INSTALL_DIR/docker-compose.yml" << 'EOF'
version: '3.8'

services:
  roop-webui:
    build: .
    container_name: roop-webui
    ports:
      - "7860:7860"
    volumes:
      - ./outputs:/app/outputs
      - ./models:/app/models
      - ./inputs:/app/inputs
    deploy:
      resources:
        reservations:
          devices:
            - driver: nvidia
              count: 1
              capabilities: [gpu]
    restart: unless-stopped
    environment:
      - NVIDIA_VISIBLE_DEVICES=all
      - CUDA_VISIBLE_DEVICES=0
EOF

    log_success "Docker files created"
}

# =============================================================================
# Print Usage Instructions
# =============================================================================
print_usage() {
    echo ""
    echo "============================================================================="
    echo -e "${GREEN}Installation Complete!${NC}"
    echo "============================================================================="
    echo ""
    echo "To launch the WebUI:"
    echo "  cd $INSTALL_DIR"
    echo "  ./launch_roop.sh"
    echo ""
    echo "Or using Docker:"
    echo "  cd $INSTALL_DIR"
    echo "  docker-compose up --build"
    echo ""
    echo "Access the WebUI at: http://localhost:7860"
    echo ""
    echo "Quick Start Guide:"
    echo "  1. Navigate to 'Extras' tab in the WebUI"
    echo "  2. Enable 'Roop' in the extension settings"
    echo "  3. Upload source face image (your friend's face)"
    echo "  4. Upload target video (meme video)"
    echo "  5. Select 'inswapper_128.onnx' as face detection model"
    echo "  6. Enable 'Restore Face' for better realism"
    echo "  7. Click 'Generate' and wait for processing"
    echo ""
    echo "Tips for Best Results:"
    echo "  - Use high-quality, front-facing face photos"
    echo "  - Source face should have good lighting"
    echo "  - Higher resolution = better quality (but slower)"
    echo "  - Enable face restoration for realistic output"
    echo ""
    echo "============================================================================="
}

# =============================================================================
# Main Installation Flow
# =============================================================================
main() {
    echo ""
    echo "============================================================================="
    echo "  Roop Face Swap + Automatic1111 WebUI Installer"
    echo "============================================================================="
    echo ""

    check_system
    install_dependencies
    install_a1111
    install_roop
    download_models
    configure_roop
    create_launch_script
    create_dockerfile

    # Optional: create systemd service
    read -p "Create systemd service for auto-start? (y/n): " -n 1 -r
    echo
    if [[ $REPLY =~ ^[Yy]$ ]]; then
        create_systemd_service
    fi

    print_usage
}

# Run main function
main "$@"
