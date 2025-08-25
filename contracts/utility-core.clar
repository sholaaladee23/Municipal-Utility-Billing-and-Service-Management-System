;; Municipal Utility Core Management Contract
;; Handles customer registration, utility accounts, and base administrative functions

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-CUSTOMER-NOT-FOUND (err u101))
(define-constant ERR-CUSTOMER-EXISTS (err u102))
(define-constant ERR-ACCOUNT-NOT-FOUND (err u103))
(define-constant ERR-ACCOUNT-EXISTS (err u104))
(define-constant ERR-INVALID-SERVICE-TYPE (err u105))
(define-constant ERR-INVALID-INPUT (err u106))
(define-constant ERR-ACCOUNT-INACTIVE (err u107))

;; Service type constants
(define-constant SERVICE-WATER u1)
(define-constant SERVICE-GAS u2)
(define-constant SERVICE-ELECTRICITY u3)

;; Data Variables
(define-data-var next-customer-id uint u1)
(define-data-var next-account-id uint u1000)

;; Data Maps

;; Customer profiles
(define-map customers
  { customer-id: uint }
  {
    name: (string-ascii 100),
    address: (string-ascii 200),
    phone: (string-ascii 20),
    email: (string-ascii 100),
    registration-date: uint,
    status: (string-ascii 20),
    wallet-address: principal
  }
)

;; Customer wallet to ID mapping
(define-map customer-wallets
  { wallet: principal }
  { customer-id: uint }
)

;; Utility accounts
(define-map utility-accounts
  { account-id: uint }
  {
    customer-id: uint,
    service-type: uint,
    service-address: (string-ascii 200),
    meter-number: (string-ascii 50),
    connection-date: uint,
    status: (string-ascii 20),
    deposit-amount: uint,
    monthly-rate: uint
  }
)

;; Customer accounts mapping (customer can have multiple accounts)
(define-map customer-accounts
  { customer-id: uint, service-type: uint }
  { account-id: uint }
)

;; Administrative roles
(define-map administrators
  { admin-address: principal }
  { role: (string-ascii 50), active: bool }
)

;; Service type configurations
(define-map service-configs
  { service-type: uint }
  {
    name: (string-ascii 50),
    base-rate: uint,
    connection-fee: uint,
    deposit-required: uint,
    active: bool
  }
)

;; Private Functions

;; Validate service type
(define-private (is-valid-service-type (service-type uint))
  (or (is-eq service-type SERVICE-WATER)
      (or (is-eq service-type SERVICE-GAS)
          (is-eq service-type SERVICE-ELECTRICITY))))

;; Check if caller is administrator
(define-private (is-admin (caller principal))
  (match (map-get? administrators { admin-address: caller })
    admin-data (get active admin-data)
    false))

;; Check if caller is contract owner
(define-private (is-owner (caller principal))
  (is-eq caller CONTRACT-OWNER))

;; Validate string length
(define-private (is-valid-string-length (str (string-ascii 200)) (min-len uint) (max-len uint))
  (let ((str-len (len str)))
    (and (>= str-len min-len) (<= str-len max-len))))

;; Public Functions

;; Initialize service configurations (owner only)
(define-public (initialize-service-configs)
  (begin
    (asserts! (is-owner tx-sender) ERR-NOT-AUTHORIZED)

    ;; Initialize water service
    (map-set service-configs
      { service-type: SERVICE-WATER }
      {
        name: "Water Service",
        base-rate: u50,
        connection-fee: u100,
        deposit-required: u200,
        active: true
      })

    ;; Initialize gas service
    (map-set service-configs
      { service-type: SERVICE-GAS }
      {
        name: "Gas Service",
        base-rate: u75,
        connection-fee: u150,
        deposit-required: u300,
        active: true
      })

    ;; Initialize electricity service
    (map-set service-configs
      { service-type: SERVICE-ELECTRICITY }
      {
        name: "Electricity Service",
        base-rate: u100,
        connection-fee: u200,
        deposit-required: u400,
        active: true
      })

    (ok true)))

;; Add administrator (owner only)
(define-public (add-administrator (admin-address principal) (role (string-ascii 50)))
  (begin
    (asserts! (is-owner tx-sender) ERR-NOT-AUTHORIZED)
    (asserts! (is-valid-string-length role u1 u50) ERR-INVALID-INPUT)

    (map-set administrators
      { admin-address: admin-address }
      { role: role, active: true })

    (ok true)))

;; Register new customer
(define-public (register-customer
  (name (string-ascii 100))
  (address (string-ascii 200))
  (phone (string-ascii 20))
  (email (string-ascii 100)))
  (let ((customer-id (var-get next-customer-id)))

    ;; Validate inputs
    (asserts! (is-valid-string-length name u1 u100) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length address u1 u200) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length phone u1 u20) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length email u1 u100) ERR-INVALID-INPUT)

    ;; Check if customer already exists
    (asserts! (is-none (map-get? customer-wallets { wallet: tx-sender })) ERR-CUSTOMER-EXISTS)

    ;; Create customer record
    (map-set customers
      { customer-id: customer-id }
      {
        name: name,
        address: address,
        phone: phone,
        email: email,
        registration-date: block-height,
        status: "active",
        wallet-address: tx-sender
      })

    ;; Map wallet to customer ID
    (map-set customer-wallets
      { wallet: tx-sender }
      { customer-id: customer-id })

    ;; Increment customer ID counter
    (var-set next-customer-id (+ customer-id u1))

    (ok customer-id)))

