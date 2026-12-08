"""Generate a fact-bounded six-scene video plan and Mandarin narration."""
import asyncio
import json
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2]))
from tools.agent import client, run_json

ROOT = Path(__file__).parent
RUN_ID = "2026-12-08"
PLAN_SCHEMA = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "story": {"type": "string"},
        "scenes": {"type": "array", "minItems": 6, "maxItems": 6, "items": {"type": "string"}},
        "checks": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["story", "scenes", "checks"],
}
EXECUTION_SCHEMA = {
    "type": "object",
    "additionalProperties": False,
    "properties": {
        "story": {"type": "string"},
        "scenes": {"type": "array", "minItems": 6, "maxItems": 6, "items": {"type": "string"}},
        "narration": {"type": "array", "minItems": 6, "maxItems": 6, "items": {"type": "string"}},
        "checks": {"type": "array", "items": {"type": "string"}},
    },
    "required": ["story", "scenes", "narration", "checks"],
}


async def main():
    facts = json.loads((ROOT / "data/facts.json").read_text())
    async with client() as copilot:
        plan, plan_trace = await run_json(
            copilot,
            "video-planner",
            "用中文规划一段 2 分钟、1080×1920、30fps 的竖屏产品介绍。总计 6 个镜头、每个 20 秒，"
            "依次为：产品亮相、本地 AI 与 3D 图形、15 英寸触控屏、触觉触控板与磁吸 USB-C、"
            "接口一览、维修与可升级存储。scenes 每项只写不超过 16 字的画面标题，不用时间码。"
            "只使用给定的 Microsoft 官方事实；不要把产品称为预发布，不添加价格、续航或性能数字，"
            "也不要推断接口数量或位置。返回故事、6 个标题和验收清单。\n"
            + json.dumps(facts, ensure_ascii=False),
            PLAN_SCHEMA,
            mode="plan",
        )
        execution, trace = await run_json(
            copilot,
            "video-producer",
            "根据以下经核对的公开资料，输出恰好 6 个镜头标题，以及自然、易懂、面向普通观众的普通话口播稿，"
            "按镜头顺序分成 6 段，每段约 75–105 个中文字符。"
            "标题最多16字。整体面向约 2 分钟成片；只陈述所给官网事实。六段依次对应产品开场、本地 AI 与 3D 图形、"
            "15 英寸触控屏、触觉触控板与磁吸 USB-C、接口一览、维修与可升级存储。"
            "触控屏段必须说明只支持触控交互、不支持触控笔输入或 Surface Pen 兼容。"
            "接口段只可明确说三个 USB-C；不可为 USB-A、HDMI、SD 卡读卡器或耳机插孔添加数量或位置。"
            "不得写价格、续航或性能数字，不得声称亲身体验、推测兼容性、保证维修服务，或把产品称为预发布。"
            "结尾可提醒各地配置与服务信息应以当地微软官方页面为准。"
            "不要把教学短片说成微软官方广告。六段分别对应计划中的六个镜头。"
            "不执行文件或网页操作，画面交由本地 HyperFrames 模板生成。\n"
            + json.dumps({"plan": plan, "facts": facts}, ensure_ascii=False),
            EXECUTION_SCHEMA,
        )
    if len(execution["scenes"]) != 6 or any(len(scene) > 16 for scene in execution["scenes"]):
        raise ValueError("必须恰好六个不超过16字的画面标题。")
    narration = execution["narration"]
    if len(narration) != 6 or any(not 75 <= len(paragraph) <= 110 for paragraph in narration):
        raise ValueError("口播稿必须按六个镜头分成六段，每段75至110字。")
    if not 500 <= sum(map(len, narration)) <= 570:
        raise ValueError("口播稿总长度应为500至570字，再通过合成时长验收。")
    unsupported_port_count = re.compile(
        r"(?:一个|一组|一只|1\s*(?:个|组|只)?)\s*(?:USB-A|HDMI|SD(?:卡)?|耳机)",
        re.IGNORECASE,
    )
    if unsupported_port_count.search(" ".join(narration)):
        raise ValueError("口播稿不可为 USB-A、HDMI、SD 卡读卡器或耳机插孔添加未提供的数量。")
    full_narration = " ".join(narration)
    if "预发布" in full_narration:
        raise ValueError("官方来源未说明产品本身为预发布，不能加入该说法。")
    if not re.search(r"(?:不支持|不兼容|不提供).{0,8}(?:触控笔|Surface Pen)", full_narration):
        raise ValueError("口播稿必须说明触控屏不支持触控笔或 Surface Pen。")
    unverified_numeric_claim = re.compile(
        r"(?:¥|￥|\$|人民币\s*\d|\d+(?:\.\d+)?\s*(?:元|美元|小时|天|倍|%|％|GB|TB|GHz|MHz|TOPS|FPS|核|瓦|W|尼特))",
        re.IGNORECASE,
    )
    if unverified_numeric_claim.search(full_narration):
        raise ValueError("口播稿包含未核实的价格、续航或规格数字。")
    (ROOT / f"data/story-{RUN_ID}.json").write_text(
        json.dumps(
            {"plan": plan, "plan_trace": plan_trace, "execution": execution, "trace": trace},
            ensure_ascii=False,
            indent=2,
        )
    )
    (ROOT / f"data/narration-{RUN_ID}.txt").write_text(
        "\n\n".join(narration).strip() + "\n"
    )
    print(
        f"Plan、Autopilot 与口播稿已保存："
        f"Lab2/Code/data/story-{RUN_ID}.json、data/narration-{RUN_ID}.txt"
    )


if __name__ == "__main__":
    asyncio.run(main())
