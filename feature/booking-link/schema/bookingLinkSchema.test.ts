import { describe, expect, it } from "vitest";
import {
  bookingLinkSchema,
  linkScheduleSchema,
} from "@/feature/booking-link/schema/bookingLinkSchema";
import {
  emptySchedule,
  type LinkSchedule,
} from "@/feature/booking-link/lib/schedule";

const parse = (patch: Partial<LinkSchedule>) =>
  linkScheduleSchema.safeParse({ ...emptySchedule(), ...patch });

const firstError = (patch: Partial<LinkSchedule>) => {
  const r = parse(patch);
  return r.success ? null : r.error.issues[0]?.message;
};

describe("linkScheduleSchema", () => {
  it("制限なし・2枠限定はそのまま通る", () => {
    expect(parse({}).success).toBe(true);
    const r = parse({
      mode: "slots",
      slots: [
        { date: "2026-10-21", time: "14:15" },
        { date: "2026-10-21", time: "16:15" },
      ],
      slotCapacity: 1,
    });
    expect(r.success).toBe(true);
  });

  it("期間限定は開始日か終了日が必要で、終了日は開始日以降", () => {
    expect(firstError({ mode: "range" })).toBe(
      "期間の開始日か終了日を入力してください",
    );
    expect(firstError({ mode: "range", from: "2026-10-31", to: "2026-10-01" })).toBe(
      "期間の終了日は開始日以降にしてください",
    );
    expect(parse({ mode: "range", from: "2026-10-01" }).success).toBe(true);
    expect(parse({ mode: "range", from: "2026-10-01", to: "2026-10-01" }).success).toBe(true);
  });

  it("日付限定・枠限定は1つ以上必要", () => {
    expect(firstError({ mode: "dates" })).toBe(
      "予約を受け付ける日を1日以上選んでください",
    );
    expect(firstError({ mode: "slots" })).toBe(
      "受け付ける枠を1つ以上追加してください",
    );
  });

  it("時間帯・受付期間の前後関係", () => {
    expect(firstError({ timeFrom: "12:00", timeTo: "10:00" })).toBe(
      "時間帯の終わりは始まり以降にしてください",
    );
    expect(
      firstError({ openAt: "2026-10-20T10:00", closeAt: "2026-10-20T10:00" }),
    ).toBe("受付期間の終了は開始より後にしてください");
  });

  it("受け付けない開始時刻は HH:mm で、上限まで", () => {
    expect(parse({ excludedTimes: ["13:00", "19:00"] }).success).toBe(true);
    expect(parse({ excludedTimes: ["13時"] }).success).toBe(false);
    const all = Array.from({ length: 97 }, (_, i) =>
      `${String(Math.floor((i * 15) / 60) % 24).padStart(2, "0")}:${String((i * 15) % 60).padStart(2, "0")}`,
    );
    expect(firstError({ excludedTimes: all })).toBe(
      "受け付けない開始時刻は96件まで登録できます",
    );
  });

  it("実在しない日付・時刻・不正な件数は弾く", () => {
    expect(parse({ mode: "dates", dates: ["2026-02-30"] }).success).toBe(false);
    expect(
      parse({ mode: "slots", slots: [{ date: "2026-10-21", time: "24:00" }] }).success,
    ).toBe(false);
    expect(firstError({ slotCapacity: 0 })).toBe(
      "1枠あたりの受付数は1以上で入力してください",
    );
    expect(firstError({ maxBookings: 2.5 })).toBe(
      "受付数の上限は整数で入力してください",
    );
  });

  it("オブジェクト以外は読み取れないエラー", () => {
    const r = linkScheduleSchema.safeParse(null);
    expect(r.success).toBe(false);
    expect(r.success ? "" : r.error.issues[0]?.message).toBe(
      "受付する日時の設定を読み取れませんでした",
    );
  });
});

describe("bookingLinkSchema の対象店舗", () => {
  const base = { slug: "two-clinics", name: "2院の予約ページ" };

  it("チェックした店舗の ID を受け取る", () => {
    const r = bookingLinkSchema.safeParse({ ...base, shopIds: ["1", 3] });
    expect(r.success && r.data.shopIds).toEqual([1, 3]);
  });

  it("1つも選んでいなければエラー", () => {
    const r = bookingLinkSchema.safeParse({ ...base, shopIds: [] });
    expect(r.success ? null : r.error.issues[0]?.message).toBe(
      "対象店舗を1つ以上選んでください",
    );
  });

  it("送られてこなければ未指定（古い画面からの保存は shopId で決める）", () => {
    const r = bookingLinkSchema.safeParse({ ...base, shopId: 2 });
    expect(r.success && r.data.shopIds).toBeUndefined();
    expect(r.success && r.data.shopId).toBe(2);
  });
});
