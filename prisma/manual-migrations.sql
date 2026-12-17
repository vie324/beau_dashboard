-- スキーマ追加用の DDL（デプロイ時に自動適用される）
--
-- 本番DBが connection pooler 経由で、ビルド時の `prisma db push` がスキップ
-- される構成のため、スキーマに列・テーブルを足したときはここに DDL を追記する。
--
-- ビルド時に prisma/apply-manual-migrations.ts が1文ずつ実行するので、
-- 通常は Supabase SQL Editor での手作業は不要（デプロイすれば反映される）。
-- 手で流したい場合も `psql -f` / SQL Editor にそのまま貼れる。
--
-- すべて `IF NOT EXISTS` 等で冪等にしてあるので、何度実行しても安全。
-- 追記するときも必ず冪等な書き方にすること（毎デプロイ実行されるため）。

-- 2026-05: 予約カードの背景色（PR #63 / Appointment.cardColor）
-- これが未適用だと Prisma が存在しない列を参照し、P2022 で予約画面が
-- 「エラーが発生しました」になる。
ALTER TABLE "Appointment" ADD COLUMN IF NOT EXISTS "cardColor" TEXT;

-- 2026-05: 予約カードの色プリセット（名前付きで色を保存・再利用するため）
-- 予約モーダル / 設定画面「予約枠の色」タブの両方で使う。
-- 未適用だと予約ページや設定ページの保存・読み込みが失敗する。
CREATE TABLE IF NOT EXISTS "CardColorPreset" (
  "id"         SERIAL PRIMARY KEY,
  "shopId"     INTEGER NOT NULL REFERENCES "Shop"("id"),
  "name"       TEXT NOT NULL,
  "hexColor"   TEXT NOT NULL,
  "sortNumber" INTEGER NOT NULL DEFAULT 0,
  "createdAt"  TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"  TIMESTAMP(3)
);
CREATE INDEX IF NOT EXISTS "CardColorPreset_shopId_idx" ON "CardColorPreset"("shopId");

-- 2026-08: メニューごとの対応スタッフ（MenuStaff）
-- 「治療メニューは岡本・久保だけ」「堀口は美容メニューのみ」のように、
-- メニューを担当できるスタッフを限定するための中間テーブル。
-- 行が1件も無いメニューは制限なし（従来どおり全スタッフ対応）なので、
-- 適用しただけでは既存の予約挙動は変わらない。
-- 未適用だと設定画面のメニュー保存・オンライン予約の空き取得が P2021 で失敗する。
CREATE TABLE IF NOT EXISTS "MenuStaff" (
  "id"      SERIAL PRIMARY KEY,
  "menuId"  INTEGER NOT NULL REFERENCES "Menu"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "staffId" INTEGER NOT NULL REFERENCES "Staff"("id") ON UPDATE CASCADE ON DELETE RESTRICT
);
CREATE UNIQUE INDEX IF NOT EXISTS "MenuStaff_menuId_staffId_key" ON "MenuStaff"("menuId", "staffId");
CREATE INDEX IF NOT EXISTS "MenuStaff_staffId_idx" ON "MenuStaff"("staffId");

-- 2026-06: 物販機能（PR #72 / merchandise・在庫・注文・ポイント）
-- スキーマに Customer.pointsBalance / Shop のストアフロント設定 /
-- ProductCategory・Product・ProductReview・InventoryItem・StockMovement・
-- Order・OrderItem・PointTransaction を追加したが、本番は connection pooler
-- 経由で build 時の `prisma db push` がスキップされるため、これらが本番DBに
-- 反映されていない。結果、顧客一覧の getCustomers が存在しない
-- Customer.pointsBalance 列や Order テーブルを参照して P2022/P2021 で失敗し、
-- 顧客ページが「エラーが発生しました」になる（注文・商品・公開販売ページも同様）。
-- 下の DDL を Supabase SQL Editor で流すと解消する。すべて冪等。

-- Customer: 物販ポイント残高
ALTER TABLE "Customer" ADD COLUMN IF NOT EXISTS "pointsBalance" INTEGER NOT NULL DEFAULT 0;

-- Shop: ストアフロント（公開販売ページ）設定
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeSlug" TEXT;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeActive" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeTitle" TEXT;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeDescription" TEXT;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "shippingFee" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "freeShippingThreshold" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "pointRatePercent" INTEGER NOT NULL DEFAULT 0;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "legalInfo" TEXT;
CREATE UNIQUE INDEX IF NOT EXISTS "Shop_storeSlug_key" ON "Shop"("storeSlug");

