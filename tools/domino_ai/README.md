# Domino chatbot

Developer > Domino chatbot. Type what you want; a small local model turns it into a domino. "Open in creator" shows it,
where you can Try it and Save it (saving only works when the game runs from the Godot editor).

## Use it
1. Install Ollama (https://ollama.com/download) and leave it running.
2. Run the game from the Godot editor, open the chat page.
3. The default model is `domino-bot`, the LoRA trained below. Without it, type `hf.co/qvac/BotPsy-0.8B-GGUFs:Q8_0` in the model box and press "Download model".
   Ollama has no `domino-bot` to download: train and create it first.

The model box takes any Ollama name, e.g. `llama3.2:3b` or `qwen3.5:2b`.

For a new domino ("make a new attack") it asks for what is missing: effect, name, rarity, pips. "cancel" stops.
Plain effects (damage, shield, draw, heal) are read by the game itself; other wording goes to the model.

## Conversation mode
Tick "Conversation": a bigger model (default `qwen3:8b`, about 5 GB, press "Download model" once) gets the whole chat, asks
what is missing and answers questions such as "which dominoes give shield?". The counts come from code, not the model.
It needs more GPU memory and is slower. Untick to go back to the small model.

It can use effects the game already has. A new mechanic still needs a new script in scripts/effects/.
It does not edit the animation or card text of a domino; do that in the creator.

## Score a model
    godot --headless --path . -s tools/domino_ai/eval.gd -- hf.co/qvac/BotPsy-0.8B-GGUFs:Q8_0

Run this BEFORE training, and again after, to see whether the LoRA helped.

## Train a LoRA (only if the score is poor)
The training and conversion steps have not been run yet.

    godot --headless --path . -s tools/domino_ai/make_data.gd -- 3000 domino_train.jsonl
    python -m venv .venv            # then activate it
    pip install -r tools/domino_ai/requirements.txt    # on Windows install the CUDA build of torch (pytorch.org)
    python tools/domino_ai/train_lora.py domino_train.jsonl
    git clone https://github.com/ggml-org/llama.cpp
    pip install -r llama.cpp/requirements/requirements-convert_hf_to_gguf.txt
    python llama.cpp/convert_hf_to_gguf.py domino-lora/merged --outtype q8_0 --outfile domino-lora/domino.gguf

Make `domino-lora/Modelfile` containing the one line `FROM ./domino.gguf`, then
`ollama create domino-bot -f domino-lora/Modelfile` and put `domino-bot` in the chat page's model box.
If its answers are nonsense the chat template was probably not picked up: compare `ollama show --modelfile` with the
original model and copy its template lines.

The generated training data covers common effects only. Add your own examples to make_data.gd for the rest.
