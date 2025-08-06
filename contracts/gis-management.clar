;; Geographic Information System Management Contract
;; Maintains GIS databases for urban planning and emergency response

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u300))
(define-constant ERR-INVALID-INPUT (err u301))
(define-constant ERR-LAYER-NOT-FOUND (err u302))
(define-constant ERR-ACCESS-DENIED (err u303))
(define-constant ERR-LAYER-EXISTS (err u304))

;; Data Variables
(define-data-var next-layer-id uint u1)
(define-data-var next-dataset-id uint u1)

;; Data Maps
(define-map gis-layers
  { layer-id: uint }
  {
    name: (string-ascii 200),
    description: (string-ascii 500),
    layer-type: (string-ascii 50),
    data-source: (string-ascii 200),
    created-by: principal,
    created-date: uint,
    last-updated: uint,
    access-level: (string-ascii 20),
    active: bool,
    metadata: (string-ascii 1000)
  }
)

(define-map spatial-datasets
  { dataset-id: uint }
  {
    layer-id: uint,
    geometry-type: (string-ascii 50),
    coordinates: (list 1000 { x: int, y: int }),
    attributes: (string-ascii 2000),
    quality-score: uint,
    last-verified: uint,
    created-by: principal
  }
)

(define-map access-permissions
  { user: principal, layer-id: uint }
  {
    permission-level: (string-ascii 20),
    granted-by: principal,
    granted-date: uint,
    expires: uint
  }
)

(define-map gis-analysts
  { analyst: principal }
  {
    certified: bool,
    specialization: (string-ascii 100),
    clearance-level: uint,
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

(define-private (is-certified-analyst)
  (match (map-get? gis-analysts { analyst: tx-sender })
    analyst-data (and (get certified analyst-data) (get active analyst-data))
    false
  )
)

(define-private (has-layer-access (layer-id uint) (required-level (string-ascii 20)))
  (match (map-get? access-permissions { user: tx-sender, layer-id: layer-id })
    permission-data
    (and
      (>= (get expires permission-data) block-height)
      (is-eq (get permission-level permission-data) required-level)
    )
    false
  )
)

;; Admin Functions
(define-public (add-administrator (admin principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set administrators { admin: admin } { active: true }))
  )
)

(define-public (certify-analyst (analyst principal) (specialization (string-ascii 100)) (clearance-level uint))
  (begin
    (asserts! (or (is-contract-owner) (is-administrator)) ERR-NOT-AUTHORIZED)
    (asserts! (<= clearance-level u5) ERR-INVALID-INPUT)
    (ok (map-set gis-analysts
      { analyst: analyst }
      {
        certified: true,
        specialization: specialization,
        clearance-level: clearance-level,
        active: true
      }
    ))
  )
)

;; GIS Layer Management
(define-public (create-gis-layer
  (name (string-ascii 200))
  (description (string-ascii 500))
  (layer-type (string-ascii 50))
  (data-source (string-ascii 200))
  (access-level (string-ascii 20))
  (metadata (string-ascii 1000)))
  (let
    (
      (layer-id (var-get next-layer-id))
    )
    (asserts! (is-certified-analyst) ERR-NOT-AUTHORIZED)
    (asserts! (> (len name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len layer-type) u0) ERR-INVALID-INPUT)

    (map-set gis-layers
      { layer-id: layer-id }
      {
        name: name,
        description: description,
        layer-type: layer-type,
        data-source: data-source,
        created-by: tx-sender,
        created-date: block-height,
        last-updated: block-height,
        access-level: access-level,
        active: true,
        metadata: metadata
      }
    )

    ;; Grant creator full access
    (map-set access-permissions
      { user: tx-sender, layer-id: layer-id }
      {
        permission-level: "full",
        granted-by: tx-sender,
        granted-date: block-height,
        expires: (+ block-height u52560) ;; ~1 year
      }
    )

    (var-set next-layer-id (+ layer-id u1))
    (ok layer-id)
  )
)

(define-public (add-spatial-data
  (layer-id uint)
  (geometry-type (string-ascii 50))
  (coordinates (list 1000 { x: int, y: int }))
  (attributes (string-ascii 2000)))
  (let
    (
      (dataset-id (var-get next-dataset-id))
    )
    (asserts! (or (has-layer-access layer-id "full") (has-layer-access layer-id "write")) ERR-ACCESS-DENIED)
    (asserts! (> (len coordinates) u0) ERR-INVALID-INPUT)
    (asserts! (> (len geometry-type) u0) ERR-INVALID-INPUT)

    (match (map-get? gis-layers { layer-id: layer-id })
      layer-data
      (begin
        (map-set spatial-datasets
          { dataset-id: dataset-id }
          {
            layer-id: layer-id,
            geometry-type: geometry-type,
            coordinates: coordinates,
            attributes: attributes,
            quality-score: u0,
            last-verified: u0,
            created-by: tx-sender
          }
        )

        ;; Update layer last-updated timestamp
        (map-set gis-layers
          { layer-id: layer-id }
          (merge layer-data { last-updated: block-height })
        )

        (var-set next-dataset-id (+ dataset-id u1))
        (ok dataset-id)
      )
      ERR-LAYER-NOT-FOUND
    )
  )
)

(define-public (grant-layer-access
  (user principal)
  (layer-id uint)
  (permission-level (string-ascii 20))
  (duration uint))
  (begin
    (asserts! (or (is-administrator) (has-layer-access layer-id "full")) ERR-NOT-AUTHORIZED)
    (asserts! (> duration u0) ERR-INVALID-INPUT)

    (ok (map-set access-permissions
      { user: user, layer-id: layer-id }
      {
        permission-level: permission-level,
        granted-by: tx-sender,
        granted-date: block-height,
        expires: (+ block-height duration)
      }
    ))
  )
)

(define-public (verify-spatial-data (dataset-id uint) (quality-score uint))
  (begin
    (asserts! (or (is-contract-owner) (is-administrator)) ERR-NOT-AUTHORIZED)
    (asserts! (<= quality-score u10) ERR-INVALID-INPUT)

    (match (map-get? spatial-datasets { dataset-id: dataset-id })
      dataset-data
      (begin
        (map-set spatial-datasets
          { dataset-id: dataset-id }
          (merge dataset-data {
            quality-score: quality-score,
            last-verified: block-height
          })
        )
        (ok true)
      )
      ERR-LAYER-NOT-FOUND
    )
  )
)

;; Read-only Functions
(define-read-only (get-gis-layer (layer-id uint))
  (if (or
        (is-administrator)
        (has-layer-access layer-id "read")
        (has-layer-access layer-id "write")
        (has-layer-access layer-id "full"))
    (map-get? gis-layers { layer-id: layer-id })
    none
  )
)

(define-read-only (get-spatial-dataset (dataset-id uint))
  (match (map-get? spatial-datasets { dataset-id: dataset-id })
    dataset-data
    (if (or
          (is-administrator)
          (has-layer-access (get layer-id dataset-data) "read")
          (has-layer-access (get layer-id dataset-data) "write")
          (has-layer-access (get layer-id dataset-data) "full"))
      (some dataset-data)
      none
    )
    none
  )
)

(define-read-only (get-analyst-info (analyst principal))
  (map-get? gis-analysts { analyst: analyst })
)

(define-read-only (get-access-permission (user principal) (layer-id uint))
  (map-get? access-permissions { user: user, layer-id: layer-id })
)

(define-read-only (get-next-layer-id)
  (var-get next-layer-id)
)
