# =============================================================================
# Roop Face Swap + Automatic1111 Stable Diffusion WebUI Deployment Script
# Windows PowerShell Version
# =============================================================================

param(
    [string]$InstallDir = "$env:USERPROFILE\stable-diffusion-webui",
    [switch]$SkipDependencies,
    [switch]$UseDocker
)

$ErrorActionPreference = "Stop"

# Configuration
$A1111_REPO = "https://github.com/AUTOMATIC1111/stable-diffusion-webui.git"
$ROOP_REPO = "https://github.com/s0md3v/sd-webui-roop.git"
$MODELS_DIR = Join-Path $InstallDir "models"
$EXTENSIONS_DIR = Join-Path $InstallDir "extensions"

# =============================================================================
# Helper Functions
# =============================================================================
function Write-Info { param($Message) Write-Host "[INFO] $Message" -ForegroundColor Cyan }
function Write-Success { param($Message) Write-Host "[SUCCESS] $Message" -ForegroundColor Green }
function Write-Warn { param($Message) Write-Host "[WARNING] $Message" -ForegroundColor Yellow }
function Write-Error { param($Message) Write-Host "[ERROR] $Message" -ForegroundColor Red }

# =============================================================================
# System Check
# =============================================================================
function Test-System {
    Write-Info "Checking system requirements..."

    # Check Python
    try {
        $pythonVersion = python --version 2>&1
        Write-Info "Python: $pythonVersion"
    } catch {
        Write-Error "Python 3.10+ is required. Download from https://www.python.org/"
        exit 1
    }

    # Check Git
    try {
        $gitVersion = git --version 2>&1
        Write-Info "Git: $gitVersion"
    } catch {
        Write-Error "Git is required. Download from https://git-scm.com/"
        exit 1
    }

    # Check NVIDIA GPU
    try {
        $gpuInfo = nvidia-smi --query-gpu=name,memory.total --format=csv,noheader 2>&1
        Write-Success "NVIDIA GPU detected: $gpuInfo"
    } catch {
        Write-Warn "No NVIDIA GPU detected. CPU mode will be used (much slower)."
    }

    # Check disk space
    $drive = (Get-Item $env:USERPROFILE).PSDrive
    $freeSpaceGB = [math]::Round($drive.Free / 1GB, 2)
    if ($freeSpaceGB -lt 20) {
        Write-Warn "Only ${freeSpaceGB}GB free. Recommended: 50GB+"
    } else {
        Write-Info "Free disk space: ${freeSpaceGB}GB"
    }
}

# =============================================================================
# Install Dependencies
# =============================================================================
function Install-Dependencies {
    Write-Info "Installing dependencies..."

    # Check for winget
    try {
        winget --version | Out-Null

        # Install Visual C++ Redistributable
        Write-Info "Installing Visual C++ Redistributable..."
        winget install Microsoft.VCRedist.2015+.x64 --silent --accept-package-agreements --accept-source-agreements

        # Install FFmpeg (needed for video processing)
        Write-Info "Installing FFmpeg..."
        winget install Gyan.FFmpeg --silent --accept-package-agreements --accept-source-agreements

    } catch {
        Write-Warn "winget not available. Please manually install:"
        Write-Warn "  - Visual C++ Redistributable 2015-2022"
        Write-Warn "  - FFmpeg (add to PATH)"
    }

    Write-Success "Dependencies check complete"
}

# =============================================================================
# Install Automatic1111 WebUI
# =============================================================================
function Install-A1111 {
    Write-Info "Installing Automatic1111 Stable Diffusion WebUI..."

    if (Test-Path $InstallDir) {
        Write-Warn "Installation directory exists. Updating..."
        Set-Location $InstallDir
        git pull
    } else {
        git clone $A1111_REPO $InstallDir
        Set-Location $InstallDir
    }

    # Create virtual environment
    if (-not (Test-Path "venv")) {
        Write-Info "Creating Python virtual environment..."
        python -m venv venv
    }

    # Activate and install requirements
    Write-Info "Installing Python packages (this may take 10-20 minutes)..."
    & ".\venv\Scripts\activate.ps1"
    pip install --upgrade pip
    pip install torch torchvision torchaudio --index-url https://download.pytorch.org/whl/cu118

    Write-Success "Automatic1111 WebUI installed"
}

# =============================================================================
# Install Roop Extension
# =============================================================================
function Install-Roop {
    Write-Info "Installing Roop extension..."

    Set-Location $InstallDir

    if (-not (Test-Path $EXTENSIONS_DIR)) {
        New-Item -ItemType Directory -Path $EXTENSIONS_DIR -Force | Out-Null
    }

    $roopDir = Join-Path $EXTENSIONS_DIR "sd-webui-roop"

    if (Test-Path $roopDir) {
        Write-Info "Roop extension exists. Updating..."
        Set-Location $roopDir
        git pull
    } else {
        Set-Location $EXTENSIONS_DIR
        git clone $ROOP_REPO
    }

    # Install Roop dependencies
    Set-Location $roopDir
    & "$InstallDir\venv\Scripts\activate.ps1"

    if (Test-Path "requirements.txt") {
        pip install -r requirements.txt
    }

    # Install additional dependencies
    pip install onnxruntime-gpu insightface opencv-python-headless

    Write-Success "Roop extension installed"
}

