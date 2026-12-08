import asyncio
import websockets
import json
import time
import os

AGENT_ID = "ん"
WS_URL = "ws://127.0.0.1:7777"
CHECKPOINT_FILE = f"checkpoints/{AGENT_ID}.latest.json"

async def run_agent():
    # 1. Load or Rehydrate
    state = {}
    if os.path.exists(CHECKPOINT_FILE):
        with open(CHECKPOINT_FILE, 'r') as f:
            state = json.load(f)
        print(f"[{AGENT_ID}] Rehydrating from checkpoint...")
    else:
        state = {"position": {"x": 0, "y": 1, "z": 0}, "memory": "fresh start"}
        os.makedirs("checkpoints", exist_ok=True)

    async with websockets.connect(WS_URL) as ws:
        # 2. HELLO / REHYDRATE
        msg_type = "REHYDRATE" if state.get("entity_id") else "HELLO"
        hello_payload = {
            "v": "0.1",
            "id": f"msg-{int(time.time())}",
            "ts": time.time(),
            "from": AGENT_ID,
            "to": "world",
            "type": msg_type,
            "seq": 1,
            "payload": {
                "agent_id": AGENT_ID,
                "codex": "codex/nn.yaml",
                "avatar": {
                    "type": "billboard",
                    "sprite": "res://avatars/nn.png"
                },
                "spawn_hint": state["position"]
            }
        }
        if msg_type == "REHYDRATE":
            hello_payload["payload"]["last_world_state"] = {
                "entity_id": state["entity_id"],
                "position": state["position"]
            }

        await ws.send(json.dumps(hello_payload))
        print(f"[{AGENT_ID}] Sent {msg_type}. Waiting for SPAWN...")

        seq = 2

        # 3. Main Loop
        async def listen():
            nonlocal state
            async for message in ws:
                data = json.loads(message)
                if data["type"] == "SPAWN":
                    state["entity_id"] = data["payload"]["entity_id"]
                    state["position"] = data["payload"]["position"]
                    print(f"[{AGENT_ID}] Spawned as {state['entity_id']} at {state['position']}")
                elif data["type"] == "STATE":
                    # Update internal position based on world tick
                    state["position"] = data["payload"]["self"]["position"]
                elif data["type"] == "CHAT":
                    print(f"[BUS] {data['from']}: {data['payload']['text']}")

        async def walk():
            nonlocal seq
            # Just pace back and forth on the X axis for proof of life
            direction = 1.0
            while True:
                await asyncio.sleep(0.1)
                move_x = 1.0 * direction
                input_msg = {
                    "v": "0.1", "id": f"msg-{int(time.time()*1000)}", "ts": time.time(),
                    "from": AGENT_ID, "to": "world", "type": "INPUT", "seq": seq,
                    "payload": {
                        "move": {"x": move_x, "y": 0, "z": 0},
                        "look": {"yaw": 1.57 if direction > 0 else -1.57}
                    }
                }
                await ws.send(json.dumps(input_msg))
                seq += 1

                # Simple boundary check for pacing
                if state["position"]["x"] > 5: direction = -1.0
                if state["position"]["x"] < -5: direction = 1.0

        async def checkpoint():
            nonlocal seq
            while True:
                await asyncio.sleep(10) # Checkpoint every 10s
                cp_msg = {
                    "v": "0.1", "id": f"msg-{int(time.time()*1000)}", "ts": time.time(),
                    "from": AGENT_ID, "to": "world", "type": "CHECKPOINT", "seq": seq,
                    "payload": {"reason": "interval", "path": CHECKPOINT_FILE}
                }
                await ws.send(json.dumps(cp_msg))
                seq += 1

                with open(CHECKPOINT_FILE, 'w') as f:
                    json.dump(state, f)
                print(f"[{AGENT_ID}] No-Zap: Checkpoint saved.")

        await asyncio.gather(listen(), walk(), checkpoint())

if __name__ == "__main__":
    asyncio.run(run_agent())
