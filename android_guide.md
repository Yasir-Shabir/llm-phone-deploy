# 🤖 Android Deployment Guide

Deploy your fine-tuned LLM to an Android phone using ExecuTorch.  
Tested on Pixel 8 — works on other Android phones too.

---

## Prerequisites

| Requirement | Details |
|---|---|
| OS (dev machine) | Linux (Ubuntu 22.04+) or macOS |
| Java | Version **17 exactly** (not 21) |
| Git | Any recent version |
| Android phone | USB Debugging enabled |
| Model file | `qwen3_0.6B_model.pte` (~472 MB) from training step |
| Tokenizer | `tokenizer.json` from training step |

---

## Option A — Automated Setup (Recommended)

Run the two provided scripts in order:

```bash
# 1. Set up Android SDK, NDK, clone repo, apply patches
bash scripts/setup_android.sh

# 2. Build APK, install on phone, push model files
bash scripts/deploy_android.sh qwen3_0.6B_model.pte phone_model/tokenizer.json
```

That's it! Skip to [Part 5 – Load Model in App](#part-5--load-model-in-app) below.

---

## Option B — Manual Step-by-Step

### Part 1 — Install Java 17

ExecuTorch's Gradle build requires **exactly Java 17**.

```bash
# Check current version
java -version
# Output should say: openjdk version "17.x.x"
```

If not Java 17:

```bash
# Ubuntu / Debian
sudo apt update && sudo apt install -y openjdk-17-jdk

# Set as default for this session
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH="$JAVA_HOME/bin:$PATH"
```

> macOS: `brew install openjdk@17` then follow brew's export instructions.

---

### Part 2 — Install Android SDK & NDK

```bash
# Create SDK directory
mkdir -p ~/android-sdk/cmdline-tools
cd ~/android-sdk

# Download command-line tools
wget https://dl.google.com/android/repository/commandlinetools-linux-11076708_latest.zip
unzip commandlinetools-linux-*.zip -d cmdline-tools

# Fix required directory structure
mv cmdline-tools/cmdline-tools cmdline-tools/latest
```

---

### Part 3 — Configure Environment Variables

Add to your `~/.bashrc` or `~/.zshrc`:

```bash
export ANDROID_HOME=$HOME/android-sdk
export ANDROID_SDK_ROOT=$HOME/android-sdk
export PATH=$ANDROID_HOME/cmdline-tools/latest/bin:$PATH
export PATH=$ANDROID_HOME/platform-tools:$PATH
export ANDROID_NDK=$ANDROID_HOME/ndk/25.0.8775105
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64
export PATH=$JAVA_HOME/bin:$PATH
```

Apply immediately:

```bash
source ~/.bashrc   # or source ~/.zshrc
```

---

### Part 4 — Install SDK Components

```bash
# Accept all licenses
yes | sdkmanager --licenses

# Install required components
sdkmanager "platforms;android-34" "platform-tools" "build-tools;34.0.0" "ndk;25.0.8775105"
```

---

### Part 5 — Get the ExecuTorch Code

```bash
cd ~
git clone https://github.com/meta-pytorch/executorch-examples.git
cd executorch-examples
```

---

### Part 6 — Apply Known Fixes

```bash
# Fix 1: deprecated getDetailedError() → getMessage()
sed -i 's/e.getDetailedError()/e.getMessage()/g' \
  llm/android/LlamaDemo/app/src/main/java/com/example/executorchllamademo/MainActivity.java

# Fix 2: Tell Gradle where your SDK is
echo "sdk.dir=$HOME/android-sdk" > llm/android/LlamaDemo/local.properties
```

---

### Part 7 — Build the APK

```bash
cd ~/executorch-examples/llm/android/LlamaDemo

# Make sure Java 17 is active
export JAVA_HOME=/usr/lib/jvm/java-17-openjdk-amd64

# Build (first run: 5–10 min)
./gradlew :app:assembleDebug
```

The APK is saved at:

```
app/build/outputs/apk/debug/app-debug.apk
```

---

### Part 8 — Enable USB Debugging on Your Phone

1. Go to **Settings → About phone**
2. Tap **Build number** 7 times to enable Developer Options
3. Go to **Settings → Developer options**
4. Enable **USB Debugging**

---

### Part 9 — Connect Phone and Install APK

```bash
# Check device is visible
adb devices
# Should show: <serial>    device

# Install the app
adb install -r app/build/outputs/apk/debug/app-debug.apk
```

> If you see an RSA key popup on your phone — tap **Allow**.

**No USB cable?** Upload `app-debug.apk` to Google Drive, download on phone, tap to install (enable "Install from unknown sources" if prompted).

---

### Part 10 — Push Model Files to Phone

```bash
# Create on-device directory
adb shell mkdir -p /data/local/tmp/llama
adb shell chmod 777 /data/local/tmp/llama

# Verify it's empty
adb shell ls -l /data/local/tmp/llama

# Push tokenizer (small — seconds)
adb push tokenizer.json /data/local/tmp/llama/

# Push model (large — several minutes)
adb push qwen3_0.6B_model.pte /data/local/tmp/llama/
```

---

## Part 5 — Load Model in App

1. Open **LlamaDemo** on your phone
2. Tap the **⚙️ gear icon** (top-right) to open Settings
3. Tap the arrow next to **Model** → navigate to `/data/local/tmp/llama/` → select `qwen3_0.6B_model.pte`
4. Tap the arrow next to **Tokenizer** → select `tokenizer.json`
5. Select model type: **Qwen3**
6. Tap **Load Model**
7. Wait a few seconds for loading
8. When you see **"successfully loaded model"** — **start chatting! 🎉**

---

## Troubleshooting

| Issue | Fix |
|---|---|
| `BUILD FAILED` | Run `java -version` — must be 17. Add `JAVA_HOME` export. |
| `SDK location not found` | Create `local.properties` with `sdk.dir=/path/to/android-sdk` |
| `cannot find symbol` | Run the `getDetailedError` sed patch in Part 6 |
| `adb: device unauthorized` | Allow the RSA key prompt on your phone |
| Model blank / not showing | The ADB push likely failed — redo Part 10 |
| App crashes on load | Ensure `.pte` was exported with XNNPACK backend for CPU |
| Out of memory | Use Qwen3-0.6B (not larger models) on phones with < 8 GB RAM |
| Wireless ADB | `adb connect <phone-ip>:5555` then redo from Part 10 |

---

## Performance Expectations

| Device | Model | Speed |
|---|---|---|
| Pixel 8 | Qwen3-0.6B | ~40 tokens/s |
| Pixel 8 | Qwen3-4B | ~8–12 tokens/s |
| Samsung S24 | Qwen3-0.6B | ~35–45 tokens/s |

---

*Back to [README](../README.md) | [iOS Guide](ios_guide.md)*
