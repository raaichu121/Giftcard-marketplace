import { PrismaClient } from "@prisma/client";
import * as bcrypt from "bcryptjs";

const prisma = new PrismaClient();

async function main() {
  const adminEmail = process.env.BOOTSTRAP_ADMIN_EMAIL;
  const adminPassword = process.env.BOOTSTRAP_ADMIN_PASSWORD;

  if (adminEmail && adminPassword) {
    const exists = await prisma.admin.findUnique({ where: { email: adminEmail } });
    if (!exists) {
      await prisma.admin.create({
        data: {
          username: "admin",
          email: adminEmail,
          password: await bcrypt.hash(adminPassword, 10),
          role: "SUPER_ADMIN",
          permissions: ["CREATE", "READ", "UPDATE", "DELETE"],
        },
      });
      console.log(`Bootstrap admin: ${adminEmail}`);
    }
  } else {
    console.log("Set BOOTSTRAP_ADMIN_EMAIL/PASSWORD to seed admin");
  }
  }

main()
  .then(() => prisma.$disconnect())
  .catch((e) => {
    console.error(e);
    prisma.$disconnect();
    process.exit(1);
  });