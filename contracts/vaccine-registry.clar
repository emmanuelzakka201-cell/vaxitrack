;; VaxiTrack Vaccine Registry Contract
;; This contract manages vaccine batch information, expiration dates, and compliance status

;; Constants and Error Codes
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_BATCH (err u400))
(define-constant ERR_EXPIRED_VACCINE (err u405))
(define-constant ERR_INSUFFICIENT_QUANTITY (err u406))
(define-constant ERR_BATCH_ALREADY_EXISTS (err u407))
(define-constant ERR_INVALID_MANUFACTURER (err u408))
(define-constant ERR_INVALID_DATE (err u409))
(define-constant ERR_BATCH_RECALLED (err u410))
(define-constant ERR_INVALID_STORAGE_REQUIREMENTS (err u411))

;; Vaccine Types
(define-constant VACCINE_TYPE_COVID "COVID-19")
(define-constant VACCINE_TYPE_INFLUENZA "INFLUENZA")
(define-constant VACCINE_TYPE_HEPATITIS "HEPATITIS")
(define-constant VACCINE_TYPE_MEASLES "MEASLES")
(define-constant VACCINE_TYPE_POLIO "POLIO")

;; Storage Requirements (temperature in Celsius * 100)
(define-constant STANDARD_FRIDGE_MIN 200) ;; 2C
(define-constant STANDARD_FRIDGE_MAX 800) ;; 8C
(define-constant FREEZER_MIN -1500) ;; -15C
(define-constant FREEZER_MAX -500) ;; -5C
(define-constant ULTRA_COLD_MIN -8000) ;; -80C
(define-constant ULTRA_COLD_MAX -6000) ;; -60C

;; Data Variables
(define-data-var next-batch-id uint u1)
(define-data-var next-shipment-id uint u1)
(define-data-var total-registered-batches uint u0)
(define-data-var total-active-batches uint u0)
(define-data-var total-expired-batches uint u0)
(define-data-var total-recalled-batches uint u0)

;; Vaccine Batch Registry
(define-map vaccine-batches
  { batch-id: uint }
  {
    batch-number: (string-ascii 50),
    manufacturer: (string-ascii 100),
    vaccine-type: (string-ascii 30),
    manufacture-date: uint,
    expiration-date: uint,
    initial-quantity: uint,
    current-quantity: uint,
    storage-temp-min: int,
    storage-temp-max: int,
    lot-number: (string-ascii 30),
    ndc-code: (string-ascii 20),
    is-active: bool,
    is-recalled: bool,
    recall-reason: (string-ascii 200),
    registration-block: uint
  }
)

;; Manufacturer Registry
(define-map approved-manufacturers
  { manufacturer-id: uint }
  {
    name: (string-ascii 100),
    license-number: (string-ascii 50),
    country: (string-ascii 30),
    approval-date: uint,
    is-approved: bool,
    contact-info: (string-ascii 200),
    quality-rating: uint
  }
)

;; Vaccine Shipments
(define-map vaccine-shipments
  { shipment-id: uint }
  {
    batch-id: uint,
    sender: principal,
    recipient: principal,
    quantity: uint,
    shipment-date: uint,
    expected-delivery: uint,
    actual-delivery: (optional uint),
    transport-conditions: (string-ascii 100),
    tracking-number: (string-ascii 50),
    status: (string-ascii 20),
    temperature-log-hash: (string-ascii 64)
  }
)

;; Batch Compliance History
(define-map compliance-history
  { history-id: uint }
  {
    batch-id: uint,
    compliance-check-date: uint,
    temperature-compliant: bool,
    storage-compliant: bool,
    documentation-complete: bool,
    overall-compliant: bool,
    inspector: principal,
    notes: (string-ascii 500)
  }
)

;; Vaccine Usage Tracking
(define-map vaccine-usage
  { usage-id: uint }
  {
    batch-id: uint,
    healthcare-provider: principal,
    quantity-used: uint,
    usage-date: uint,
    patient-count: uint,
    administration-site: (string-ascii 100),
    reported-by: principal
  }
)

;; Recall Registry
(define-map batch-recalls
  { recall-id: uint }
  {
    batch-id: uint,
    recall-date: uint,
    recall-type: (string-ascii 30),
    severity-level: uint,
    reason: (string-ascii 200),
    affected-quantity: uint,
    recovery-quantity: uint,
    recall-status: (string-ascii 20),
    regulatory-agency: (string-ascii 50)
  }
)

;; Read-only functions for data retrieval
(define-read-only (get-batch-info (batch-id uint))
  (map-get? vaccine-batches { batch-id: batch-id })
)

(define-read-only (get-manufacturer-info (manufacturer-id uint))
  (map-get? approved-manufacturers { manufacturer-id: manufacturer-id })
)

(define-read-only (get-shipment-info (shipment-id uint))
  (map-get? vaccine-shipments { shipment-id: shipment-id })
)

(define-read-only (get-compliance-history (history-id uint))
  (map-get? compliance-history { history-id: history-id })
)

