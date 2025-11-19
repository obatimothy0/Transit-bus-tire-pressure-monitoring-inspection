;; Tire Pressure Inspector Smart Contract
;; Manages transit bus tire pressure inspections, adjustments, maintenance tracking, and blowout prevention

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-pressure (err u105))
(define-constant err-vehicle-inactive (err u106))

;; Inspection status codes
(define-constant status-scheduled u1)
(define-constant status-in-progress u2)
(define-constant status-completed u3)
(define-constant status-failed u4)
(define-constant status-cancelled u5)

;; Tire positions (standard bus configuration)
(define-constant position-front-left u1)
(define-constant position-front-right u2)
(define-constant position-rear-left-outer u3)
(define-constant position-rear-left-inner u4)
(define-constant position-rear-right-outer u5)
(define-constant position-rear-right-inner u6)

;; Pressure status
(define-constant pressure-normal u1)
(define-constant pressure-low u2)
(define-constant pressure-high u3)
(define-constant pressure-critical u4)

;; Data Variables
(define-data-var vehicle-counter uint u0)
(define-data-var inspection-counter uint u0)
(define-data-var adjustment-counter uint u0)
(define-data-var total-inspections uint u0)
(define-data-var total-blowout-preventions uint u0)

;; Data Maps

;; Vehicle registry
(define-map vehicles
  { vehicle-id: uint }
  {
    vehicle-number: (string-ascii 20),
    fleet-id: (string-ascii 30),
    make-model: (string-ascii 50),
    year: uint,
    tire-count: uint,
    recommended-pressure-front: uint,
    recommended-pressure-rear: uint,
    active: bool,
    registered-at: uint,
    last-inspection: uint
  }
)

;; Inspection schedule and records
(define-map inspections
  { inspection-id: uint }
  {
    vehicle-id: uint,
    inspector: principal,
    scheduled-date: uint,
    completed-date: (optional uint),
    status: uint,
    location: (string-ascii 100),
    notes: (string-ascii 500),
    issues-found: bool,
    adjustments-needed: bool
  }
)

;; Tire pressure readings
(define-map pressure-readings
  { inspection-id: uint, tire-position: uint }
  {
    pressure-psi: uint,
    recommended-psi: uint,
    pressure-status: uint,
    tread-depth: uint,
    visual-condition: (string-ascii 100),
    requires-attention: bool,
    reading-timestamp: uint
  }
)

;; Pressure adjustment records
(define-map adjustments
  { adjustment-id: uint }
  {
    inspection-id: uint,
    vehicle-id: uint,
    tire-position: uint,
    before-pressure: uint,
    after-pressure: uint,
    target-pressure: uint,
    adjustment-type: (string-ascii 20),
    performed-by: principal,
    performed-at: uint,
    equipment-used: (string-ascii 100),
    time-taken: uint
  }
)

;; Maintenance coordination
(define-map maintenance-records
  { vehicle-id: uint, maintenance-id: uint }
  {
    maintenance-type: (string-ascii 50),
    tire-positions: (list 6 uint),
    description: (string-ascii 300),
    scheduled-date: uint,
    completed-date: (optional uint),
    performed-by: (optional principal),
    cost: uint,
    vendor: (string-ascii 100)
  }
)

;; Maintenance counter per vehicle
(define-map vehicle-maintenance-counter
  { vehicle-id: uint }
  { count: uint }
)

;; Blowout incidents tracking
(define-map blowout-incidents
  { vehicle-id: uint, incident-id: uint }
  {
    incident-date: uint,
    tire-position: uint,
    last-inspection-date: uint,
    last-pressure-reading: uint,
    incident-description: (string-ascii 300),
    preventable: bool,
    cost-impact: uint
  }
)

;; Incident counter per vehicle
(define-map vehicle-incident-counter
  { vehicle-id: uint }
  { count: uint }
)

;; Fleet safety metrics
(define-map fleet-metrics
  { fleet-id: (string-ascii 30) }
  {
    total-vehicles: uint,
    total-inspections: uint,
    on-time-inspections: uint,
    critical-issues-found: uint,
    blowouts-prevented: uint,
    average-pressure-compliance: uint
  }
)

