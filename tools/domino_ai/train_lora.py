"""Fine-tune a small model on the file make_data.gd writes, then merge the LoRA into the model.
NOT YET RUN ON A REAL MODEL: expect to adjust it. See README.md."""
import argparse, json, os, random

if os.name == "nt":  # the hub kernels need triton, which Windows does not have
    os.environ.setdefault("USE_HUB_KERNELS", "NO")

import torch
from peft import LoraConfig, get_peft_model
from transformers import AutoModelForCausalLM, AutoTokenizer, Trainer, TrainingArguments

p = argparse.ArgumentParser()
p.add_argument("data")
p.add_argument("--base", default="qvac/BotPsy-0.8B")
p.add_argument("--out", default="domino-lora")
p.add_argument("--epochs", type=float, default=2)
p.add_argument("--batch", type=int, default=4)
args = p.parse_args()

tok = AutoTokenizer.from_pretrained(args.base)


def encode(row):
    msgs = row["messages"]
    kw = dict(tokenize=False, enable_thinking=False)
    prompt = tok.apply_chat_template(msgs[:-1], add_generation_prompt=True, **kw)
    full = tok.apply_chat_template(msgs, **kw)
    ids = tok(full, add_special_tokens=False).input_ids
    n = len(tok(prompt, add_special_tokens=False).input_ids)
    return {"input_ids": ids, "labels": [-100] * n + ids[n:]}  # learn only the answer


def collate(batch):
    width = max(len(b["input_ids"]) for b in batch)
    pad = lambda key, v: torch.tensor([b[key] + [v] * (width - len(b[key])) for b in batch])
    ids = pad("input_ids", tok.pad_token_id or 0)
    mask = torch.tensor([[1] * len(b["input_ids"]) + [0] * (width - len(b["input_ids"])) for b in batch])
    return {"input_ids": ids, "labels": pad("labels", -100), "attention_mask": mask}


with open(args.data, encoding="utf-8") as f:
    rows = [encode(json.loads(line)) for line in f]
random.seed(0)
random.shuffle(rows)

model = AutoModelForCausalLM.from_pretrained(args.base, dtype=torch.bfloat16)
model = get_peft_model(model, LoraConfig(r=16, lora_alpha=32, lora_dropout=0.05,
                                         target_modules="all-linear", task_type="CAUSAL_LM"))
model.print_trainable_parameters()
model.enable_input_require_grads()  # needed by gradient checkpointing with LoRA
Trainer(model=model, data_collator=collate, train_dataset=rows,
        args=TrainingArguments(output_dir=args.out + "/checkpoints", num_train_epochs=args.epochs,
                               per_device_train_batch_size=args.batch, gradient_accumulation_steps=4,
                               learning_rate=2e-4, bf16=True, gradient_checkpointing=True, logging_steps=20, save_strategy="epoch",
                               report_to="none", remove_unused_columns=False)).train()
model.save_pretrained(args.out + "/adapter")
model.merge_and_unload().save_pretrained(args.out + "/merged")
tok.save_pretrained(args.out + "/merged")
print("Merged model in", args.out + "/merged")