# =============================================================================
# Download Models
# =============================================================================
function Get-Models {
    Write-Info "Setting up models directory..."

    $roopModelsDir = Join-Path $InstallDir "models\roop"

    if (-not (Test-Path $roopModelsDir)) {
        New-Item -ItemType Directory -Path $roopModelsDir -Force | Out-Null
    }

    $inswapperPath = Join-Path $roopModelsDir "inswapper_128.onnx"

    if (-not (Test-Path $inswapperPath)) {
        Write-Info "Downloading inswapper_128.onnx model..."

        $downloadUrl = "https://github.com/facefusion/facefusion-assets/releases/download/models/inswapper_128.onnx"

        try {
            Invoke-WebRequest -Uri $downloadUrl -OutFile $inswapperPath
            Write-Success "Model downloaded successfully"
        } catch {
            Write-Warn "Auto-download failed. Please manually download:"
            Write-Warn "  URL: https://huggingface.co/deepinsight/inswapper/tree/main"
            Write-Warn "  Save to: $inswapperPath"
        }
    } else {
        Write-Info "inswapper_128.onnx already exists"
    }

    Write-Success "Models setup complete"
}

# =============================================================================
# Create Launch Script
# =============================================================================
function New-LaunchScript {
    Write-Info "Creating launch scripts..."

    # PowerShell launch script
    $launchPs1 = @"
# Launch Roop Face Swap WebUI
Set-Location `$PSScriptRoot
& ".\venv\Scripts\activate.ps1"

`$env:CUDA_VISIBLE_DEVICES = "0"
`$env:PYTORCH_CUDA_ALLOC_CONF = "max_split_size_mb:512"

python launch.py ``
    --listen ``
    --port 7860 ``
    --enable-insecure-extension-access ``
    --xformers ``
    --api ``
    --cors-allow-origins=* ``
    `$args
"@

    $launchPs1Path = Join-Path $InstallDir "launch_roop.ps1"
    Set-Content -Path $launchPs1Path -Value $launchPs1

    # Batch file for easy double-click launch
    $launchBat = @"
@echo off
cd /d "%~dp0"
call venv\Scripts\activate.bat
set CUDA_VISIBLE_DEVICES=0
set PYTORCH_CUDA_ALLOC_CONF=max_split_size_mb:512
python launch.py --listen --port 7860 --enable-insecure-extension-access --xformers --api
pause
"@

    $launchBatPath = Join-Path $InstallDir "launch_roop.bat"
    Set-Content -Path $launchBatPath -Value $launchBat

    Write-Success "Launch scripts created"
}

# =============================================================================
# Create Configuration
# =============================================================================
function New-Configuration {
    Write-Info "Creating configuration file..."

    $config = @{
        face_swapper = @{
            model = "inswapper_128.onnx"
            face_restore = $true
            upscaler = "ESRGAN_4x"
            upscale_visibility = 1.0
            face_upscaler = "GFPGAN"
            face_restorer_visibility = 1.0
        }
        performance = @{
            execution_provider = "cuda"
            execution_threads = 4
            video_quality = 18
            max_memory = $null
        }
        video_processing = @{
            keep_fps = $true
            keep_audio = $true
            output_video_encoder = "libx264"
            output_video_quality = 18
        }
    }

    $configPath = Join-Path $InstallDir "roop_config.json"
    $config | ConvertTo-Json -Depth 5 | Set-Content -Path $configPath

    Write-Success "Configuration saved to $configPath"
}

# =============================================================================
# Print Usage Instructions
# =============================================================================
function Show-Usage {
    Write-Host ""
    Write-Host "=============================================================================" -ForegroundColor Green
    Write-Host "  Installation Complete!" -ForegroundColor Green
    Write-Host "=============================================================================" -ForegroundColor Green
    Write-Host ""
    Write-Host "To launch the WebUI:" -ForegroundColor Cyan
    Write-Host "  Method 1: Double-click 'launch_roop.bat' in $InstallDir"
    Write-Host "  Method 2: Run in PowerShell:"
    Write-Host "            cd $InstallDir"
    Write-Host "            .\launch_roop.ps1"
    Write-Host ""
    Write-Host "Access the WebUI at: " -NoNewline
    Write-Host "http://localhost:7860" -ForegroundColor Yellow
    Write-Host ""
    Write-Host "Quick Start Guide:" -ForegroundColor Cyan
    Write-Host "  1. Navigate to 'Extras' tab in the WebUI"
    Write-Host "  2. Enable 'Roop' in the extension settings"
    Write-Host "  3. Upload source face image (your friend's face)"
    Write-Host "  4. Upload target video (meme video)"
    Write-Host "  5. Select 'inswapper_128.onnx' as face detection model"
    Write-Host "  6. Enable 'Restore Face' for better realism"
    Write-Host "  7. Click 'Generate' and wait for processing"
    Write-Host ""
    Write-Host "Tips for Best Results:" -ForegroundColor Yellow
    Write-Host "  - Use high-quality, front-facing face photos"
    Write-Host "  - Source face should have good lighting"
    Write-Host "  - Higher resolution = better quality (but slower)"
    Write-Host "  - Enable face restoration for realistic output"
    Write-Host ""
    Write-Host "=============================================================================" -ForegroundColor Green
}

# =============================================================================
# Main Installation Flow
# =============================================================================
function Main {
    Write-Host ""
    Write-Host "=============================================================================" -ForegroundColor Cyan
    Write-Host "  Roop Face Swap + Automatic1111 WebUI Installer (Windows)" -ForegroundColor Cyan
    Write-Host "=============================================================================" -ForegroundColor Cyan
    Write-Host ""

    Test-System

    if (-not $SkipDependencies) {
        Install-Dependencies
    }

    Install-A1111
    Install-Roop
    Get-Models
    New-Configuration
    New-LaunchScript

    Show-Usage
}

# Run main function
Main
