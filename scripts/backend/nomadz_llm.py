#!/usr/bin/env python3
"""NOMADZ-0 inference router. Own code, stdlib only.
Cloud first (OpenAI-compatible, key from environment only), PC Ollama fallback.
No secrets in project files. If the cloud key env var is absent, cloud is
skipped silently and local answers.
Use: from nomadz_llm import ask; ask("prompt") -> {ok,lane,model,text}
CLI: python nomadz_llm.py "prompt" [max_tokens]
"""
import json, os, sys, urllib.request, urllib.error

CFG_PATH = os.environ.get("NOMADZ_LLM_CONFIG",
    os.path.join(os.path.dirname(os.path.abspath(__file__)), "llm_config.json"))

def cfg():
    with open(CFG_PATH, encoding="utf-8") as f:
        return json.load(f)

def _post(url, payload, headers, timeout):
    req = urllib.request.Request(url, data=json.dumps(payload).encode(),
        headers={"Content-Type": "application/json", **headers})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return json.loads(r.read().decode())

def ask(prompt, max_tokens=None, system=None, fast=False):
    c = cfg(); timeout = c.get("timeout_seconds", 30)
    max_tokens = int(max_tokens or c.get("max_tokens_default", 256))
    errors = []
    cloud = c.get("cloud", {})
    key = os.environ.get(cloud.get("api_key_env", ""), "")
    if cloud.get("enabled") and key:
        try:
            msgs = ([{"role": "system", "content": system}] if system else []) + \
                   [{"role": "user", "content": prompt}]
            d = _post(cloud["base_url"].rstrip("/") + "/chat/completions",
                {"model": cloud["model"], "messages": msgs, "max_tokens": max_tokens},
                {"Authorization": "Bearer " + key}, timeout)
            return {"ok": True, "lane": "cloud:" + cloud.get("provider", "?"),
                    "model": cloud["model"], "text": d["choices"][0]["message"]["content"]}
        except Exception as e:  # never leak key; error class/code only
            errors.append("cloud " + type(e).__name__ + " " + str(getattr(e, "code", "")))
    else:
        errors.append("cloud skipped: key env absent")
    local = c["local"]; model = local["fast_model"] if fast else local["model"]
    try:
        d = _post(local["base_url"].rstrip("/") + "/api/generate",
            {"model": model, "prompt": (system + "\n" + prompt) if system else prompt,
             "stream": False, "think": False, "options": {"num_predict": max_tokens}}, {}, max(timeout, 120))
        return {"ok": True, "lane": "local:ollama", "model": model,
                "text": d.get("response", ""), "notes": errors}
    except Exception as e:
        errors.append("local " + type(e).__name__)
        return {"ok": False, "lane": "none", "model": model, "text": "", "notes": errors}

if __name__ == "__main__":
    p = sys.argv[1] if len(sys.argv) > 1 else "Say NOMADZ ONLINE and nothing else."
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 32
    print(json.dumps(ask(p, n, fast="--fast" in sys.argv), indent=1))
