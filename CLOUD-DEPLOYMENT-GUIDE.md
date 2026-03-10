# Cloud Deployment Guide for Roop Face Swap

This guide covers deploying Roop + Automatic1111 WebUI on various cloud platforms.

## Table of Contents
- [Cloud Service Comparison](#cloud-service-comparison)
- [Recommended Services](#recommended-services)
- [Platform-Specific Deployment](#platform-specific-deployment)
- [Cost Optimization Tips](#cost-optimization-tips)

---

## Cloud Service Comparison

| Provider | GPU Options | Price/Hour | Best For |
|----------|-------------|------------|----------|
| **RunPod** | RTX 3090, A100 | $0.44-$2.09 | Best value for AI workloads |
| **Vast.ai** | Various | $0.15-$1.50 | Cheapest option |
| **Lambda Labs** | A100, H100 | $1.10-$2.49 | High-end performance |
| **Google Cloud** | T4, V100, A100 | $0.35-$5.00+ | Enterprise & GCP users |
| **AWS** | T4, V100, A100 | $0.50-$4.00+ | AWS ecosystem users |
| **Azure** | T4, V100, A100 | $0.50-$4.50+ | Microsoft ecosystem |
| **Paperspace** | M4000-A100 | $0.51-$3.09 | Good UI, easy setup |

---

## Recommended Services

### 🥇 Best Overall: **RunPod**
- **Why**: Purpose-built for AI/ML workloads, easy GPU rental, good pricing
- **Recommended GPU**: RTX 3090 (24GB VRAM) - ~$0.44/hr
- **Setup Time**: 5-10 minutes

### 🥈 Budget Option: **Vast.ai**
- **Why**: Cheapest GPU rentals, peer-to-peer marketplace
- **Recommended GPU**: RTX 3090 - ~$0.20-0.40/hr
- **Setup Time**: 10-15 minutes

### 🥉 Enterprise/Professional: **Lambda Labs**
- **Why**: High-performance GPUs, reliable infrastructure
- **Recommended GPU**: A100 40GB - ~$1.10/hr
- **Setup Time**: 5-10 minutes

---

## Platform-Specific Deployment

### 1. RunPod Deployment

```bash
# 1. Create account at runpod.io
# 2. Deploy a GPU Pod with the following:
#    - Template: RunPod Pytorch 2.0
#    - GPU: RTX 3090 or A100
#    - Container Disk: 50GB
#    - Volume Disk: 100GB

# 3. Connect via SSH or Web Terminal and run:
git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

# 4. Install and launch
python -m venv venv
source venv/bin/activate
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118
pip install onnxruntime-gpu insightface opencv-python-headless

# 5. Download the model
mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models-3.0.0/inswapper_128.onnx"

# 6. Launch (expose port in RunPod dashboard)
python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
```

**RunPod Template (one-click deploy):**
```json
{
  "name": "roop-faceswap",
  "dockerImage": "runpod/pytorch:2.0.1-py3.10-cuda11.8.0-devel",
  "volumeInGb": 100,
  "containerDiskInGb": 50,
  "ports": "7860/http",
  "startJupyter": false,
  "startSsh": true
}
```

---

### 2. Vast.ai Deployment

```bash
# 1. Create account at vast.ai
# 2. Search for GPU offers (filter: RTX 3090, >20GB disk)
# 3. Use Docker image: nvidia/cuda:11.8-cudnn8-runtime-ubuntu22.04

# 4. After instance starts, SSH in and run:
apt update && apt install -y git python3.10 python3.10-venv python3-pip ffmpeg wget

git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

python3.10 -m venv venv
source venv/bin/activate
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118
pip install onnxruntime-gpu insightface opencv-python-headless

mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

# Launch with your assigned port
python launch.py --listen --port ${VAST_TCP_PORT_7860:-7860} --enable-insecure-extension-access --xformers --api
```

---

### 3. Google Cloud (GCP) Deployment

```bash
# 1. Create VM with GPU
gcloud compute instances create roop-vm \
    --zone=us-central1-a \
    --machine-type=n1-standard-8 \
    --accelerator=type=nvidia-tesla-t4,count=1 \
    --image-family=pytorch-latest-gpu \
    --image-project=deeplearning-platform-release \
    --boot-disk-size=100GB \
    --maintenance-policy=TERMINATE

# 2. SSH into instance
gcloud compute ssh roop-vm --zone=us-central1-a

# 3. Run deployment script
git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

python -m venv venv
source venv/bin/activate
pip install onnxruntime-gpu insightface opencv-python-headless

mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

# 4. Create firewall rule
gcloud compute firewall-rules create allow-webui \
    --allow=tcp:7860 \
    --target-tags=http-server

# 5. Launch
python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
```

---

### 4. AWS Deployment

```bash
# Option A: EC2 with GPU
# 1. Launch EC2 instance:
#    - AMI: Deep Learning AMI (Ubuntu 22.04)
#    - Instance type: g4dn.xlarge (T4 GPU) or g5.xlarge (A10G)
#    - Storage: 100GB gp3

# 2. Configure Security Group:
#    - Inbound: TCP 7860 from your IP

# 3. SSH and deploy
ssh -i your-key.pem ubuntu@<instance-ip>

git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

python3 -m venv venv
source venv/bin/activate
pip install onnxruntime-gpu insightface opencv-python-headless

mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
```

---

### 5. Lambda Labs Deployment

```bash
# 1. Create account at lambdalabs.com
# 2. Launch instance with A100 or A10
# 3. SSH into instance

git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

python -m venv venv
source venv/bin/activate
pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118
pip install onnxruntime-gpu insightface opencv-python-headless

mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

# Lambda Labs provides public IP - use it directly
python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
```

---

### 6. Paperspace Gradient Deployment

```bash
# 1. Create Paperspace account
# 2. Create new Machine:
#    - Template: ML-in-a-Box
#    - Machine type: P5000 or A100
#    - Storage: 100GB

# 3. Open Terminal in Gradient notebook and run:
git clone https://github.com/AUTOMATIC1111/stable-diffusion-webui.git
cd stable-diffusion-webui
git clone https://github.com/s0md3v/sd-webui-roop.git extensions/sd-webui-roop

python -m venv venv
source venv/bin/activate
pip install onnxruntime-gpu insightface opencv-python-headless

mkdir -p models/roop
wget -O models/roop/inswapper_128.onnx \
  "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
```

---

## Cost Optimization Tips

### 1. **Use Spot/Preemptible Instances**
- AWS: Spot Instances (up to 90% savings)
- GCP: Preemptible VMs (up to 80% savings)
- Azure: Spot VMs (up to 90% savings)

### 2. **Right-size Your GPU**
| Task | Recommended GPU | VRAM |
|------|-----------------|------|
| Single face swap | RTX 3060 | 12GB |
| HD video face swap | RTX 3090 | 24GB |
| 4K/batch processing | A100 | 40GB+ |

### 3. **Auto-shutdown Scripts**
```bash
# Add to your launch script - auto shutdown after 2 hours idle
(sleep 7200 && sudo shutdown -h now) &
```

### 4. **Use Reserved Instances**
For regular usage, reserved instances on major clouds can save 40-70%.

### 5. **Process Locally, Upload Results**
- Rent GPU only for actual processing
- Upload source files, download results
- Don't leave instance running idle

---

## Quick Decision Guide

| Your Situation | Recommended Service |
|----------------|---------------------|
| First time trying | **Vast.ai** (cheapest) |
| Regular hobbyist use | **RunPod** (best balance) |
| Professional/production | **Lambda Labs** or **GCP** |
| Already using AWS | **AWS EC2 g5** instances |
| Need reliability/SLA | **GCP** or **AWS** |
| Maximum performance | **Lambda Labs A100** |

---

## Security Recommendations

1. **Never expose WebUI to public internet without auth**
   ```bash
   # Use --gradio-auth for basic protection
   python launch.py --listen --gradio-auth user:password
   ```

2. **Use SSH tunneling for secure access**
   ```bash
   ssh -L 7860:localhost:7860 user@your-cloud-ip
   # Then access http://localhost:7860
   ```

3. **Set up proper firewall rules**
   - Only allow your IP address
   - Use VPN if possible

4. **Don't store sensitive data on cloud instances**
   - Upload, process, download, delete
