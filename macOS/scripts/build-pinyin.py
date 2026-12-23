"""构建离线拼音词典，保留上游列出的第一种读音。"""
import json
from pathlib import Path

source = Path("JustLing/phrase-pinyin-data/pinyin.txt")
words = {}
for line in source.read_text(encoding="utf-8").splitlines():
    line = line.partition("#")[0].strip()
    if line:
        word, reading = line.split(": ", 1)
        words.setdefault(word, reading)

words.update(json.loads(Path("JustLing/pinyin.json").read_text(encoding="utf-8")))
for word, reading in words.items():
    if not word or len(word) != len(reading.split()):
        raise ValueError(f"拼音音节数量错误：{word} {reading}")
Path("build/pinyin.json").write_text(json.dumps(words, ensure_ascii=False), encoding="utf-8")
