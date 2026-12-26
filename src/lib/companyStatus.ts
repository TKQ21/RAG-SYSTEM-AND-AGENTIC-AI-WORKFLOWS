export const isCompanyActive = (status: string | null | undefined): boolean => status === "active";

export const getNextCompanyStatus = (status: string | null | undefined): "active" | "inactive" =>
  isCompanyActive(status) ? "inactive" : "active";

export const getCompanyStatusLabel = (status: string | null | undefined): "Active" | "Suspended" =>
  isCompanyActive(status) ? "Active" : "Suspended";