;; Inspector assignments
(define-map inspectors
  { inspector-address: principal }
  {
    inspector-name: (string-ascii 100),
    certification-number: (string-ascii 50),
    active: bool,
    registered-at: uint,
    total-inspections: uint
  }
)

;; Read-only functions

(define-read-only (get-vehicle-info (vehicle-id uint))
  (map-get? vehicles { vehicle-id: vehicle-id })
)

(define-read-only (get-inspection-details (inspection-id uint))
  (map-get? inspections { inspection-id: inspection-id })
)

(define-read-only (get-pressure-reading (inspection-id uint) (tire-position uint))
  (map-get? pressure-readings { inspection-id: inspection-id, tire-position: tire-position })
)

(define-read-only (get-adjustment-record (adjustment-id uint))
  (map-get? adjustments { adjustment-id: adjustment-id })
)

(define-read-only (get-maintenance-record (vehicle-id uint) (maintenance-id uint))
  (map-get? maintenance-records { vehicle-id: vehicle-id, maintenance-id: maintenance-id })
)

(define-read-only (get-blowout-incident (vehicle-id uint) (incident-id uint))
  (map-get? blowout-incidents { vehicle-id: vehicle-id, incident-id: incident-id })
)

(define-read-only (get-fleet-metrics (fleet-id (string-ascii 30)))
  (map-get? fleet-metrics { fleet-id: fleet-id })
)

(define-read-only (get-inspector-info (inspector-address principal))
  (map-get? inspectors { inspector-address: inspector-address })
)

(define-read-only (get-total-inspections)
  (ok (var-get total-inspections))
)

(define-read-only (get-total-blowout-preventions)
  (ok (var-get total-blowout-preventions))
)

;; Public functions

