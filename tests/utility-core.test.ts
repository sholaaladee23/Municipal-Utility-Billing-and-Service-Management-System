import { describe, it, expect, beforeEach } from "vitest"

describe("Utility Core Contract Tests", () => {
  let contractState = {
    nextCustomerId: 1,
    nextAccountId: 1000,
    customers: new Map(),
    customerWallets: new Map(),
    utilityAccounts: new Map(),
    customerAccounts: new Map(),
    administrators: new Map(),
    serviceConfigs: new Map(),
  }
  
  beforeEach(() => {
    // Reset contract state before each test
    contractState = {
      nextCustomerId: 1,
      nextAccountId: 1000,
      customers: new Map(),
      customerWallets: new Map(),
      utilityAccounts: new Map(),
      customerAccounts: new Map(),
      administrators: new Map(),
      serviceConfigs: new Map(),
    }
  })
  
  describe("Service Configuration Initialization", () => {
    it("should initialize service configurations successfully", () => {
      const result = initializeServiceConfigs(contractState)
      
      expect(result.success).toBe(true)
      expect(contractState.serviceConfigs.size).toBe(3)
      expect(contractState.serviceConfigs.get("1-water")).toEqual({
        name: "Water Service",
        baseRate: 50,
        connectionFee: 100,
        depositRequired: 200,
        active: true,
      })
    })
    
    it("should fail if not called by owner", () => {
      const result = initializeServiceConfigs(contractState, "non-owner")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-NOT-AUTHORIZED")
    })
  })
  
  describe("Customer Registration", () => {
    it("should register new customer successfully", () => {
      const customerData = {
        name: "John Doe",
        address: "123 Main St",
        phone: "555-0123",
        email: "john@example.com",
      }
      
      const result = registerCustomer(contractState, customerData, "customer-wallet")
      
      expect(result.success).toBe(true)
      expect(result.customerId).toBe(1)
      expect(contractState.customers.get(1)).toEqual({
        ...customerData,
        registrationDate: expect.any(Number),
        status: "active",
        walletAddress: "customer-wallet",
      })
      expect(contractState.nextCustomerId).toBe(2)
    })
    
    it("should fail with invalid input data", () => {
      const invalidData = {
        name: "",
        address: "123 Main St",
        phone: "555-0123",
        email: "john@example.com",
      }
      
      const result = registerCustomer(contractState, invalidData, "customer-wallet")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-INVALID-INPUT")
    })
    
    it("should fail if customer already exists", () => {
      const customerData = {
        name: "John Doe",
        address: "123 Main St",
        phone: "555-0123",
        email: "john@example.com",
      }
      
      registerCustomer(contractState, customerData, "customer-wallet")
      const result = registerCustomer(contractState, customerData, "customer-wallet")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-CUSTOMER-EXISTS")
    })
  })
  
  describe("Utility Account Creation", () => {
    beforeEach(() => {
      initializeServiceConfigs(contractState)
      registerCustomer(
          contractState,
          {
            name: "John Doe",
            address: "123 Main St",
            phone: "555-0123",
            email: "john@example.com",
          },
          "customer-wallet",
      )
    })
    
    it("should create utility account successfully", () => {
      const accountData = {
        customerId: 1,
        serviceType: 1, // Water
        serviceAddress: "123 Main St",
        meterNumber: "W12345",
      }
      
      const result = createUtilityAccount(contractState, accountData, "customer-wallet")
      
      expect(result.success).toBe(true)
      expect(result.accountId).toBe(1000)
      expect(contractState.utilityAccounts.get(1000)).toEqual({
        customerId: 1,
        serviceType: 1,
        serviceAddress: "123 Main St",
        meterNumber: "W12345",
        connectionDate: expect.any(Number),
        status: "pending",
        depositAmount: 200,
        monthlyRate: 50,
      })
    })
    
    it("should fail with invalid service type", () => {
      const accountData = {
        customerId: 1,
        serviceType: 99, // Invalid
        serviceAddress: "123 Main St",
        meterNumber: "W12345",
      }
      
      const result = createUtilityAccount(contractState, accountData, "customer-wallet")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-INVALID-SERVICE-TYPE")
    })
    
    it("should fail if account already exists for service type", () => {
      const accountData = {
        customerId: 1,
        serviceType: 1,
        serviceAddress: "123 Main St",
        meterNumber: "W12345",
      }
      
      createUtilityAccount(contractState, accountData, "customer-wallet")
      const result = createUtilityAccount(contractState, accountData, "customer-wallet")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-ACCOUNT-EXISTS")
    })
  })
  
  describe("Account Management", () => {
    beforeEach(() => {
      initializeServiceConfigs(contractState)
      registerCustomer(
          contractState,
          {
            name: "John Doe",
            address: "123 Main St",
            phone: "555-0123",
            email: "john@example.com",
          },
          "customer-wallet",
      )
      createUtilityAccount(
          contractState,
          {
            customerId: 1,
            serviceType: 1,
            serviceAddress: "123 Main St",
            meterNumber: "W12345",
          },
          "customer-wallet",
      )
      contractState.administrators.set("admin-wallet", { role: "manager", active: true })
    })
    
    it("should activate account successfully", () => {
      const result = activateAccount(contractState, 1000, "admin-wallet")
      
      expect(result.success).toBe(true)
      expect(contractState.utilityAccounts.get(1000).status).toBe("active")
    })
    
    it("should fail activation if not admin", () => {
      const result = activateAccount(contractState, 1000, "non-admin")
      
      expect(result.success).toBe(false)
      expect(result.error).toBe("ERR-NOT-AUTHORIZED")
    })
    
    it("should deactivate account successfully", () => {
      activateAccount(contractState, 1000, "admin-wallet")
      const result = deactivateAccount(contractState, 1000, "admin-wallet")
      
      expect(result.success).toBe(true)
      expect(contractState.utilityAccounts.get(1000).status).toBe("inactive")
    })
  })
})

