import { describe, expect, it } from "vitest";
import { getCompanyStatusLabel, getNextCompanyStatus, isCompanyActive } from "@/lib/companyStatus";

describe("company status controls", () => {
  it("sends the backend-supported inactive status when suspending an active company", () => {
    expect(getNextCompanyStatus("active")).toBe("inactive");
  });

  it("allows an inactive company to be reactivated", () => {
    expect(getNextCompanyStatus("inactive")).toBe("active");
  });

  it("shows inactive companies as suspended, not as active", () => {
    expect(isCompanyActive("inactive")).toBe(false);
    expect(getCompanyStatusLabel("inactive")).toBe("Suspended");
  });
});