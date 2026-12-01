#!/usr/bin/env python3
"""Generates TestFixtures/long.md: about 50,000 words of varied Markdown.

The document is used to check that typing stays smooth in long files. It's
deterministic (fixed random seed), so regenerating it gives the same file.

Usage: python3 scripts/make-long-fixture.py [output path] [word target]
"""
import random
import sys
from pathlib import Path

WORDS = """
manuscript draft page margin ink paper morning window lamp quiet river
stone garden letter chapter sentence harbor lantern autumn winter spring
summer orchard meadow kettle notebook pencil station platform evening
signal compass journey village bridge market library archive story memory
silence weather candle shelf corner street avenue ferry island lighthouse
cloud thunder rain snow frost breeze shadow light color texture rhythm
pattern measure detail outline revision edit write read listen notice
gather wander settle return remember forget arrive depart borrow carry
gentle steady patient careful bright distant narrow ordinary curious
familiar simple honest early late slowly quietly softly almost nearly
""".split()

LANGUAGES = ["swift", "python", "javascript", "sh", ""]


def sentence(rng, emphasis=True):
    count = rng.randint(6, 18)
    words = [rng.choice(WORDS) for _ in range(count)]
    if emphasis and rng.random() < 0.35:
        i = rng.randrange(count)
        style = rng.choice(["*{}*", "**{}**", "`{}`", "~~{}~~", "_{}_"])
        words[i] = style.format(words[i])
    if emphasis and rng.random() < 0.12:
        i = rng.randrange(count)
        words[i] = "[{}](https://example.com/{})".format(words[i], rng.choice(WORDS))
    text = " ".join(words)
    return text[0].upper() + text[1:] + rng.choice([".", ".", ".", "?", "!"])


def paragraph(rng):
    return " ".join(sentence(rng) for _ in range(rng.randint(3, 7)))


def block(rng, index):
    roll = rng.random()
    if roll < 0.55:
        return paragraph(rng)
    if roll < 0.65:
        return "\n".join("- " + sentence(rng) for _ in range(rng.randint(2, 6)))
    if roll < 0.72:
        return "\n".join("{}. {}".format(n + 1, sentence(rng)) for n in range(rng.randint(2, 5)))
    if roll < 0.78:
        return "\n".join("- [{}] {}".format(rng.choice([" ", "x"]), sentence(rng)) for _ in range(rng.randint(2, 4)))
    if roll < 0.85:
        return "\n".join("> " + sentence(rng) for _ in range(rng.randint(1, 4)))
    if roll < 0.92:
        lines = ["let {} = \"{}\"".format(rng.choice(WORDS), rng.choice(WORDS)) for _ in range(rng.randint(2, 8))]
        return "```{}\n{}\n```".format(rng.choice(LANGUAGES), "\n".join(lines))
    if roll < 0.96:
        rows = ["| {} | {} | {} |".format(rng.choice(WORDS), rng.choice(WORDS), rng.randint(1, 999)) for _ in range(rng.randint(2, 6))]
        return "| Name | Kind | Count |\n|---|---|---:|\n" + "\n".join(rows)
    return "---"


def main():
    output = Path(sys.argv[1]) if len(sys.argv) > 1 else Path(__file__).resolve().parent.parent / "TestFixtures" / "long.md"
    target = int(sys.argv[2]) if len(sys.argv) > 2 else 50_000
    rng = random.Random(1987)

    parts = ["# A Long Manuscript", "", "A generated document for testing Genko with long files. " * 2, ""]
    words = 0
    section = 0
    while words < target:
        level = 2 if section % 5 == 0 else 3
        parts.append("{} {} {}".format("#" * level, rng.choice(WORDS).capitalize(), rng.choice(WORDS)))
        parts.append("")
        for i in range(rng.randint(4, 9)):
            text = block(rng, i)
            parts.append(text)
            parts.append("")
            words += len(text.split())
        section += 1

    output.parent.mkdir(parents=True, exist_ok=True)
    output.write_text("\n".join(parts), encoding="utf-8")
    print("Wrote {} ({} words, {} bytes)".format(output, len(output.read_text(encoding="utf-8").split()), output.stat().st_size))


if __name__ == "__main__":
    main()
