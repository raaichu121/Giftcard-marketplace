-- AlterTable
ALTER TABLE "giftnow_cards" ADD COLUMN     "deliveryChannel" TEXT NOT NULL DEFAULT 'EMAIL',
ADD COLUMN     "recipientPhone" VARCHAR(30);

-- CreateTable
CREATE TABLE "giftnow_settings" (
    "id" UUID NOT NULL,
    "key" VARCHAR(100) NOT NULL,
    "value" JSONB NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "giftnow_settings_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "giftnow_settings_key_key" ON "giftnow_settings"("key");
