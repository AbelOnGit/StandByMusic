from pathlib import Path

from PIL import Image, ImageDraw


SIZE = 1024
OUTPUT = (
    Path(__file__).resolve().parents[1]
    / "StandByMusic"
    / "Assets.xcassets"
    / "AppIcon.appiconset"
    / "icon.png"
)


def main():
    image = Image.new("RGB", (SIZE, SIZE))
    pixels = image.load()
    start = (30, 6, 20)
    end = (76, 28, 112)

    for y in range(SIZE):
        for x in range(SIZE):
            amount = (x + y) / (2 * (SIZE - 1))
            pixels[x, y] = tuple(
                round(start[channel] + (end[channel] - start[channel]) * amount)
                for channel in range(3)
            )

    draw = ImageDraw.Draw(image)
    draw.rounded_rectangle(
        (224, 224, 800, 800),
        radius=142,
        outline=(255, 255, 255),
        width=34,
    )
    draw.polygon(
        ((438, 370), (438, 654), (672, 512)),
        fill=(255, 255, 255),
    )

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    image.save(OUTPUT, format="PNG", optimize=True)
    print(f"Created {OUTPUT}")


if __name__ == "__main__":
    main()
