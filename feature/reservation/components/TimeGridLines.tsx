/**
 * 縦タイムライン（時間が縦軸）の列に引く横の目盛り線。
 *
 * 連続予約を入れるときに1枠ズレやすいので、30分ごとの線をはっきり見せる。
 *   - 正時 (:00) … 太線・濃いめ
 *   - 30分 (:30) … 細線・濃いめ（正時と同じ色）
 *   - 15分 (:15 / :45) … 薄い点線（stepMin=15 のときだけ）
 *
 * 線は pointer-events-none なので、列のクリック・ドラッグ操作には影響しない。
 * 印刷画面（PrintTimeline）も同じ考え方で 正時 > 30分 > 15分 の濃さにしている。
 */
export type TimeGridLineKind = "hour" | "half" | "quarter";

export function timeGridLineKind(min: number): TimeGridLineKind {
  if (min % 60 === 0) return "hour";
  if (min % 30 === 0) return "half";
  return "quarter";
}

const LINE_CLASS: Record<TimeGridLineKind, string> = {
  hour: "border-t-2 border-faint/60",
  half: "border-t border-faint/60",
  quarter: "border-t border-dashed border-line",
};

export function TimeGridLines({
  startMin,
  endMin,
  pxPerMin,
  stepMin,
}: {
  startMin: number;
  endMin: number;
  pxPerMin: number;
  /** 線を引く間隔（分）。15 なら 15分の点線も引く。30 なら 正時と30分だけ。 */
  stepMin: 15 | 30;
}) {
  const lines: number[] = [];
  for (
    let m = Math.ceil(startMin / stepMin) * stepMin;
    m <= endMin;
    m += stepMin
  ) {
    lines.push(m);
  }
  return (
    <>
      {lines.map((m) => (
        <div
          key={m}
          className={`pointer-events-none absolute inset-x-0 ${LINE_CLASS[timeGridLineKind(m)]}`}
          style={{ top: (m - startMin) * pxPerMin }}
        />
      ))}
    </>
  );
}