;; Register a new vehicle
(define-public (register-vehicle
  (vehicle-number (string-ascii 20))
  (fleet-id (string-ascii 30))
  (make-model (string-ascii 50))
  (year uint)
  (tire-count uint)
  (recommended-pressure-front uint)
  (recommended-pressure-rear uint)
)
  (let
    (
      (new-vehicle-id (+ (var-get vehicle-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set vehicles
      { vehicle-id: new-vehicle-id }
      {
        vehicle-number: vehicle-number,
        fleet-id: fleet-id,
        make-model: make-model,
        year: year,
        tire-count: tire-count,
        recommended-pressure-front: recommended-pressure-front,
        recommended-pressure-rear: recommended-pressure-rear,
        active: true,
        registered-at: block-height,
        last-inspection: u0
      }
    )
    (var-set vehicle-counter new-vehicle-id)
    (ok new-vehicle-id)
  )
)

;; Register an inspector
(define-public (register-inspector
  (inspector-address principal)
  (inspector-name (string-ascii 100))
  (certification-number (string-ascii 50))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set inspectors
      { inspector-address: inspector-address }
      {
        inspector-name: inspector-name,
        certification-number: certification-number,
        active: true,
        registered-at: block-height,
        total-inspections: u0
      }
    )
    (ok true)
  )
)

;; Schedule an inspection
(define-public (schedule-inspection
  (vehicle-id uint)
  (inspector principal)
  (scheduled-date uint)
  (location (string-ascii 100))
)
  (let
    (
      (new-inspection-id (+ (var-get inspection-counter) u1))
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (inspector-info (unwrap! (map-get? inspectors { inspector-address: inspector }) err-not-found))
    )
    (asserts! (get active vehicle-info) err-vehicle-inactive)
    (asserts! (get active inspector-info) err-unauthorized)
    
    (map-set inspections
      { inspection-id: new-inspection-id }
      {
        vehicle-id: vehicle-id,
        inspector: inspector,
        scheduled-date: scheduled-date,
        completed-date: none,
        status: status-scheduled,
        location: location,
        notes: "",
        issues-found: false,
        adjustments-needed: false
      }
    )
    
    (var-set inspection-counter new-inspection-id)
    (ok new-inspection-id)
  )
)

;; Start inspection
(define-public (start-inspection (inspection-id uint))
  (let
    (
      (inspection-info (unwrap! (map-get? inspections { inspection-id: inspection-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get inspector inspection-info)) err-unauthorized)
    (asserts! (is-eq (get status inspection-info) status-scheduled) err-invalid-status)
    
    (map-set inspections
      { inspection-id: inspection-id }
      (merge inspection-info { status: status-in-progress })
    )
    (ok true)
  )
)

;; Record tire pressure reading
(define-public (record-pressure-reading
  (inspection-id uint)
  (tire-position uint)
  (pressure-psi uint)
  (recommended-psi uint)
  (tread-depth uint)
  (visual-condition (string-ascii 100))
)
  (let
    (
      (inspection-info (unwrap! (map-get? inspections { inspection-id: inspection-id }) err-not-found))
      (pressure-diff (if (> pressure-psi recommended-psi)
                         (- pressure-psi recommended-psi)
                         (- recommended-psi pressure-psi)))
      (pressure-status-code (if (< pressure-diff u5)
                                pressure-normal
                                (if (and (>= pressure-diff u5) (< pressure-diff u10))
                                    (if (> pressure-psi recommended-psi) pressure-high pressure-low)
                                    pressure-critical)))
      (needs-attention (or (>= pressure-diff u5) (< tread-depth u3)))
    )
    (asserts! (is-eq tx-sender (get inspector inspection-info)) err-unauthorized)
    (asserts! (is-eq (get status inspection-info) status-in-progress) err-invalid-status)
    
    (map-set pressure-readings
      { inspection-id: inspection-id, tire-position: tire-position }
      {
        pressure-psi: pressure-psi,
        recommended-psi: recommended-psi,
        pressure-status: pressure-status-code,
        tread-depth: tread-depth,
        visual-condition: visual-condition,
        requires-attention: needs-attention,
        reading-timestamp: block-height
      }
    )
    
    (if (is-eq pressure-status-code pressure-critical)
      (var-set total-blowout-preventions (+ (var-get total-blowout-preventions) u1))
      true
    )
    
    (ok true)
  )
)

;; Record pressure adjustment
(define-public (record-adjustment
  (inspection-id uint)
  (vehicle-id uint)
  (tire-position uint)
  (before-pressure uint)
  (after-pressure uint)
  (target-pressure uint)
  (adjustment-type (string-ascii 20))
  (equipment-used (string-ascii 100))
  (time-taken uint)
)
  (let
    (
      (new-adjustment-id (+ (var-get adjustment-counter) u1))
      (inspection-info (unwrap! (map-get? inspections { inspection-id: inspection-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get inspector inspection-info)) err-unauthorized)
    
    (map-set adjustments
      { adjustment-id: new-adjustment-id }
      {
        inspection-id: inspection-id,
        vehicle-id: vehicle-id,
        tire-position: tire-position,
        before-pressure: before-pressure,
        after-pressure: after-pressure,
        target-pressure: target-pressure,
        adjustment-type: adjustment-type,
        performed-by: tx-sender,
        performed-at: block-height,
        equipment-used: equipment-used,
        time-taken: time-taken
      }
    )
    
    (var-set adjustment-counter new-adjustment-id)
    (ok new-adjustment-id)
  )
)

;; Complete inspection
(define-public (complete-inspection
  (inspection-id uint)
  (notes (string-ascii 500))
  (issues-found bool)
  (adjustments-needed bool)
)
  (let
    (
      (inspection-info (unwrap! (map-get? inspections { inspection-id: inspection-id }) err-not-found))
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: (get vehicle-id inspection-info) }) err-not-found))
      (inspector-info (unwrap! (map-get? inspectors { inspector-address: tx-sender }) err-not-found))
    )
    (asserts! (is-eq tx-sender (get inspector inspection-info)) err-unauthorized)
    (asserts! (is-eq (get status inspection-info) status-in-progress) err-invalid-status)
    
    (map-set inspections
      { inspection-id: inspection-id }
      (merge inspection-info {
        completed-date: (some block-height),
        status: status-completed,
        notes: notes,
        issues-found: issues-found,
        adjustments-needed: adjustments-needed
      })
    )
    
    (map-set vehicles
      { vehicle-id: (get vehicle-id inspection-info) }
      (merge vehicle-info { last-inspection: block-height })
    )
    
    (map-set inspectors
      { inspector-address: tx-sender }
      (merge inspector-info {
        total-inspections: (+ (get total-inspections inspector-info) u1)
      })
    )
    
    (var-set total-inspections (+ (var-get total-inspections) u1))
    (ok true)
  )
)

;; Schedule maintenance
(define-public (schedule-maintenance
  (vehicle-id uint)
  (maintenance-type (string-ascii 50))
  (tire-positions (list 6 uint))
  (description (string-ascii 300))
  (scheduled-date uint)
  (cost uint)
  (vendor (string-ascii 100))
)
  (let
    (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (current-count (get count (default-to { count: u0 } (map-get? vehicle-maintenance-counter { vehicle-id: vehicle-id }))))
      (new-maintenance-id (+ current-count u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (get active vehicle-info) err-vehicle-inactive)
    
    (map-set maintenance-records
      { vehicle-id: vehicle-id, maintenance-id: new-maintenance-id }
      {
        maintenance-type: maintenance-type,
        tire-positions: tire-positions,
        description: description,
        scheduled-date: scheduled-date,
        completed-date: none,
        performed-by: none,
        cost: cost,
        vendor: vendor
      }
    )
    
    (map-set vehicle-maintenance-counter
      { vehicle-id: vehicle-id }
      { count: new-maintenance-id }
    )
    
    (ok new-maintenance-id)
  )
)

;; Complete maintenance
(define-public (complete-maintenance
  (vehicle-id uint)
  (maintenance-id uint)
  (performed-by principal)
)
  (let
    (
      (maintenance-info (unwrap! (map-get? maintenance-records { vehicle-id: vehicle-id, maintenance-id: maintenance-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set maintenance-records
      { vehicle-id: vehicle-id, maintenance-id: maintenance-id }
      (merge maintenance-info {
        completed-date: (some block-height),
        performed-by: (some performed-by)
      })
    )
    
    (ok true)
  )
)

;; Record blowout incident
(define-public (record-blowout-incident
  (vehicle-id uint)
  (tire-position uint)
  (last-inspection-date uint)
  (last-pressure-reading uint)
  (incident-description (string-ascii 300))
  (preventable bool)
  (cost-impact uint)
)
  (let
    (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
      (current-count (get count (default-to { count: u0 } (map-get? vehicle-incident-counter { vehicle-id: vehicle-id }))))
      (new-incident-id (+ current-count u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set blowout-incidents
      { vehicle-id: vehicle-id, incident-id: new-incident-id }
      {
        incident-date: block-height,
        tire-position: tire-position,
        last-inspection-date: last-inspection-date,
        last-pressure-reading: last-pressure-reading,
        incident-description: incident-description,
        preventable: preventable,
        cost-impact: cost-impact
      }
    )
    
    (map-set vehicle-incident-counter
      { vehicle-id: vehicle-id }
      { count: new-incident-id }
    )
    
    (ok new-incident-id)
  )
)

;; Deactivate vehicle
(define-public (deactivate-vehicle (vehicle-id uint))
  (let
    (
      (vehicle-info (unwrap! (map-get? vehicles { vehicle-id: vehicle-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set vehicles
      { vehicle-id: vehicle-id }
      (merge vehicle-info { active: false })
    )
    (ok true)
  )
)

;; Deactivate inspector
(define-public (deactivate-inspector (inspector-address principal))
  (let
    (
      (inspector-info (unwrap! (map-get? inspectors { inspector-address: inspector-address }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (map-set inspectors
      { inspector-address: inspector-address }
      (merge inspector-info { active: false })
    )
    (ok true)
  )
)


;; title: tire-pressure-inspector
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

