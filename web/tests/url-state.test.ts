import { describe, expect, it } from "vitest";
import { buildShareUrl, parseSessionUrl } from "../src/ui/urlState";

describe("Shareable URL state & GPS privacy guard (spec §8b.3)", () => {
  it("parses city slug, style, form, dark, lang, and scrubDays", () => {
    const parsed = parseSessionUrl("?city=tokyo&style=inkBrush&form=koiStream&dark=1&lang=zh-Hans&scrubDays=14");
    expect(parsed.place?.slug).toBe("tokyo");
    expect(parsed.place?.name).toBe("东京");
    expect(parsed.style).toBe("inkBrush");
    expect(parsed.form).toBe("koiStream");
    expect(parsed.alwaysDark).toBe(true);
    expect(parsed.language).toBe("zh-Hans");
    expect(parsed.scrubDays).toBe(14);
  });

  it("never leaks street-level GPS coordinates when sharing Current Location", () => {
    // Near Shanghai (<50 km): resolves to public city slug
    const nearUrl = buildShareUrl({
      baseHref: "https://clock.example/",
      place: {
        slug: null,
        name: "My Street",
        latitude: 31.23456,
        longitude: 121.47891,
        timeZone: "Asia/Shanghai",
        isCurrentLocation: true,
      },
      style: "auto",
      form: "ambient",
      alwaysDark: false,
      language: "zh-Hans",
      scrubOffsetSec: 0,
    });
    expect(new URL(nearUrl).searchParams.get("city")).toBe("shanghai");
    expect(new URL(nearUrl).searchParams.get("lat")).toBeNull();

    // Far from any bundled city (>50 km): rounds to 0.1 deg (~11 km)
    const remoteUrl = buildShareUrl({
      baseHref: "https://clock.example/",
      place: {
        slug: null,
        name: "Remote Mountain",
        latitude: 44.12891,
        longitude: 88.94321,
        timeZone: "Asia/Shanghai",
        isCurrentLocation: true,
      },
      style: "observatory",
      form: "classic",
      alwaysDark: true,
      language: "en",
      scrubOffsetSec: 3 * 86_400,
    });
    const sp = new URL(remoteUrl).searchParams;
    expect(sp.get("lat")).toBe("44.1");
    expect(sp.get("lon")).toBe("88.9");
    expect(sp.get("dark")).toBe("1");
    expect(sp.get("scrubDays")).toBe("3");
  });
});
