import {
  generateGiftNowCode,
  maskGiftNowCodeInput,
  isValidGiftNowCodeFormat,
  validateGiftNowAmount,
  formatNPR,
  formatDate,
  formatDateTime,
} from "./giftnow";

describe("giftnow utility tests", () => {
  describe("generateGiftNowCode", () => {
    it("should generate a code that matches the prefix and segment structure", () => {
      const code = generateGiftNowCode();
      expect(code).toMatch(/^GN-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{4}-[A-Z2-9]{8}$/);
    });

    it("should not contain confusing characters", () => {
      const code = generateGiftNowCode();
      expect(code).not.toContain("0");
      expect(code).not.toContain("O");
      expect(code).not.toContain("1");
      expect(code).not.toContain("I");
    });
  });

  describe("maskGiftNowCodeInput", () => {
    it("should convert code to uppercase and format with dashes", () => {
      expect(maskGiftNowCodeInput("gnabcdefghijklmnopqrst")).toBe("GN-ABCD-EFGH-JKLM-NPQRST");
      expect(maskGiftNowCodeInput("GN-ABCD-EFGH-JKLM-NPQRST")).toBe("GN-ABCD-EFGH-JKLM-NPQRST");
    });

    it("should strip non-alphanumeric and illegal characters", () => {
      // O, 0, I, 1 should be stripped out by the mask
      expect(maskGiftNowCodeInput("gn10oi")).toBe("GN");
      expect(maskGiftNowCodeInput("gn-abc#$-efg")).toBe("GN-ABCE-FG");
    });
  });

  describe("isValidGiftNowCodeFormat", () => {
    it("should return true for valid codes", () => {
      const code = generateGiftNowCode();
      expect(isValidGiftNowCodeFormat(code)).toBe(true);
      expect(isValidGiftNowCodeFormat("GN-ABCD-EFGH-JKLM-NPQRSTVW")).toBe(true);
    });

    it("should return false for invalid codes", () => {
      expect(isValidGiftNowCodeFormat("")).toBe(false);
      expect(isValidGiftNowCodeFormat("ABCD-EFGH-JKLM-NPQRSTVW")).toBe(false); // missing GN
      expect(isValidGiftNowCodeFormat("GN-1234-5678-ABCD-EFGHIJKL")).toBe(false); // contains 1 (invalid)
    });
  });

  describe("validateGiftNowAmount", () => {
    it("should return null for valid amounts", () => {
      expect(validateGiftNowAmount(100)).toBeNull();
      expect(validateGiftNowAmount(5000)).toBeNull();
      expect(validateGiftNowAmount(100000)).toBeNull();
    });

    it("should return error message for out of bounds amounts", () => {
      expect(validateGiftNowAmount(99)).toContain("Amount must be between NPR 100");
      expect(validateGiftNowAmount(100001)).toContain("Amount must be between NPR 100");
    });

    it("should return error message for non-integer amounts", () => {
      expect(validateGiftNowAmount(150.5)).toBe("Enter a whole rupee amount");
    });
  });

  describe("formatNPR", () => {
    it("should format currency", () => {
      expect(formatNPR(100)).toBe("NPR 100");
      expect(formatNPR(1000)).toBe("NPR 1,000");
      expect(formatNPR(10000)).toBe("NPR 10,000");
      expect(formatNPR(100000)).toBe("NPR 1,00,000");
      expect(formatNPR(1000000)).toBe("NPR 10,00,000");
    });
  });

  describe("formatDate and formatDateTime", () => {
    const isoString = "2026-05-27T10:30:00Z";

    it("should format dates in short English format", () => {
      const formatted = formatDate(isoString);
      expect(formatted).toContain("May");
      expect(formatted).toContain("2026");
    });

    it("should format date time", () => {
      const formatted = formatDateTime(isoString);
      expect(formatted).toContain("May");
      expect(formatted).toContain("2026");
    });
  });
});