# 🍎 iOS Deployment Guide

Deploy your fine-tuned LLM to an iPhone using ExecuTorch.  
Tested on iPhone 16 Pro — works on iPhone 15 Pro+ and most modern iPhones.

---

## Prerequisites

| Requirement | Details |
|---|---|
| macOS | Any Mac capable of running Xcode 15 |
| Xcode | Version 15 or later (install from Mac App Store) |
| Apple Developer Account | **Free** for Simulator / **Paid ($99/yr)** for physical iPhone |
| Model file | `qwen3_0.6B_model.pte` (~472 MB) from training step |
| Tokenizer | `tokenizer.json` from training step |

---

## Part 1 — macOS Setup

### 1.1 Install Xcode

1. Open the Mac App Store and search for **Xcode**
2. Install it (large download — ~15 GB)
3. Launch Xcode for the first time and install all additional components when prompted
4. Accept the license in Terminal:

```bash
xcode-select --install
sudo xcodebuild -license accept
```

5. Verify:

```bash
xcode-select -p
# Should print: /Applications/Xcode.app/Contents/Developer
```

---

### 1.2 Get the ExecuTorch Demo App

```bash
# Download the LLM example app
curl -L https://github.com/meta-pytorch/executorch-examples/archive/main.tar.gz | \
  tar -xz --strip-components=2 executorch-examples-main/llm/apple
```

This creates an `apple/` folder containing the Xcode project.

---

## Part 2 — Run on iOS Simulator (No Developer Account Needed)

### 2.1 Open in Xcode

1. Open Xcode
2. File → Open → navigate to `apple/etLLM.xcodeproj`
3. In the top toolbar, select **iPhone 16 Pro Simulator** (or any available simulator)
4. Press **▶️ Play** (or `Cmd + R`)

The app builds and launches in the Simulator. It will show an empty chat — that's expected.

---

### 2.2 Create a Folder in the Simulator Files App

1. Click the virtual **Home** button on the Simulator
2. Open the **Files** app
3. Browse → **On My iPhone**
4. Tap **•••** → **New Folder** → name it `Qwen3test`

---

### 2.3 Copy Model Files (Automatic)

Use the provided script:

```bash
bash scripts/deploy_ios_files.sh qwen3_0.6B_model.pte phone_model/tokenizer.json Qwen3test
```

**Or manually** — find the Simulator folder:

```bash
find ~/Library/Developer/CoreSimulator/Devices/ -type d -iname "*Qwen3test*"
```

Then copy:

```bash
cp tokenizer.json /path/to/Qwen3test/tokenizer.json
cp qwen3_0.6B_model.pte /path/to/Qwen3test/qwen3_model.pte
```

---

### 2.4 Load and Chat

1. Return to the **etLLM** app in the Simulator
2. Tap **Load Model**
3. Navigate to Files → On My iPhone → Qwen3test
4. Select `qwen3_model.pte`
5. Select `tokenizer.json`
6. **Start chatting! 🎉**

---

## Part 3 — Deploy to Physical iPhone

### 3.1 Apple Developer Account (Required)

ExecuTorch needs the **Increased Memory Limit** capability, which requires a paid Apple Developer account ($99/year).

1. Visit [developer.apple.com](https://developer.apple.com)
2. Sign in with your Apple ID
3. Enroll in the Apple Developer Program

### 3.2 Add Account to Xcode

1. Open Xcode → **Settings** → **Accounts**
2. Click **+** → **Apple ID** → sign in

### 3.3 Connect Your iPhone

1. Connect iPhone to Mac via **USB**
2. Unlock your iPhone → tap **"Trust This Computer"**
3. In Xcode: **Window → Devices and Simulators**
4. Wait for your iPhone to appear (may say "Preparing…")

### 3.4 Configure Signing

1. In the project navigator, click the **etLLM** project (blue icon)
2. Select **etLLM** under TARGETS
3. Go to **Signing & Capabilities**
4. Check ✅ **Automatically manage signing**
5. Select your **Team** from the dropdown
6. Change the **Bundle Identifier** to something unique:  
   e.g., `com.yourname.etLLM`

### 3.5 Add Increased Memory Limit Capability

Still in **Signing & Capabilities**:

1. Click **+ Capability**
2. Search for `Increased Memory Limit`
3. Double-click to add it

### 3.6 Build and Run

1. Select your physical iPhone from the device dropdown in the toolbar
2. Press **▶️ Play** (`Cmd + R`)

**First run will fail** — this is normal. On your iPhone:

1. Go to **Settings → Privacy & Security → Developer Mode**
2. Toggle **On** → confirm and restart
3. After restart, go back to Xcode and press **▶️ Play** again

### 3.7 Transfer Model Files

Once the app is running on your iPhone:

1. Open **Finder** on your Mac
2. Select your **iPhone** in the sidebar
3. Click the **Files** tab
4. Expand **etLLM**
5. **Drag and drop** your `.pte` and `tokenizer.json` files into this folder

> ⏳ Files are large — allow several minutes for transfer.

### 3.8 Load and Chat

1. On your iPhone, open the **etLLM** app
2. Tap **Load Model**
3. Select your `.pte` model file
4. Select your `tokenizer.json`
5. **Chat with your fine-tuned Qwen3 on-device! 🎉**

---

## Troubleshooting

| Issue | Fix |
|---|---|
| `xcode-select: error` | Run `sudo xcode-select -s /Applications/Xcode.app` |
| App won't run on device | Enable Developer Mode: Settings → Privacy & Security → Developer Mode |
| Provisioning profile error | Change Bundle ID to something unique, e.g. `com.yourname.etLLM` |
| Model not loading | Make sure both `.pte` AND `tokenizer.json` are copied |
| Build fails | Make sure Xcode 15+ is installed and all components are downloaded |
| Simulator folder not found | Run the app at least once in the Simulator before copying files |

---

## Performance Expectations

| Device | Model | Speed |
|---|---|---|
| iPhone 15 Pro | Qwen3-0.6B | ~40 tokens/s |
| iPhone 15 Pro | Qwen3-4B | ~10–15 tokens/s |
| iPhone 16 Pro | Qwen3-0.6B | ~50+ tokens/s |

---

*Back to [README](../README.md) | [Android Guide](android_guide.md)*
