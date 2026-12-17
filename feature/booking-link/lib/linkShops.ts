/**
 * 予約リンクの「対象店舗」。
 *
 *   shopId != null                   … その1店舗限定（従来どおり）
 *   shopId == null・shopIds が空      … ブランド共通（全店舗から来店者が選ぶ。今後増えた店舗も含む）
 *   shopId == null・shopIds が2店舗以上 … 選んだ店舗だけ（例: 3院のうち2院。来店者がその中から選ぶ）
 *
 * shopIds は BookingLink.shopIds に JSON (TEXT) で保存する（例: "[1,3]"）。
 * 管理画面・公開ページ・サーバーの予約登録のすべてから使うので、純粋な関数だけを置く。
 */

export type LinkShops = { shopId: number | null; shopIds: number[] };

function uniqSortedIds(values: unknown[]): number[] {
  return [
    ...new Set(
      values.filter((v): v is number => Number.isInteger(v) && (v as number) > 0),
    ),
  ].sort((a, b) => a - b);
}

/** BookingLink.shopIds（JSON TEXT）を読む。読めなければ空（= 絞り込みなし）。 */
export function parseLinkShopIds(raw: string | null | undefined): number[] {
  if (!raw) return [];
  try {
    const v = JSON.parse(raw);
    return Array.isArray(v) ? uniqSortedIds(v) : [];
  } catch {
    return [];
  }
}

/** 保存用の JSON。2店舗以上のときだけ書き、それ以外は null。 */
export function serializeLinkShopIds(ids: number[]): string | null {
  const v = uniqSortedIds(ids);
  return v.length >= 2 ? JSON.stringify(v) : null;
}

/**
 * 管理画面で選んだ店舗を保存する形にそろえる。brandShopIds はブランドの（未削除の）全店舗。
 *   - 0店舗、またはブランドの全店舗 → ブランド共通
 *   - 1店舗 → その店舗限定
 *   - 2店舗以上 → 選んだ店舗だけ
 * ブランド外・削除済みの店舗は brandShopIds に無いので落とす。
 */
export function normalizeLinkShops(
  selected: number[],
  brandShopIds: number[],
): LinkShops {
  const brand = new Set(brandShopIds);
  const picked = uniqSortedIds(selected).filter((id) => brand.has(id));
  if (picked.length === 0 || picked.length === brand.size) {
    return { shopId: null, shopIds: [] };
  }
  if (picked.length === 1) return { shopId: picked[0], shopIds: [] };
  return { shopId: null, shopIds: picked };
}

/** リンクで選べる店舗の ID。null = ブランドの全店舗。 */
export function linkShopScope(link: LinkShops): number[] | null {
  if (link.shopId != null) return [link.shopId];
  return link.shopIds.length ? link.shopIds : null;
}

/** 管理画面のチェック状態（保存済みのリンク → 選ばれている店舗）。 */
export function selectedShopIds(link: LinkShops, brandShopIds: number[]): number[] {
  const scope = linkShopScope(link);
  if (!scope) return [...brandShopIds];
  const brand = new Set(brandShopIds);
  return scope.filter((id) => brand.has(id));
}
