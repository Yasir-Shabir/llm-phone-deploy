"""
train_and_export.py
====================
Fine-tune a language model with Unsloth + QAT, then export it to
ExecuTorch .pte format ready for iPhone / Android deployment.

Usage:
    python train_and_export.py [--model MODEL] [--output-dir DIR]

Requirements:
    pip install --upgrade unsloth unsloth_zoo
    pip install torchao==0.14.0 executorch pytorch_tokenizers
"""

import argparse
import os
import subprocess
import sys

# ---------------------------------------------------------------------------
# 1. Argument parsing
# ---------------------------------------------------------------------------

def parse_args():
    parser = argparse.ArgumentParser(
        description="Fine-tune and export an LLM for mobile (iOS/Android) deployment."
    )
    parser.add_argument(
        "--model",
        type=str,
        default="unsloth/Qwen3-0.6B",
        help="HuggingFace model ID (default: unsloth/Qwen3-0.6B)",
    )
    parser.add_argument(
        "--output-dir",
        type=str,
        default="phone_model",
        help="Directory to save fine-tuned weights (default: phone_model)",
    )
    parser.add_argument(
        "--max-seq-length",
        type=int,
        default=1024,
        help="Maximum sequence length during training (default: 1024)",
    )
    parser.add_argument(
        "--max-context-length",
        type=int,
        default=1024,
        help="Max context length for ExecuTorch export (default: 1024)",
    )
    parser.add_argument(
        "--max-seq-length-export",
        type=int,
        default=128,
        help="Max seq length for ExecuTorch export step (default: 128)",
    )
    parser.add_argument(
        "--output-pte",
        type=str,
        default="qwen3_0.6B_model.pte",
        help="Output .pte filename (default: qwen3_0.6B_model.pte)",
    )
    parser.add_argument(
        "--train-steps",
        type=int,
        default=60,
        help="Number of training steps (default: 60 — increase for real tasks)",
    )
    parser.add_argument(
        "--skip-training",
        action="store_true",
        help="Skip fine-tuning and only run export (model must already exist in --output-dir)",
    )
    return parser.parse_args()


# ---------------------------------------------------------------------------
# 2. Training
# ---------------------------------------------------------------------------

def run_training(args):
    """
    Load the model with QAT enabled for phone deployment, attach LoRA adapters
    (Unsloth handles this internally with full_finetuning=True + qat_scheme),
    run a short training loop on an alpaca-style dataset, then save weights.
    """
    print("\n" + "=" * 60)
    print("  STEP 1 — Fine-tuning with Unsloth + QAT")
    print("=" * 60)

    try:
        from unsloth import FastLanguageModel
        import torch
    except ImportError:
        sys.exit(
            "[ERROR] unsloth not found. Run:\n"
            "  pip install --upgrade unsloth unsloth_zoo"
        )

    # ------------------------------------------------------------------
    # 2a. Load model
    # ------------------------------------------------------------------
    print(f"\n► Loading model: {args.model}")
    model, tokenizer = FastLanguageModel.from_pretrained(
        model_name=args.model,
        max_seq_length=args.max_seq_length,
        full_finetuning=True,          # Required for phone deployment
        qat_scheme="phone-deployment", # Alias for int8-int4 QAT
    )
    print("✓ Model loaded with QAT (int8 activations / int4 weights).")

    # ------------------------------------------------------------------
    # 2b. Load a small dataset — swap this for your own data!
    # ------------------------------------------------------------------
    try:
        from datasets import load_dataset
    except ImportError:
        sys.exit("[ERROR] datasets not found. Run: pip install datasets")

    print("\n► Loading dataset: yahma/alpaca-cleaned")
    dataset = load_dataset("yahma/alpaca-cleaned", split="train[:500]")

    # Build a simple prompt template
    PROMPT = (
        "Below is an instruction that describes a task. "
        "Write a response that appropriately completes the request.\n\n"
        "### Instruction:\n{instruction}\n\n"
        "### Input:\n{input}\n\n"
        "### Response:\n{output}"
    )

    def format_sample(sample):
        return {
            "text": PROMPT.format(
                instruction=sample["instruction"],
                input=sample.get("input", ""),
                output=sample["output"],
            )
        }

    dataset = dataset.map(format_sample, remove_columns=dataset.column_names)
    print(f"✓ Dataset ready — {len(dataset)} samples.")

    # ------------------------------------------------------------------
    # 2c. Trainer
    # ------------------------------------------------------------------
    try:
        from trl import SFTTrainer
        from transformers import TrainingArguments
    except ImportError:
        sys.exit("[ERROR] trl not found. Run: pip install trl transformers")

    training_args = TrainingArguments(
        per_device_train_batch_size=2,
        gradient_accumulation_steps=4,
        warmup_steps=5,
        max_steps=args.train_steps,
        learning_rate=2e-4,
        fp16=not torch.cuda.is_bf16_supported(),
        bf16=torch.cuda.is_bf16_supported(),
        logging_steps=10,
        optim="adamw_8bit",
        output_dir="checkpoints",
        seed=42,
    )

    trainer = SFTTrainer(
        model=model,
        tokenizer=tokenizer,
        train_dataset=dataset,
        dataset_text_field="text",
        max_seq_length=args.max_seq_length,
        args=training_args,
    )

    print(f"\n► Starting training for {args.train_steps} steps …")
    trainer.train()
    print("✓ Training complete!")

    # ------------------------------------------------------------------
    # 2d. Save weights
    # ------------------------------------------------------------------
    print(f"\n► Saving weights to ./{args.output_dir}/")
    os.makedirs(args.output_dir, exist_ok=True)
    model.save_pretrained(args.output_dir)
    tokenizer.save_pretrained(args.output_dir)
    print(f"✓ Saved to ./{args.output_dir}/")


