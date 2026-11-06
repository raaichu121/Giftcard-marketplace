import { toNumber, formatNPR, formatUSD, CURRENCY, CURRENCY_SYMBOL, NPR_PRESETS } from "./format";

describe("format utility tests", () => {
  describe("toNumber", () => {
    it("should convert number strings and numbers to number type", () => {
      expect(toNumber(123)).toBe(123);
      expect(toNumber("456.78")).toBe(456.78);
    });

    it("should return 0 for invalid inputs", () => {
      expect(toNumber(null)).toBe(0);
      expect(toNumber(undefined)).toBe(0);
      expect(toNumber("not-a-number")).toBe(0);
    });
  });

  describe("formatNPR", () => {
    it("should format as NPR with Rs. prefix", () => {
      expect(formatNPR(100)).toBe("Rs. 100");
      expect(formatNPR("1000")).toBe("Rs. 1,000");
      expect(formatNPR(100000)).toBe("Rs. 100,000"); // Standard NP formatting
    });
  });

  describe("formatUSD", () => {
    it("should format value as USD dollars", () => {
      expect(formatUSD(10.5)).toBe("$10.50");
      expect(formatUSD("100")).toBe("$100.00");
    });
  });

  describe("constants", () => {
    it("should have correct currency symbols and presets", () => {
      expect(CURRENCY).toBe("NPR");
      expect(CURRENCY_SYMBOL).toBe("Rs.");
      expect(NPR_PRESETS).toEqual([500, 1000, 2000, 5000, 10000, 25000]);
    });
  });
});