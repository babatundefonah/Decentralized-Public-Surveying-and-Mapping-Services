;; Aerial Photography and Mapping Contract
;; Coordinates drone and satellite imagery for mapping and monitoring

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u400))
(define-constant ERR-INVALID-INPUT (err u401))
(define-constant ERR-FLIGHT-NOT-FOUND (err u402))
(define-constant ERR-OPERATOR-NOT-CERTIFIED (err u403))
(define-constant ERR-EQUIPMENT-NOT-AVAILABLE (err u404))
(define-constant ERR-AIRSPACE-RESTRICTED (err u405))

;; Data Variables
(define-data-var next-flight-id uint u1)
(define-data-var next-equipment-id uint u1)
(define-data-var next-image-id uint u1)

;; Data Maps
(define-map flight-plans
  { flight-id: uint }
  {
    operator: principal,
    equipment-id: uint,
    flight-area: { min-x: int, min-y: int, max-x: int, max-y: int },
    altitude: uint,
    scheduled-date: uint,
    duration: uint,
    purpose: (string-ascii 200),
    status: (string-ascii 50),
    weather-conditions: (string-ascii 100),
    completed: bool
  }
)

(define-map certified-operators
  { operator: principal }
  {
    certified: bool,
    license-type: (string-ascii 50),
    certification-date: uint,
    expiry-date: uint,
    flight-hours: uint,
    active: bool
  }
)

(define-map equipment-registry
  { equipment-id: uint }
  {
    equipment-type: (string-ascii 50),
    model: (string-ascii 100),
    serial-number: (string-ascii 100),
    owner: principal,
    last-maintenance: uint,
    next-maintenance: uint,
    operational: bool,
    specifications: (string-ascii 500)
  }
)

(define-map aerial-images
  { image-id: uint }
  {
    flight-id: uint,
    coordinates: { x: int, y: int },
    altitude: uint,
    timestamp: uint,
    resolution: uint,
    file-hash: (string-ascii 64),
    quality-rating: uint,
    processed: bool,
    metadata: (string-ascii 1000)
  }
)

(define-map airspace-restrictions
  { area-id: uint }
  {
    coordinates: { min-x: int, min-y: int, max-x: int, max-y: int },
    restriction-type: (string-ascii 50),
    start-date: uint,
    end-date: uint,
    authority: principal,
    active: bool
  }
)

(define-map administrators
  { admin: principal }
  { active: bool }
)

;; Authorization Functions
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-private (is-administrator)
  (default-to false (get active (map-get? administrators { admin: tx-sender })))
)

(define-private (is-certified-operator)
  (match (map-get? certified-operators { operator: tx-sender })
    operator-data
    (and
      (get certified operator-data)
      (get active operator-data)
      (> (get expiry-date operator-data) block-height)
    )
    false
  )
)

(define-private (is-airspace-clear (area { min-x: int, min-y: int, max-x: int, max-y: int }) (flight-date uint))
  ;; Simplified airspace check - in practice would be more complex
  true
)

;; Admin Functions
(define-public (add-administrator (admin principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set administrators { admin: admin } { active: true }))
  )
)

(define-public (certify-operator
  (operator principal)
  (license-type (string-ascii 50))
  (expiry-date uint))
  (begin
    (asserts! (or (is-contract-owner) (is-administrator)) ERR-NOT-AUTHORIZED)
    (asserts! (> expiry-date block-height) ERR-INVALID-INPUT)
    (ok (map-set certified-operators
      { operator: operator }
      {
        certified: true,
        license-type: license-type,
        certification-date: block-height,
        expiry-date: expiry-date,
        flight-hours: u0,
        active: true
      }
    ))
  )
)

(define-public (register-equipment
  (equipment-type (string-ascii 50))
  (model (string-ascii 100))
  (serial-number (string-ascii 100))
  (specifications (string-ascii 500)))
  (let
    (
      (equipment-id (var-get next-equipment-id))
    )
    (asserts! (is-certified-operator) ERR-OPERATOR-NOT-CERTIFIED)
    (asserts! (> (len equipment-type) u0) ERR-INVALID-INPUT)
    (asserts! (> (len model) u0) ERR-INVALID-INPUT)

    (map-set equipment-registry
      { equipment-id: equipment-id }
      {
        equipment-type: equipment-type,
        model: model,
        serial-number: serial-number,
        owner: tx-sender,
        last-maintenance: block-height,
        next-maintenance: (+ block-height u4380), ;; ~3 months
        operational: true,
        specifications: specifications
      }
    )

    (var-set next-equipment-id (+ equipment-id u1))
    (ok equipment-id)
  )
)