# ---------------------------------------------------------------------------
# 3. Export to ExecuTorch .pte
# ---------------------------------------------------------------------------

def run_export(args):
    """
    Convert saved weights → pytorch_model_converted.bin → .pte via ExecuTorch.
    """
    print("\n" + "=" * 60)
    print("  STEP 2 — Exporting to ExecuTorch (.pte)")
    print("=" * 60)

    converted_bin = "pytorch_model_converted.bin"
    config_file   = "0.6B_config.json"

    # ------------------------------------------------------------------
    # 3a. Convert weight keys
    # ------------------------------------------------------------------
    print("\n► Converting weight checkpoint keys …")
    cmd_convert = [
        sys.executable, "-m",
        "executorch.examples.models.qwen3.convert_weights",
        args.output_dir,
        converted_bin,
    ]
    _run(cmd_convert, "Weight conversion failed.")
    print(f"✓ Converted weights saved to {converted_bin}")

    # ------------------------------------------------------------------
    # 3b. Download config
    # ------------------------------------------------------------------
    if not os.path.exists(config_file):
        print("\n► Downloading model config …")
        _run(
            [
                "curl", "-L", "-o", config_file,
                "https://raw.githubusercontent.com/pytorch/executorch/main/"
                "examples/models/qwen3/config/0_6b_config.json",
            ],
            "Config download failed. Check your internet connection.",
        )
        print(f"✓ Config saved to {config_file}")
    else:
        print(f"► Config already present: {config_file}")

    # ------------------------------------------------------------------
    # 3c. Export to .pte
    # ------------------------------------------------------------------
    print(f"\n► Exporting to {args.output_pte} …")
    cmd_export = [
        sys.executable, "-m",
        "executorch.examples.models.llama.export_llama",
        "--model",              "qwen3_0_6b",
        "--checkpoint",         converted_bin,
        "--params",             config_file,
        "--output_name",        args.output_pte,
        "-kv",
        "--use_sdpa_with_kv_cache",
        "-X",
        "--xnnpack-extended-ops",
        "--max_context_length", str(args.max_context_length),
        "--max_seq_length",     str(args.max_seq_length_export),
        "--dtype",              "fp32",
        "--metadata",
        '{"get_bos_id":199999, "get_eos_ids":[200020,199999]}',
    ]
    _run(cmd_export, "ExecuTorch export failed.")
    print(f"\n✓ Export complete! Model saved to: {args.output_pte}")
    _print_size(args.output_pte)


# ---------------------------------------------------------------------------
# 4. Helpers
# ---------------------------------------------------------------------------

def _run(cmd, error_msg):
    result = subprocess.run(cmd)
    if result.returncode != 0:
        sys.exit(f"\n[ERROR] {error_msg}\nCommand: {' '.join(cmd)}")


def _print_size(path):
    if os.path.exists(path):
        size_mb = os.path.getsize(path) / (1024 ** 2)
        print(f"   File size: {size_mb:.1f} MB")


# ---------------------------------------------------------------------------
# 5. Main
# ---------------------------------------------------------------------------

def main():
    args = parse_args()

    print("\n🦥  LLM Mobile Deployment — Unsloth + ExecuTorch")
    print(f"    Model  : {args.model}")
    print(f"    Output : {args.output_pte}")

    if not args.skip_training:
        run_training(args)
    else:
        print("\n[--skip-training] Skipping fine-tuning step.")

    run_export(args)

    print("\n" + "=" * 60)
    print("  ALL DONE 🎉")
    print("=" * 60)
    print(f"\n  Next steps:")
    print(f"  • iOS    → bash scripts/deploy_ios_files.sh {args.output_pte} {args.output_dir}/tokenizer.json")
    print(f"  • Android→ bash scripts/deploy_android.sh  {args.output_pte} {args.output_dir}/tokenizer.json")
    print()


if __name__ == "__main__":
    main()