// Helper functions to simulate contract behavior
function initializeServiceConfigs(state, caller = "owner") {
  if (caller !== "owner") {
    return { success: false, error: "ERR-NOT-AUTHORIZED" }
  }
  
  state.serviceConfigs.set("1-water", {
    name: "Water Service",
    baseRate: 50,
    connectionFee: 100,
    depositRequired: 200,
    active: true,
  })
  
  state.serviceConfigs.set("2-gas", {
    name: "Gas Service",
    baseRate: 75,
    connectionFee: 150,
    depositRequired: 300,
    active: true,
  })
  
  state.serviceConfigs.set("3-electricity", {
    name: "Electricity Service",
    baseRate: 100,
    connectionFee: 200,
    depositRequired: 400,
    active: true,
  })
  
  return { success: true }
}

function registerCustomer(state, customerData, wallet) {
  if (!customerData.name || customerData.name.length === 0) {
    return { success: false, error: "ERR-INVALID-INPUT" }
  }
  
  if (state.customerWallets.has(wallet)) {
    return { success: false, error: "ERR-CUSTOMER-EXISTS" }
  }
  
  const customerId = state.nextCustomerId
  state.customers.set(customerId, {
    ...customerData,
    registrationDate: Date.now(),
    status: "active",
    walletAddress: wallet,
  })
  
  state.customerWallets.set(wallet, { customerId })
  state.nextCustomerId += 1
  
  return { success: true, customerId }
}

function createUtilityAccount(state, accountData, wallet) {
  if (accountData.serviceType < 1 || accountData.serviceType > 3) {
    return { success: false, error: "ERR-INVALID-SERVICE-TYPE" }
  }
  
  const customerAccountKey = `${accountData.customerId}-${accountData.serviceType}`
  if (state.customerAccounts.has(customerAccountKey)) {
    return { success: false, error: "ERR-ACCOUNT-EXISTS" }
  }
  
  const serviceConfig = state.serviceConfigs.get(
      `${accountData.serviceType}-${accountData.serviceType === 1 ? "water" : accountData.serviceType === 2 ? "gas" : "electricity"}`,
  )
  if (!serviceConfig) {
    return { success: false, error: "ERR-INVALID-SERVICE-TYPE" }
  }
  
  const accountId = state.nextAccountId
  state.utilityAccounts.set(accountId, {
    ...accountData,
    connectionDate: Date.now(),
    status: "pending",
    depositAmount: serviceConfig.depositRequired,
    monthlyRate: serviceConfig.baseRate,
  })
  
  state.customerAccounts.set(customerAccountKey, { accountId })
  state.nextAccountId += 1
  
  return { success: true, accountId }
}

function activateAccount(state, accountId, caller) {
  if (!state.administrators.has(caller)) {
    return { success: false, error: "ERR-NOT-AUTHORIZED" }
  }
  
  const account = state.utilityAccounts.get(accountId)
  if (!account) {
    return { success: false, error: "ERR-ACCOUNT-NOT-FOUND" }
  }
  
  account.status = "active"
  return { success: true }
}

function deactivateAccount(state, accountId, caller) {
  if (!state.administrators.has(caller)) {
    return { success: false, error: "ERR-NOT-AUTHORIZED" }
  }
  
  const account = state.utilityAccounts.get(accountId)
  if (!account) {
    return { success: false, error: "ERR-ACCOUNT-NOT-FOUND" }
  }
  
  account.status = "inactive"
  return { success: true }
}
