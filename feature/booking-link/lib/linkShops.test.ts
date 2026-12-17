import { describe, expect, it } from "vitest";
import {
  linkShopScope,
  normalizeLinkShops,
  parseLinkShopIds,
  selectedShopIds,
  serializeLinkShopIds,
} from "@/feature/booking-link/lib/linkShops";

const brand = [1, 2, 3];

describe("normalizeLinkShops", () => {
  it("全店舗を選んだらブランド共通（今後増える店舗も対象）", () => {
    expect(normalizeLinkShops([3, 1, 2], brand)).toEqual({
      shopId: null,
      shopIds: [],
    });
  });

  it("何も選んでいなければブランド共通", () => {
    expect(normalizeLinkShops([], brand)).toEqual({ shopId: null, shopIds: [] });
  });

  it("1店舗だけならその店舗限定（shopId）", () => {
    expect(normalizeLinkShops([2], brand)).toEqual({ shopId: 2, shopIds: [] });
  });

  it("2店舗以上（全店舗未満）なら shopIds に並べて保存する", () => {
    expect(normalizeLinkShops([3, 1, 3], brand)).toEqual({
      shopId: null,
      shopIds: [1, 3],
    });
  });

  it("ブランド外・削除済みの店舗は落とす", () => {
    expect(normalizeLinkShops([1, 99], brand)).toEqual({
      shopId: 1,
      shopIds: [],
    });
  });

  it("1店舗だけのブランドで選んだらブランド共通", () => {
    expect(normalizeLinkShops([5], [5])).toEqual({ shopId: null, shopIds: [] });
  });
});

describe("parseLinkShopIds / serializeLinkShopIds", () => {
  it("JSON の配列を読み、不正な値は捨てる", () => {
    expect(parseLinkShopIds("[3,1,1,-2,\"x\",2.5]")).toEqual([1, 3]);
    expect(parseLinkShopIds("not json")).toEqual([]);
    expect(parseLinkShopIds('{"a":1}')).toEqual([]);
    expect(parseLinkShopIds(null)).toEqual([]);
  });

  it("2店舗以上のときだけ保存し、それ以外は null", () => {
    expect(serializeLinkShopIds([3, 1])).toBe("[1,3]");
    expect(serializeLinkShopIds([1])).toBeNull();
    expect(serializeLinkShopIds([])).toBeNull();
  });

  it("保存した値をそのまま読み戻せる", () => {
    const json = serializeLinkShopIds([2, 3]);
    expect(parseLinkShopIds(json)).toEqual([2, 3]);
  });
});

describe("linkShopScope", () => {
  it("店舗限定 → その店舗だけ", () => {
    expect(linkShopScope({ shopId: 2, shopIds: [] })).toEqual([2]);
  });

  it("複数店舗 → 選んだ店舗", () => {
    expect(linkShopScope({ shopId: null, shopIds: [1, 3] })).toEqual([1, 3]);
  });

  it("ブランド共通 → null（絞り込まない）", () => {
    expect(linkShopScope({ shopId: null, shopIds: [] })).toBeNull();
  });

  it("shopId があれば shopIds より優先する", () => {
    expect(linkShopScope({ shopId: 2, shopIds: [1, 3] })).toEqual([2]);
  });
});

describe("selectedShopIds（管理画面のチェック状態）", () => {
  it("ブランド共通 → 全店舗にチェック", () => {
    expect(selectedShopIds({ shopId: null, shopIds: [] }, brand)).toEqual(brand);
  });

  it("複数店舗 → 選んだ店舗だけ（削除済みの店舗は外す）", () => {
    expect(selectedShopIds({ shopId: null, shopIds: [1, 4] }, brand)).toEqual([1]);
  });

  it("店舗限定 → その店舗だけ", () => {
    expect(selectedShopIds({ shopId: 3, shopIds: [] }, brand)).toEqual([3]);
  });
});