;; Create utility account
(define-public (create-utility-account
  (customer-id uint)
  (service-type uint)
  (service-address (string-ascii 200))
  (meter-number (string-ascii 50)))
  (let ((account-id (var-get next-account-id))
        (caller-customer-id (get-customer-id-by-wallet tx-sender)))

    ;; Validate inputs
    (asserts! (is-valid-service-type service-type) ERR-INVALID-SERVICE-TYPE)
    (asserts! (is-valid-string-length service-address u1 u200) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length meter-number u1 u50) ERR-INVALID-INPUT)

    ;; Check authorization (customer or admin)
    (asserts! (or (is-some caller-customer-id)
                  (is-admin tx-sender)) ERR-NOT-AUTHORIZED)

    ;; If caller is customer, ensure they're creating account for themselves
    (asserts! (or (is-admin tx-sender)
                  (is-eq (unwrap-panic caller-customer-id) customer-id)) ERR-NOT-AUTHORIZED)

    ;; Check if customer exists
    (asserts! (is-some (map-get? customers { customer-id: customer-id })) ERR-CUSTOMER-NOT-FOUND)

    ;; Check if account already exists for this customer and service type
    (asserts! (is-none (map-get? customer-accounts { customer-id: customer-id, service-type: service-type })) ERR-ACCOUNT-EXISTS)

    ;; Get service configuration
    (match (map-get? service-configs { service-type: service-type })
      service-config
      (begin
        ;; Create utility account
        (map-set utility-accounts
          { account-id: account-id }
          {
            customer-id: customer-id,
            service-type: service-type,
            service-address: service-address,
            meter-number: meter-number,
            connection-date: block-height,
            status: "pending",
            deposit-amount: (get deposit-required service-config),
            monthly-rate: (get base-rate service-config)
          })

        ;; Map customer to account
        (map-set customer-accounts
          { customer-id: customer-id, service-type: service-type }
          { account-id: account-id })

        ;; Increment account ID counter
        (var-set next-account-id (+ account-id u1))

        (ok account-id))
      ERR-INVALID-SERVICE-TYPE)))

;; Update customer information
(define-public (update-customer-info
  (customer-id uint)
  (name (string-ascii 100))
  (address (string-ascii 200))
  (phone (string-ascii 20))
  (email (string-ascii 100)))
  (let ((caller-customer-id (get-customer-id-by-wallet tx-sender)))

    ;; Validate inputs
    (asserts! (is-valid-string-length name u1 u100) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length address u1 u200) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length phone u1 u20) ERR-INVALID-INPUT)
    (asserts! (is-valid-string-length email u1 u100) ERR-INVALID-INPUT)

    ;; Check authorization
    (asserts! (or (is-admin tx-sender)
                  (and (is-some caller-customer-id)
                       (is-eq (unwrap-panic caller-customer-id) customer-id))) ERR-NOT-AUTHORIZED)

    ;; Check if customer exists
    (match (map-get? customers { customer-id: customer-id })
      customer-data
      (begin
        (map-set customers
          { customer-id: customer-id }
          (merge customer-data {
            name: name,
            address: address,
            phone: phone,
            email: email
          }))
        (ok true))
      ERR-CUSTOMER-NOT-FOUND)))

;; Activate utility account (admin only)
(define-public (activate-account (account-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)

    (match (map-get? utility-accounts { account-id: account-id })
      account-data
      (begin
        (map-set utility-accounts
          { account-id: account-id }
          (merge account-data { status: "active" }))
        (ok true))
      ERR-ACCOUNT-NOT-FOUND)))

;; Deactivate utility account (admin only)
(define-public (deactivate-account (account-id uint))
  (begin
    (asserts! (is-admin tx-sender) ERR-NOT-AUTHORIZED)

    (match (map-get? utility-accounts { account-id: account-id })
      account-data
      (begin
        (map-set utility-accounts
          { account-id: account-id }
          (merge account-data { status: "inactive" }))
        (ok true))
      ERR-ACCOUNT-NOT-FOUND)))

;; Read-only Functions

;; Get customer by ID
(define-read-only (get-customer (customer-id uint))
  (map-get? customers { customer-id: customer-id }))

;; Get customer ID by wallet address
(define-read-only (get-customer-id-by-wallet (wallet principal))
  (match (map-get? customer-wallets { wallet: wallet })
    customer-data (some (get customer-id customer-data))
    none))

;; Get utility account
(define-read-only (get-utility-account (account-id uint))
  (map-get? utility-accounts { account-id: account-id }))

;; Get customer account by service type
(define-read-only (get-customer-account (customer-id uint) (service-type uint))
  (match (map-get? customer-accounts { customer-id: customer-id, service-type: service-type })
    account-data (map-get? utility-accounts { account-id: (get account-id account-data) })
    none))

;; Get service configuration
(define-read-only (get-service-config (service-type uint))
  (map-get? service-configs { service-type: service-type }))

;; Check if account is active
(define-read-only (is-account-active (account-id uint))
  (match (map-get? utility-accounts { account-id: account-id })
    account-data (is-eq (get status account-data) "active")
    false))

;; Get next customer ID
(define-read-only (get-next-customer-id)
  (var-get next-customer-id))

;; Get next account ID
(define-read-only (get-next-account-id)
  (var-get next-account-id))

;; Check administrator status
(define-read-only (check-admin-status (admin-address principal))
  (map-get? administrators { admin-address: admin-address }))