(define-read-only (get-registry-stats)
  {
    total-batches: (var-get total-registered-batches),
    active-batches: (var-get total-active-batches),
    expired-batches: (var-get total-expired-batches),
    recalled-batches: (var-get total-recalled-batches),
    next-batch-id: (var-get next-batch-id),
    next-shipment-id: (var-get next-shipment-id)
  }
)

(define-read-only (is-batch-expired (batch-id uint))
  (match (map-get? vaccine-batches { batch-id: batch-id })
    batch-info
      (>= stacks-block-height (get expiration-date batch-info))
    false)
)

(define-read-only (get-batch-remaining-shelf-life (batch-id uint))
  (match (map-get? vaccine-batches { batch-id: batch-id })
    batch-info
      (if (>= stacks-block-height (get expiration-date batch-info))
        u0
        (- (get expiration-date batch-info) stacks-block-height))
    u0)
)

(define-read-only (validate-storage-temperature (vaccine-type (string-ascii 30)) (temperature int))
  (if (is-eq vaccine-type VACCINE_TYPE_COVID)
    (and (>= temperature ULTRA_COLD_MIN) (<= temperature ULTRA_COLD_MAX))
    (and (>= temperature STANDARD_FRIDGE_MIN) (<= temperature STANDARD_FRIDGE_MAX)))
)

;; Administrative functions
(define-public (register-manufacturer
    (name (string-ascii 100))
    (license-number (string-ascii 50))
    (country (string-ascii 30))
    (contact-info (string-ascii 200)))
  (let (
    (manufacturer-id (var-get total-registered-batches)) ;; Reusing counter for simplicity
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> (len name) u0) ERR_INVALID_MANUFACTURER)
    (asserts! (> (len license-number) u0) ERR_INVALID_MANUFACTURER)
    
    ;; Register manufacturer
    (map-set approved-manufacturers
      { manufacturer-id: manufacturer-id }
      {
        name: name,
        license-number: license-number,
        country: country,
        approval-date: stacks-block-height,
        is-approved: true,
        contact-info: contact-info,
        quality-rating: u5 ;; Default rating
      })
    
    (ok manufacturer-id)
  )
)

;; Register new vaccine batch
(define-public (register-batch
    (batch-number (string-ascii 50))
    (manufacturer (string-ascii 100))
    (vaccine-type (string-ascii 30))
    (manufacture-date uint)
    (expiration-date uint)
    (initial-quantity uint)
    (storage-temp-min int)
    (storage-temp-max int)
    (lot-number (string-ascii 30))
    (ndc-code (string-ascii 20)))
  (let (
    (batch-id (var-get next-batch-id))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (> (len batch-number) u0) ERR_INVALID_BATCH)
    (asserts! (> (len manufacturer) u0) ERR_INVALID_MANUFACTURER)
    (asserts! (> initial-quantity u0) ERR_INVALID_BATCH)
    (asserts! (> expiration-date manufacture-date) ERR_INVALID_DATE)
    (asserts! (> expiration-date stacks-block-height) ERR_EXPIRED_VACCINE)
    (asserts! (< storage-temp-min storage-temp-max) ERR_INVALID_STORAGE_REQUIREMENTS)
    
    ;; Register the vaccine batch
    (map-set vaccine-batches
      { batch-id: batch-id }
      {
        batch-number: batch-number,
        manufacturer: manufacturer,
        vaccine-type: vaccine-type,
        manufacture-date: manufacture-date,
        expiration-date: expiration-date,
        initial-quantity: initial-quantity,
        current-quantity: initial-quantity,
        storage-temp-min: storage-temp-min,
        storage-temp-max: storage-temp-max,
        lot-number: lot-number,
        ndc-code: ndc-code,
        is-active: true,
        is-recalled: false,
        recall-reason: "",
        registration-block: stacks-block-height
      })
    
    ;; Update contract state
    (var-set next-batch-id (+ batch-id u1))
    (var-set total-registered-batches (+ (var-get total-registered-batches) u1))
    (var-set total-active-batches (+ (var-get total-active-batches) u1))
    
    (ok batch-id)
  )
)

;; Create vaccine shipment
(define-public (create-shipment
    (batch-id uint)
    (recipient principal)
    (quantity uint)
    (expected-delivery uint)
    (transport-conditions (string-ascii 100))
    (tracking-number (string-ascii 50)))
  (let (
    (shipment-id (var-get next-shipment-id))
    (batch-info (unwrap! (map-get? vaccine-batches { batch-id: batch-id }) ERR_NOT_FOUND))
  )
    (asserts! (get is-active batch-info) ERR_INVALID_BATCH)
    (asserts! (not (get is-recalled batch-info)) ERR_BATCH_RECALLED)
    (asserts! (>= (get current-quantity batch-info) quantity) ERR_INSUFFICIENT_QUANTITY)
    (asserts! (> quantity u0) ERR_INVALID_BATCH)
    (asserts! (> expected-delivery stacks-block-height) ERR_INVALID_DATE)
    
    ;; Create shipment record
    (map-set vaccine-shipments
      { shipment-id: shipment-id }
      {
        batch-id: batch-id,
        sender: tx-sender,
        recipient: recipient,
        quantity: quantity,
        shipment-date: stacks-block-height,
        expected-delivery: expected-delivery,
        actual-delivery: none,
        transport-conditions: transport-conditions,
        tracking-number: tracking-number,
        status: "in-transit",
        temperature-log-hash: ""
      })
    
    ;; Update batch quantity
    (map-set vaccine-batches
      { batch-id: batch-id }
      (merge batch-info {
        current-quantity: (- (get current-quantity batch-info) quantity)
      }))
    
    ;; Update contract state
    (var-set next-shipment-id (+ shipment-id u1))
    
    (ok shipment-id)
  )
)