-- ProductCategory
CREATE TABLE IF NOT EXISTS "ProductCategory" (
  "id"         SERIAL PRIMARY KEY,
  "shopId"     INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "name"       TEXT NOT NULL,
  "sortNumber" INTEGER NOT NULL DEFAULT 0,
  "createdAt"  TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"  TIMESTAMP(3)
);
CREATE INDEX IF NOT EXISTS "ProductCategory_shopId_idx" ON "ProductCategory"("shopId");

-- Product
CREATE TABLE IF NOT EXISTS "Product" (
  "id"          SERIAL PRIMARY KEY,
  "shopId"      INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "categoryId"  INTEGER REFERENCES "ProductCategory"("id") ON UPDATE CASCADE ON DELETE SET NULL,
  "sku"         TEXT,
  "name"        TEXT NOT NULL,
  "description" TEXT,
  "price"       INTEGER NOT NULL DEFAULT 0,
  "cost"        INTEGER NOT NULL DEFAULT 0,
  "taxRate"     INTEGER NOT NULL DEFAULT 10,
  "imageUrls"   TEXT,
  "isPublic"    BOOLEAN NOT NULL DEFAULT true,
  "sortNumber"  INTEGER NOT NULL DEFAULT 0,
  "createdAt"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"   TIMESTAMP(3)
);
CREATE UNIQUE INDEX IF NOT EXISTS "Product_shopId_sku_key" ON "Product"("shopId", "sku");
CREATE INDEX IF NOT EXISTS "Product_shopId_idx" ON "Product"("shopId");

-- ProductReview
CREATE TABLE IF NOT EXISTS "ProductReview" (
  "id"          SERIAL PRIMARY KEY,
  "shopId"      INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "productId"   INTEGER NOT NULL REFERENCES "Product"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "authorName"  TEXT NOT NULL,
  "rating"      INTEGER NOT NULL,
  "title"       TEXT,
  "comment"     TEXT,
  "isPublished" BOOLEAN NOT NULL DEFAULT true,
  "createdAt"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"   TIMESTAMP(3)
);
CREATE INDEX IF NOT EXISTS "ProductReview_shopId_productId_idx" ON "ProductReview"("shopId", "productId");

