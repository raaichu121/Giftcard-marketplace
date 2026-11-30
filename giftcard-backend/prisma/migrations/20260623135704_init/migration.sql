-- CreateEnum
CREATE TYPE "GiftCardType" AS ENUM ('DIGITAL', 'PHYSICAL', 'CORPORATE_BULK');

-- CreateEnum
CREATE TYPE "GiftCardStatus" AS ENUM ('ACTIVE', 'FULLY_REDEEMED', 'CANCELLED');

-- CreateEnum
CREATE TYPE "AuditOperation" AS ENUM ('CREDIT', 'DEBIT', 'ADMIN_CANCEL_DEBIT', 'REFUND_CREDIT');

-- CreateEnum
CREATE TYPE "AdminRole" AS ENUM ('SUPER_ADMIN', 'ADMIN', 'MODERATOR');

-- CreateTable
CREATE TABLE "customers" (
    "id" UUID NOT NULL,
    "email" TEXT NOT NULL,
    "name" TEXT NOT NULL,
    "googleId" TEXT,
    "avatarUrl" TEXT,
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "lastLogin" TIMESTAMP(3),
    "metadata" JSONB NOT NULL DEFAULT '{}',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "customers_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "admins" (
    "id" UUID NOT NULL,
    "username" TEXT NOT NULL,
    "email" TEXT NOT NULL,
    "password" TEXT NOT NULL,
    "role" "AdminRole" NOT NULL DEFAULT 'ADMIN',
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "lastLogin" TIMESTAMP(3),
    "permissions" JSONB NOT NULL DEFAULT '[]',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "admins_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_batches" (
    "id" UUID NOT NULL,
    "name" TEXT NOT NULL,
    "totalCards" INTEGER NOT NULL,
    "totalAmount" DECIMAL(14,2) NOT NULL,
    "createdByAdminId" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "giftnow_batches_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_cards" (
    "id" UUID NOT NULL,
    "code" VARCHAR(32) NOT NULL,
    "type" "GiftCardType" NOT NULL,
    "amount" DECIMAL(12,2) NOT NULL,
    "status" "GiftCardStatus" NOT NULL DEFAULT 'ACTIVE',
    "purchasedByAccountId" UUID,
    "purchaserName" TEXT,
    "purchaserEmail" TEXT,
    "isCustomerPurchase" BOOLEAN NOT NULL DEFAULT false,
    "redeemedByAccountId" UUID,
    "recipientEmail" TEXT,
    "personalMessage" TEXT,
    "deliveryAddress" JSONB,
    "batchId" UUID,
    "cardDesignId" UUID,
    "redeemedAt" TIMESTAMP(3),
    "cancelledAt" TIMESTAMP(3),
    "pinHash" VARCHAR(72),
    "pinAttempts" INTEGER NOT NULL DEFAULT 0,
    "qrCode" TEXT,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "giftnow_cards_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_wallets" (
    "id" UUID NOT NULL,
    "accountId" UUID NOT NULL,
    "balance" DECIMAL(12,2) NOT NULL DEFAULT 0,
    "totalCredited" DECIMAL(12,2) NOT NULL DEFAULT 0,
    "totalDebited" DECIMAL(12,2) NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "giftnow_wallets_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_audit_logs" (
    "id" UUID NOT NULL,
    "accountId" UUID NOT NULL,
    "giftCardId" UUID,
    "orderId" VARCHAR(64),
    "operation" "AuditOperation" NOT NULL,
    "amount" DECIMAL(12,2) NOT NULL,
    "balanceBefore" DECIMAL(12,2) NOT NULL,
    "balanceAfter" DECIMAL(12,2) NOT NULL,
    "performedBy" UUID NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "giftnow_audit_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_otps" (
    "id" UUID NOT NULL,
    "email" VARCHAR(255),
    "phone" VARCHAR(50),
    "code" VARCHAR(6) NOT NULL,
    "attempts" INTEGER NOT NULL DEFAULT 0,
    "expiresAt" TIMESTAMP(3) NOT NULL,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "giftnow_otps_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_occasions" (
    "id" UUID NOT NULL,
    "slug" VARCHAR(50) NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "nepali" VARCHAR(100),
    "emoji" VARCHAR(10),
    "color" VARCHAR(10) NOT NULL DEFAULT '#2563eb',
    "isActive" BOOLEAN NOT NULL DEFAULT true,
    "order" INTEGER NOT NULL DEFAULT 0,
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "giftnow_occasions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "giftnow_occasion_cards" (
    "id" UUID NOT NULL,
    "occasionId" UUID NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "imagePath" VARCHAR(255) NOT NULL,
    "isDefault" BOOLEAN NOT NULL DEFAULT false,
    "valueBox" JSONB NOT NULL,
    "valueColor" VARCHAR(10) NOT NULL DEFAULT '#1a1a2e',
    "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updatedAt" TIMESTAMP(3) NOT NULL,

    CONSTRAINT "giftnow_occasion_cards_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "customers_email_key" ON "customers"("email");

-- CreateIndex
CREATE UNIQUE INDEX "customers_googleId_key" ON "customers"("googleId");

-- CreateIndex
CREATE UNIQUE INDEX "admins_username_key" ON "admins"("username");

-- CreateIndex
CREATE UNIQUE INDEX "admins_email_key" ON "admins"("email");

-- CreateIndex
CREATE UNIQUE INDEX "giftnow_cards_code_key" ON "giftnow_cards"("code");

-- CreateIndex
CREATE INDEX "giftnow_cards_purchasedByAccountId_idx" ON "giftnow_cards"("purchasedByAccountId");

-- CreateIndex
CREATE INDEX "giftnow_cards_redeemedByAccountId_idx" ON "giftnow_cards"("redeemedByAccountId");

-- CreateIndex
CREATE INDEX "giftnow_cards_batchId_idx" ON "giftnow_cards"("batchId");

-- CreateIndex
CREATE INDEX "giftnow_cards_status_idx" ON "giftnow_cards"("status");

-- CreateIndex
CREATE INDEX "giftnow_cards_type_idx" ON "giftnow_cards"("type");

-- CreateIndex
CREATE UNIQUE INDEX "giftnow_wallets_accountId_key" ON "giftnow_wallets"("accountId");

-- CreateIndex
CREATE INDEX "giftnow_audit_logs_accountId_idx" ON "giftnow_audit_logs"("accountId");

-- CreateIndex
CREATE INDEX "giftnow_audit_logs_createdAt_idx" ON "giftnow_audit_logs"("createdAt");

-- CreateIndex
CREATE INDEX "giftnow_audit_logs_giftCardId_idx" ON "giftnow_audit_logs"("giftCardId");

-- CreateIndex
CREATE INDEX "giftnow_otps_email_idx" ON "giftnow_otps"("email");

-- CreateIndex
CREATE INDEX "giftnow_otps_phone_idx" ON "giftnow_otps"("phone");

-- CreateIndex
CREATE UNIQUE INDEX "giftnow_occasions_slug_key" ON "giftnow_occasions"("slug");

-- CreateIndex
CREATE INDEX "giftnow_occasion_cards_occasionId_idx" ON "giftnow_occasion_cards"("occasionId");

-- AddForeignKey
ALTER TABLE "giftnow_cards" ADD CONSTRAINT "giftnow_cards_batchId_fkey" FOREIGN KEY ("batchId") REFERENCES "giftnow_batches"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "giftnow_cards" ADD CONSTRAINT "giftnow_cards_cardDesignId_fkey" FOREIGN KEY ("cardDesignId") REFERENCES "giftnow_occasion_cards"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "giftnow_wallets" ADD CONSTRAINT "giftnow_wallets_accountId_fkey" FOREIGN KEY ("accountId") REFERENCES "customers"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "giftnow_audit_logs" ADD CONSTRAINT "giftnow_audit_logs_giftCardId_fkey" FOREIGN KEY ("giftCardId") REFERENCES "giftnow_cards"("id") ON DELETE SET NULL ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "giftnow_occasion_cards" ADD CONSTRAINT "giftnow_occasion_cards_occasionId_fkey" FOREIGN KEY ("occasionId") REFERENCES "giftnow_occasions"("id") ON DELETE CASCADE ON UPDATE CASCADE;