# Roop Face Swap Deployment Kit

Quick AI video face swapping using Roop + Automatic1111's Stable Diffusion WebUI.

## Files Included

| File | Purpose |
|------|---------|
| `deploy-roop.ps1` | Windows PowerShell deployment script |
| `deploy-roop.sh` | Linux/Mac bash deployment script |
| `CLOUD-DEPLOYMENT-GUIDE.md` | Cloud service comparison & deployment guides |

## Quick Start

### Windows (Local)
```powershell
# Run as Administrator
Set-ExecutionPolicy -ExecutionPolicy RemoteSigned -Scope CurrentUser
.\deploy-roop.ps1
```

### Linux/Mac (Local)
```bash
chmod +x deploy-roop.sh
./deploy-roop.sh
```

### Cloud (Recommended)
See [CLOUD-DEPLOYMENT-GUIDE.md](CLOUD-DEPLOYMENT-GUIDE.md) for detailed instructions.

**TL;DR Cloud Picks:**
- 💰 **Budget**: Vast.ai (~$0.20-0.40/hr for RTX 3090)
- ⚡ **Best Value**: RunPod (~$0.44/hr for RTX 3090)
- 🏢 **Enterprise**: Lambda Labs or GCP

## Requirements

- **GPU**: NVIDIA with 8GB+ VRAM (12GB+ recommended)
- **RAM**: 16GB minimum (32GB recommended)
- **Storage**: 50GB+ free space
- **Python**: 3.10+
- **OS**: Windows 10/11, Ubuntu 20.04+, or macOS

## Usage After Installation

1. Launch the WebUI: `http://localhost:7860`
2. Go to **Extras** tab → Enable **Roop**
3. Upload:
   - **Source**: Clear face photo of your friend
   - **Target**: Meme video to face-swap
4. Select `inswapper_128.onnx` model
5. Enable "Restore Face" for realism
6. Click **Generate**

## Tips for Best Results

- Use front-facing, well-lit face photos
- Higher quality source = better output
- Shorter videos process faster
- Enable face restoration for realistic results

## License

These deployment scripts are provided as-is. Roop and Automatic1111 WebUI have their own licenses - review before commercial use.
