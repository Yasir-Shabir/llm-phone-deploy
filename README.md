# 📱 LLM Mobile Deployment — Unsloth + ExecuTorch

> Fine-tune and deploy LLMs (Qwen3, Gemma3, Llama3 and more) directly to **iPhone** and **Android** phones using [Unsloth](https://unsloth.ai) + [ExecuTorch](https://pytorch.org/executorch).

[![Open In Colab](https://colab.research.google.com/assets/colab-badge.svg)](https://colab.research.google.com/github/pytorch/executorch/blob/main/examples/models/qwen3/Qwen3_0_6B_phone_deployment.ipynb)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Python 3.10+](https://img.shields.io/badge/python-3.10+-blue.svg)](https://www.python.org/)

---

## 🌟 What This Repo Does

| Feature | Detail |
|---|---|
| 🦥 Fine-tuning | Full fine-tuning via Unsloth with QAT (Quantization-Aware Training) |
| 📦 Export | Converts to `.pte` ExecuTorch format |
| 🍎 iOS Deploy | Works on iPhone 15 Pro+ via Xcode |
| 🤖 Android Deploy | Works on Pixel 8+ via ADB — no Android Studio needed |
| ⚡ Speed | ~40 tokens/s on device |
| 🔒 Privacy | 100% offline, on-device inference |

---

## 📁 Repository Structure

```
llm-mobile-deploy/
├── README.md                         ← You are here
├── LICENSE
├── .gitignore
│
├── notebooks/
│   └── qwen3_phone_deploy.ipynb      ← Google Colab training notebook
│
├── scripts/
│   ├── train_and_export.py           ← Python: fine-tune + export to .pte
│   ├── setup_android.sh              ← Shell: full Android SDK setup
│   ├── deploy_android.sh             ← Shell: build APK + push model to phone
│   └── deploy_ios_files.sh           ← Shell: copy model files to iOS simulator
│
└── docs/
    ├── ios_guide.md                  ← Detailed iOS deployment guide
    └── android_guide.md              ← Detailed Android deployment guide
```

---

## 🚀 Quick Start

### Step 1 — Train & Export the Model

**Option A: Google Colab (Recommended — free GPU)**

Click the badge at the top of this README, or open `notebooks/qwen3_phone_deploy.ipynb`.

**Option B: Local Machine**

```bash
# Install dependencies
pip install --upgrade unsloth unsloth_zoo
pip install torchao==0.14.0 executorch pytorch_tokenizers

# Run training + export
python scripts/train_and_export.py
```

This produces `qwen3_0.6B_model.pte` (~472 MB) and `tokenizer.json`.

---

### Step 2 — Deploy

- **iOS →** See [docs/ios_guide.md](docs/ios_guide.md)
- **Android →** See [docs/android_guide.md](docs/android_guide.md)

Or use the shell scripts:

```bash
# Android full setup (first time)
bash scripts/setup_android.sh

# Build APK and push model to Android device
bash scripts/deploy_android.sh /path/to/qwen3_0.6B_model.pte /path/to/tokenizer.json

# Copy model to iOS Simulator
bash scripts/deploy_ios_files.sh /path/to/qwen3_0.6B_model.pte /path/to/tokenizer.json
```

---

## 🧠 Supported Models

| Model | Parameters | Notes |
|---|---|---|
| Qwen3-0.6B | 0.6B | ✅ Tested — best for phones |
| Qwen3-4B | 4B | ✅ iPhone 15 Pro+ / 12GB RAM Android |
| Gemma3-270M | 270M | ✅ Fastest |
| Gemma3-4B | 4B | ✅ Supported |
| Llama 3.1 8B | 8B | ⚠️ High-end devices only |
| Qwen2.5 | various | ✅ Supported |
| Phi-4 Mini | 3.8B | ✅ Supported |

---

## 📋 Requirements

### For Training
- Python 3.10+
- CUDA GPU (or free Google Colab T4)

### For iOS Deployment
- macOS with Xcode 15+
- Apple Developer Account (for physical device)
- iPhone with iOS 17+

### For Android Deployment
- Linux or macOS
- Java 17
- Android device with USB debugging enabled

---

## 🤝 Contributing

Pull requests are welcome! Please open an issue first for major changes.

---

## 📜 License

MIT — see [LICENSE](LICENSE)

---

## 🙏 Credits

- [Unsloth](https://unsloth.ai) — fast, memory-efficient fine-tuning
- [ExecuTorch](https://pytorch.org/executorch) by Meta/PyTorch — on-device ML runtime
- [TorchAO](https://github.com/pytorch/ao) — quantization toolkit
