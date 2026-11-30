"""Record public capabilities, never authentication tokens."""
import asyncio
import dataclasses
import enum
import importlib.metadata
import json
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from copilot import CopilotClient  # noqa: E402
from tools.agent import runtime  # noqa: E402


def plain(item):
    if dataclasses.is_dataclass(item):
        return dataclasses.asdict(item)
    if isinstance(item, enum.Enum):
        return item.value
    if hasattr(item, "model_dump"):
        return item.model_dump(mode="json")
    return item


async def main():
    async with CopilotClient(connection=runtime()) as client:
        models = [plain(m) for m in await client.list_models()]
        result = {
            "sdk": importlib.metadata.version("github-copilot-sdk"),
            "models": models,
        }
        target = ROOT / "verification" / "capabilities.json"
        target.parent.mkdir(exist_ok=True)
        target.write_text(json.dumps(result, ensure_ascii=False, indent=2, default=str))
        print(target)
        print([m.get("id") if isinstance(m, dict) else getattr(m, "id", m) for m in models])


asyncio.run(main())