;; Record vaccine usage
(define-public (record-vaccine-usage
    (batch-id uint)
    (quantity-used uint)
    (patient-count uint)
    (administration-site (string-ascii 100)))
  (let (
    (usage-id (var-get total-registered-batches)) ;; Reusing counter for simplicity
    (batch-info (unwrap! (map-get? vaccine-batches { batch-id: batch-id }) ERR_NOT_FOUND))
  )
    (asserts! (get is-active batch-info) ERR_INVALID_BATCH)
    (asserts! (not (get is-recalled batch-info)) ERR_BATCH_RECALLED)
    (asserts! (not (is-batch-expired batch-id)) ERR_EXPIRED_VACCINE)
    (asserts! (> quantity-used u0) ERR_INVALID_BATCH)
    (asserts! (> patient-count u0) ERR_INVALID_BATCH)
    
    ;; Record usage
    (map-set vaccine-usage
      { usage-id: usage-id }
      {
        batch-id: batch-id,
        healthcare-provider: tx-sender,
        quantity-used: quantity-used,
        usage-date: stacks-block-height,
        patient-count: patient-count,
        administration-site: administration-site,
        reported-by: tx-sender
      })
    
    (ok usage-id)
  )
)

;; Initiate batch recall
(define-public (initiate-recall
    (batch-id uint)
    (recall-type (string-ascii 30))
    (severity-level uint)
    (reason (string-ascii 200))
    (regulatory-agency (string-ascii 50)))
  (let (
    (recall-id (var-get total-registered-batches)) ;; Reusing counter for simplicity
    (batch-info (unwrap! (map-get? vaccine-batches { batch-id: batch-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (asserts! (not (get is-recalled batch-info)) ERR_BATCH_RECALLED)
    (asserts! (and (>= severity-level u1) (<= severity-level u3)) ERR_INVALID_BATCH)
    
    ;; Mark batch as recalled
    (map-set vaccine-batches
      { batch-id: batch-id }
      (merge batch-info {
        is-recalled: true,
        recall-reason: reason
      }))
    
    ;; Create recall record
    (map-set batch-recalls
      { recall-id: recall-id }
      {
        batch-id: batch-id,
        recall-date: stacks-block-height,
        recall-type: recall-type,
        severity-level: severity-level,
        reason: reason,
        affected-quantity: (get current-quantity batch-info),
        recovery-quantity: u0,
        recall-status: "active",
        regulatory-agency: regulatory-agency
      })
    
    ;; Update counters
    (var-set total-recalled-batches (+ (var-get total-recalled-batches) u1))
    (var-set total-active-batches (- (var-get total-active-batches) u1))
    
    (ok recall-id)
  )
)

;; Update shipment status
(define-public (update-shipment-status
    (shipment-id uint)
    (new-status (string-ascii 20))
    (temperature-log-hash (string-ascii 64)))
  (let (
    (shipment-info (unwrap! (map-get? vaccine-shipments { shipment-id: shipment-id }) ERR_NOT_FOUND))
  )
    (asserts! (or (is-eq tx-sender (get sender shipment-info))
                  (is-eq tx-sender (get recipient shipment-info))
                  (is-eq tx-sender CONTRACT_OWNER)) ERR_UNAUTHORIZED)
    
    ;; Update shipment status
    (map-set vaccine-shipments
      { shipment-id: shipment-id }
      (merge shipment-info {
        status: new-status,
        temperature-log-hash: temperature-log-hash,
        actual-delivery: (if (is-eq new-status "delivered")
                          (some stacks-block-height)
                          (get actual-delivery shipment-info))
      }))
    
    (ok true)
  )
)

;; Mark batch as expired
(define-public (mark-batch-expired (batch-id uint))
  (let (
    (batch-info (unwrap! (map-get? vaccine-batches { batch-id: batch-id }) ERR_NOT_FOUND))
  )
    (asserts! (is-batch-expired batch-id) ERR_INVALID_BATCH)
    (asserts! (get is-active batch-info) ERR_INVALID_BATCH)
    
    ;; Mark batch as inactive
    (map-set vaccine-batches
      { batch-id: batch-id }
      (merge batch-info { is-active: false }))
    
    ;; Update counters
    (var-set total-expired-batches (+ (var-get total-expired-batches) u1))
    (var-set total-active-batches (- (var-get total-active-batches) u1))
    
    (ok true)
  )
)