;; Flight Operations
(define-public (schedule-flight
  (equipment-id uint)
  (flight-area { min-x: int, min-y: int, max-x: int, max-y: int })
  (altitude uint)
  (scheduled-date uint)
  (duration uint)
  (purpose (string-ascii 200)))
  (let
    (
      (flight-id (var-get next-flight-id))
    )
    (asserts! (is-certified-operator) ERR-OPERATOR-NOT-CERTIFIED)
    (asserts! (> scheduled-date block-height) ERR-INVALID-INPUT)
    (asserts! (> duration u0) ERR-INVALID-INPUT)
    (asserts! (> altitude u0) ERR-INVALID-INPUT)
    (asserts! (< (get min-x flight-area) (get max-x flight-area)) ERR-INVALID-INPUT)
    (asserts! (< (get min-y flight-area) (get max-y flight-area)) ERR-INVALID-INPUT)
    (asserts! (is-airspace-clear flight-area scheduled-date) ERR-AIRSPACE-RESTRICTED)

    ;; Check equipment availability
    (match (map-get? equipment-registry { equipment-id: equipment-id })
      equipment-data
      (begin
        (asserts! (get operational equipment-data) ERR-EQUIPMENT-NOT-AVAILABLE)
        (asserts! (is-eq (get owner equipment-data) tx-sender) ERR-NOT-AUTHORIZED)

        (map-set flight-plans
          { flight-id: flight-id }
          {
            operator: tx-sender,
            equipment-id: equipment-id,
            flight-area: flight-area,
            altitude: altitude,
            scheduled-date: scheduled-date,
            duration: duration,
            purpose: purpose,
            status: "scheduled",
            weather-conditions: "",
            completed: false
          }
        )

        (var-set next-flight-id (+ flight-id u1))
        (ok flight-id)
      )
      ERR-EQUIPMENT-NOT-AVAILABLE
    )
  )
)

(define-public (record-aerial-image
  (flight-id uint)
  (coordinates { x: int, y: int })
  (altitude uint)
  (resolution uint)
  (file-hash (string-ascii 64))
  (metadata (string-ascii 1000)))
  (let
    (
      (image-id (var-get next-image-id))
    )
    (asserts! (is-certified-operator) ERR-OPERATOR-NOT-CERTIFIED)
    (asserts! (> resolution u0) ERR-INVALID-INPUT)
    (asserts! (> (len file-hash) u0) ERR-INVALID-INPUT)

    (match (map-get? flight-plans { flight-id: flight-id })
      flight-data
      (begin
        (asserts! (is-eq (get operator flight-data) tx-sender) ERR-NOT-AUTHORIZED)

        (map-set aerial-images
          { image-id: image-id }
          {
            flight-id: flight-id,
            coordinates: coordinates,
            altitude: altitude,
            timestamp: block-height,
            resolution: resolution,
            file-hash: file-hash,
            quality-rating: u0,
            processed: false,
            metadata: metadata
          }
        )

        (var-set next-image-id (+ image-id u1))
        (ok image-id)
      )
      ERR-FLIGHT-NOT-FOUND
    )
  )
)

(define-public (complete-flight (flight-id uint) (weather-conditions (string-ascii 100)))
  (begin
    (asserts! (is-certified-operator) ERR-OPERATOR-NOT-CERTIFIED)

    (match (map-get? flight-plans { flight-id: flight-id })
      flight-data
      (begin
        (asserts! (is-eq (get operator flight-data) tx-sender) ERR-NOT-AUTHORIZED)

        (map-set flight-plans
          { flight-id: flight-id }
          (merge flight-data {
            status: "completed",
            weather-conditions: weather-conditions,
            completed: true
          })
        )

        ;; Update operator flight hours
        (match (map-get? certified-operators { operator: tx-sender })
          operator-data
          (map-set certified-operators
            { operator: tx-sender }
            (merge operator-data {
              flight-hours: (+ (get flight-hours operator-data) (get duration flight-data))
            })
          )
          false
        )

        (ok true)
      )
      ERR-FLIGHT-NOT-FOUND
    )
  )
)

(define-public (rate-image-quality (image-id uint) (quality-rating uint))
  (begin
    (asserts! (or (is-contract-owner) (is-administrator)) ERR-NOT-AUTHORIZED)
    (asserts! (<= quality-rating u10) ERR-INVALID-INPUT)

    (match (map-get? aerial-images { image-id: image-id })
      image-data
      (begin
        (map-set aerial-images
          { image-id: image-id }
          (merge image-data {
            quality-rating: quality-rating,
            processed: true
          })
        )
        (ok true)
      )
      ERR-FLIGHT-NOT-FOUND
    )
  )
)

;; Read-only Functions
(define-read-only (get-flight-plan (flight-id uint))
  (map-get? flight-plans { flight-id: flight-id })
)

(define-read-only (get-operator-info (operator principal))
  (map-get? certified-operators { operator: operator })
)

(define-read-only (get-equipment-info (equipment-id uint))
  (map-get? equipment-registry { equipment-id: equipment-id })
)

(define-read-only (get-aerial-image (image-id uint))
  (map-get? aerial-images { image-id: image-id })
)

(define-read-only (get-next-flight-id)
  (var-get next-flight-id)
)