-- InventoryItem（商品1件につき1行）
CREATE TABLE IF NOT EXISTS "InventoryItem" (
  "id"          SERIAL PRIMARY KEY,
  "shopId"      INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "productId"   INTEGER NOT NULL REFERENCES "Product"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "quantity"    INTEGER NOT NULL DEFAULT 0,
  "safetyStock" INTEGER NOT NULL DEFAULT 0,
  "updatedAt"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE UNIQUE INDEX IF NOT EXISTS "InventoryItem_productId_key" ON "InventoryItem"("productId");
CREATE INDEX IF NOT EXISTS "InventoryItem_shopId_idx" ON "InventoryItem"("shopId");

-- StockMovement（入出庫台帳）
CREATE TABLE IF NOT EXISTS "StockMovement" (
  "id"        SERIAL PRIMARY KEY,
  "shopId"    INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "productId" INTEGER NOT NULL REFERENCES "Product"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "type"      TEXT NOT NULL,
  "qty"       INTEGER NOT NULL,
  "reason"    TEXT,
  "orderId"   INTEGER,
  "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS "StockMovement_shopId_productId_idx" ON "StockMovement"("shopId", "productId");

-- Order（注文）
CREATE TABLE IF NOT EXISTS "Order" (
  "id"              SERIAL PRIMARY KEY,
  "shopId"          INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "orderNo"         TEXT NOT NULL,
  "customerId"      INTEGER REFERENCES "Customer"("id") ON UPDATE CASCADE ON DELETE SET NULL,
  "buyerName"       TEXT NOT NULL,
  "buyerPhone"      TEXT,
  "buyerEmail"      TEXT,
  "buyerCode"       TEXT,
  "fulfillment"     TEXT NOT NULL DEFAULT 'pickup',
  "shippingAddress" TEXT,
  "paymentStatus"   TEXT NOT NULL DEFAULT 'pending',
  "status"          TEXT NOT NULL DEFAULT 'received',
  "subtotal"        INTEGER NOT NULL DEFAULT 0,
  "taxTotal"        INTEGER NOT NULL DEFAULT 0,
  "shippingFee"     INTEGER NOT NULL DEFAULT 0,
  "pointsUsed"      INTEGER NOT NULL DEFAULT 0,
  "pointsEarned"    INTEGER NOT NULL DEFAULT 0,
  "total"           INTEGER NOT NULL DEFAULT 0,
  "note"            TEXT,
  "stripeSessionId" TEXT,
  "stripePaymentId" TEXT,
  "paidAt"          TIMESTAMP(3),
  "createdAt"       TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "updatedAt"       TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"       TIMESTAMP(3)
);
CREATE UNIQUE INDEX IF NOT EXISTS "Order_orderNo_key" ON "Order"("orderNo");
CREATE UNIQUE INDEX IF NOT EXISTS "Order_stripeSessionId_key" ON "Order"("stripeSessionId");
CREATE INDEX IF NOT EXISTS "Order_shopId_createdAt_idx" ON "Order"("shopId", "createdAt");

-- OrderItem（注文明細）
CREATE TABLE IF NOT EXISTS "OrderItem" (
  "id"        SERIAL PRIMARY KEY,
  "orderId"   INTEGER NOT NULL REFERENCES "Order"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "productId" INTEGER REFERENCES "Product"("id") ON UPDATE CASCADE ON DELETE SET NULL,
  "name"      TEXT NOT NULL,
  "unitPrice" INTEGER NOT NULL DEFAULT 0,
  "taxRate"   INTEGER NOT NULL DEFAULT 10,
  "qty"       INTEGER NOT NULL DEFAULT 1
);
CREATE INDEX IF NOT EXISTS "OrderItem_orderId_idx" ON "OrderItem"("orderId");

-- PointTransaction（ポイント台帳）
CREATE TABLE IF NOT EXISTS "PointTransaction" (
  "id"         SERIAL PRIMARY KEY,
  "shopId"     INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "customerId" INTEGER NOT NULL REFERENCES "Customer"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "orderId"    INTEGER REFERENCES "Order"("id") ON UPDATE CASCADE ON DELETE SET NULL,
  "type"       TEXT NOT NULL,
  "points"     INTEGER NOT NULL,
  "reason"     TEXT,
  "createdAt"  TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS "PointTransaction_shopId_customerId_idx" ON "PointTransaction"("shopId", "customerId");

-- 2026-09: 物販EC強化（セール価格・おすすめ・クーポン・ポイント利用・販売ページ設定）
-- Product にセール/おすすめ用の列、Shop に販売ページ設定の列、Order に値引き列を追加し、
-- クーポンテーブルを新設した。未適用だと商品ページ・販売ページ・注文ページが
-- P2022（列なし）/ P2021（テーブルなし）で失敗する。すべて冪等。

-- Product: セール価格（税抜の通常価格）・キャッチコピー・おすすめ
ALTER TABLE "Product" ADD COLUMN IF NOT EXISTS "compareAtPrice" INTEGER;
ALTER TABLE "Product" ADD COLUMN IF NOT EXISTS "tagline" TEXT;
ALTER TABLE "Product" ADD COLUMN IF NOT EXISTS "isFeatured" BOOLEAN NOT NULL DEFAULT false;
ALTER TABLE "Product" ADD COLUMN IF NOT EXISTS "featuredComment" TEXT;

-- Shop: ポイント利用の許可・お知らせ・ヒーロー画像
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "allowPointRedeem" BOOLEAN NOT NULL DEFAULT true;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeAnnouncement" TEXT;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "storeHeroImageUrl" TEXT;

-- Coupon（クーポン）
CREATE TABLE IF NOT EXISTS "Coupon" (
  "id"          SERIAL PRIMARY KEY,
  "shopId"      INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "code"        TEXT NOT NULL,
  "name"        TEXT NOT NULL,
  "type"        TEXT NOT NULL DEFAULT 'percent',
  "value"       INTEGER NOT NULL DEFAULT 0,
  "minSubtotal" INTEGER NOT NULL DEFAULT 0,
  "maxDiscount" INTEGER NOT NULL DEFAULT 0,
  "startsAt"    TIMESTAMP(3),
  "expiresAt"   TIMESTAMP(3),
  "usageLimit"  INTEGER,
  "usedCount"   INTEGER NOT NULL DEFAULT 0,
  "isActive"    BOOLEAN NOT NULL DEFAULT true,
  "showOnStore" BOOLEAN NOT NULL DEFAULT false,
  "note"        TEXT,
  "createdAt"   TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
  "deletedAt"   TIMESTAMP(3)
);
CREATE UNIQUE INDEX IF NOT EXISTS "Coupon_shopId_code_key" ON "Coupon"("shopId", "code");
CREATE INDEX IF NOT EXISTS "Coupon_shopId_idx" ON "Coupon"("shopId");

-- Order: クーポン値引き（pointsUsed は既存列。ポイント利用で実際に使うようになった）
ALTER TABLE "Order" ADD COLUMN IF NOT EXISTS "couponId" INTEGER;
ALTER TABLE "Order" ADD COLUMN IF NOT EXISTS "couponCode" TEXT;
ALTER TABLE "Order" ADD COLUMN IF NOT EXISTS "discountAmount" INTEGER NOT NULL DEFAULT 0;
DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_constraint WHERE conname = 'Order_couponId_fkey'
  ) THEN
    ALTER TABLE "Order"
      ADD CONSTRAINT "Order_couponId_fkey"
      FOREIGN KEY ("couponId") REFERENCES "Coupon"("id")
      ON UPDATE CASCADE ON DELETE SET NULL;
  END IF;
END $$;

-- 2026-09: 予約・キャンセル通知（Notification / Shop.notifyEmail）
-- 予約が入ったとき・キャンセルされたときに Notification を1行作り、画面右上の
-- ベルに出す。Shop.notifyEmail が設定されていればメールも送る。
-- 未適用だと通知の作成が失敗し（P2021/P2022）、ヘッダーのベルは常に空になる。
-- 予約自体は通知の失敗では止まらないが、設定画面の店舗保存は失敗する。すべて冪等。

-- Shop: 通知先メールアドレス・手動登録も通知するか
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "notifyEmail" TEXT;
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "notifyManualBooking" BOOLEAN NOT NULL DEFAULT false;

-- Notification（お知らせベル）
CREATE TABLE IF NOT EXISTS "Notification" (
  "id"            SERIAL PRIMARY KEY,
  "shopId"        INTEGER NOT NULL REFERENCES "Shop"("id") ON UPDATE CASCADE ON DELETE RESTRICT,
  "type"          TEXT NOT NULL,
  "title"         TEXT NOT NULL,
  "body"          TEXT NOT NULL,
  "appointmentId" INTEGER,
  "startAt"       TIMESTAMP(3),
  "readAt"        TIMESTAMP(3),
  "createdAt"     TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX IF NOT EXISTS "Notification_shopId_createdAt_idx" ON "Notification"("shopId", "createdAt");

-- 2026-10: 予約リンクの受付日時の制限（日付限定・期間限定・枠限定・受付期間・定員）
-- BookingLink.schedule に JSON (TEXT) で保存する。NULL = 制限なし（従来どおり）なので、
-- 適用しただけでは既存リンクの挙動は変わらない。
-- 未適用のあいだは予約リンク画面の「受付する日時」が無効になる（公開ページは従来どおり動く）。
ALTER TABLE "BookingLink" ADD COLUMN IF NOT EXISTS "schedule" TEXT;

-- 2026-10: 物販の期間限定ポイント（Shop.pointCampaigns）と送料・付与率の初期値
-- 期間限定ポイントは JSON (TEXT) で保存する。NULL = 期間限定なし（通常の付与率のみ）なので、
-- 適用しただけでは既存店舗の付与ポイントは変わらない。
-- 未適用のあいだは販売ページ設定の「期間限定ポイント」が保存できない（販売・決済は通常の付与率で動く）。
ALTER TABLE "Shop" ADD COLUMN IF NOT EXISTS "pointCampaigns" TEXT;
-- 新しく作る店舗の初期値（送料 780 円・10,000 円以上で送料無料・通常 3% 付与）。
-- 列の既定値を変えるだけで、既存店舗の設定値は書き換えない。
ALTER TABLE "Shop" ALTER COLUMN "shippingFee" SET DEFAULT 780;
ALTER TABLE "Shop" ALTER COLUMN "freeShippingThreshold" SET DEFAULT 10000;
ALTER TABLE "Shop" ALTER COLUMN "pointRatePercent" SET DEFAULT 3;

-- 2026-12: 予約リンクの対象店舗を複数選べるようにする（例: 3院のうち2院だけの予約ページ）
-- BookingLink.shopIds に店舗IDの JSON 配列 (TEXT) を保存する。NULL = 絞り込みなし（従来どおり）
-- なので、適用しただけでは既存リンクの挙動は変わらない。
-- 未適用のあいだは「2店舗以上を選んだ予約リンク」を保存できない（1店舗限定・全店舗は従来どおり）。
ALTER TABLE "BookingLink" ADD COLUMN IF NOT EXISTS "shopIds" TEXT;
