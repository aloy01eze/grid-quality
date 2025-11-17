;; Energy Grid Quality Management System
;; Blockchain platform for grid stability and equipment performance monitoring

(define-constant GRID_OPERATOR tx-sender)
(define-constant ERR_GRID_UNAUTHORIZED (err u400))
(define-constant ERR_NODE_NOT_REGISTERED (err u401))
(define-constant ERR_TECHNICIAN_UNQUALIFIED (err u402))
(define-constant ERR_GRID_DATA_ERROR (err u403))
(define-constant ERR_POWER_QUALITY_FAILED (err u404))
(define-constant ERR_MAINTENANCE_LICENSE_INVALID (err u405))
(define-constant ERR_EQUIPMENT_OFFLINE (err u406))

(define-data-var next-node-id uint u1)
(define-data-var grid-monitoring-active bool true)
(define-data-var minimum-power-quality-score uint u82)
(define-data-var technician-maintenance-validity-blocks uint u4380)

(define-map grid-nodes
  { node-id: uint }
  {
    node-identifier: (buff 32),
    node-classification: (string-ascii 90),
    grid-location: principal,
    operational-status: (string-ascii 80),
    node-activation-date: uint,
    last-quality-check: uint,
    quality-checks-count: uint,
    power-quality-score: uint
  }
)

(define-map power-quality-checkpoints
  { node-id: uint, checkpoint-id: uint }
  {
    check-type: (string-ascii 80),
    maintenance-technician: principal,
    check-location: (string-ascii 140),
    check-timestamp: uint,
    quality-metric: uint,
    is-passing: bool,
    node-status-hash: (buff 32)
  }
)

(define-map certified-technicians
  { technician: principal }
  {
    technician-company: (string-ascii 140),
    maintenance-specialty: (string-ascii 80),
    technician-grade: uint,
    is-authorized: bool,
    maintenance-checks-completed: uint,
    certification-date: uint
  }
)

;; Fixed missing comma after next-maintenance-location field
(define-map node-maintenance-log
  { node-id: uint }
  {
    last-maintenance-location: (string-ascii 140),
    last-check-date: uint,
    next-maintenance-location: (string-ascii 140),
    next-check-deadline: uint,
    is-offline: bool
  }
)

(define-private (validate-text-140 (input (string-ascii 140)))
  (and (> (len input) u0) (<= (len input) u140))
)

(define-private (validate-text-90 (input (string-ascii 90)))
  (and (> (len input) u0) (<= (len input) u90))
)

(define-private (validate-text-80 (input (string-ascii 80)))
  (and (> (len input) u0) (<= (len input) u80))
)

(define-private (validate-quality-metric (metric uint))
  (and (>= metric u0) (<= metric u100))
)

(define-private (validate-technician-address (tech principal))
  (not (is-eq tech 'SP000000000000000000002Q6VF78))
)

(define-private (validate-node-exists (node-id uint))
  (is-some (map-get? grid-nodes { node-id: node-id }))
)

(define-private (validate-grid-status)
  (var-get grid-monitoring-active)
)

(define-private (validate-technician-grade (grade uint))
  (and (>= grade u1) (<= grade u5))
)

(define-private (validate-node-identifier (id (buff 32)))
  (> (len id) u0)
)

(define-private (validate-maintenance-deadline (deadline uint))
  (> deadline stacks-block-height)
)

(define-private (validate-node-id (node-id uint))
  (and (> node-id u0) (< node-id (var-get next-node-id)))
)

(define-public (register-grid-technician 
  (technician principal) 
  (technician-company (string-ascii 140)) 
  (maintenance-specialty (string-ascii 80))
  (technician-grade uint))
  (begin
    (asserts! (is-eq tx-sender GRID_OPERATOR) ERR_GRID_UNAUTHORIZED)
    (asserts! (validate-grid-status) ERR_GRID_UNAUTHORIZED)
    (asserts! (validate-technician-address technician) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-140 technician-company) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-80 maintenance-specialty) ERR_GRID_DATA_ERROR)
    (asserts! (validate-technician-grade technician-grade) ERR_GRID_DATA_ERROR)
    
    (ok (map-set certified-technicians
      { technician: technician }
      { 
        technician-company: technician-company, 
        maintenance-specialty: maintenance-specialty,
        technician-grade: technician-grade,
        is-authorized: true,
        maintenance-checks-completed: u0,
        certification-date: stacks-block-height
      }
    ))
  )
)

(define-public (halt-grid-monitoring)
  (begin
    (asserts! (is-eq tx-sender GRID_OPERATOR) ERR_GRID_UNAUTHORIZED)
    (var-set grid-monitoring-active false)
    (ok true)
  )
)

(define-public (start-grid-monitoring)
  (begin
    (asserts! (is-eq tx-sender GRID_OPERATOR) ERR_GRID_UNAUTHORIZED)
    (var-set grid-monitoring-active true)
    (ok true)
  )
)

(define-public (schedule-grid-maintenance 
  (node-id uint)
  (last-maintenance-location (string-ascii 140))
  (next-maintenance-location (string-ascii 140))
  (next-check-deadline uint))
  (begin
    (asserts! (validate-grid-status) ERR_GRID_UNAUTHORIZED)
    (asserts! (validate-node-exists node-id) ERR_NODE_NOT_REGISTERED)
    (asserts! (is-certified-technician tx-sender) ERR_TECHNICIAN_UNQUALIFIED)
    (asserts! (validate-text-140 last-maintenance-location) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-140 next-maintenance-location) ERR_GRID_DATA_ERROR)
    (asserts! (validate-maintenance-deadline next-check-deadline) ERR_GRID_DATA_ERROR)
    
    (ok (map-set node-maintenance-log
      { node-id: node-id }
      {
        last-maintenance-location: last-maintenance-location,
        last-check-date: stacks-block-height,
        next-maintenance-location: next-maintenance-location,
        next-check-deadline: next-check-deadline,
        is-offline: false
      }
    ))
  )
)

(define-public (activate-grid-node 
  (node-identifier (buff 32))
  (node-classification (string-ascii 90))
  (power-quality-score uint))
  (let ((node-id (var-get next-node-id)))
    (asserts! (validate-grid-status) ERR_GRID_UNAUTHORIZED)
    (asserts! (is-certified-technician tx-sender) ERR_GRID_UNAUTHORIZED)
    (asserts! (validate-node-identifier node-identifier) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-90 node-classification) ERR_GRID_DATA_ERROR)
    (asserts! (validate-quality-metric power-quality-score) ERR_GRID_DATA_ERROR)
    (asserts! (>= power-quality-score (var-get minimum-power-quality-score)) ERR_POWER_QUALITY_FAILED)
    
    (map-set grid-nodes
      { node-id: node-id }
      {
        node-identifier: node-identifier,
        node-classification: node-classification,
        grid-location: tx-sender,
        operational-status: "activated",
        node-activation-date: stacks-block-height,
        last-quality-check: stacks-block-height,
        quality-checks-count: u0,
        power-quality-score: power-quality-score
      }
    )
    
    (map-set power-quality-checkpoints
      { node-id: node-id, checkpoint-id: u0 }
      {
        check-type: "initial-activation",
        maintenance-technician: tx-sender,
        check-location: "Grid Entry Point",
        check-timestamp: stacks-block-height,
        quality-metric: power-quality-score,
        is-passing: true,
        node-status-hash: node-identifier
      }
    )
    
    (var-set next-node-id (+ node-id u1))
    (ok node-id)
  )
)

(define-public (add-quality-checkpoint 
  (node-id uint) 
  (check-type (string-ascii 80)) 
  (check-location (string-ascii 140)) 
  (quality-metric uint)
  (node-status-hash (buff 32)))
  (let ((checkpoint-id (+ (get-checkpoint-tally node-id) u1))
        (node-data (unwrap! (map-get? grid-nodes { node-id: node-id }) ERR_NODE_NOT_REGISTERED)))
    (asserts! (validate-grid-status) ERR_GRID_UNAUTHORIZED)
    (asserts! (is-certified-technician tx-sender) ERR_TECHNICIAN_UNQUALIFIED)
    (asserts! (validate-node-id node-id) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-80 check-type) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-140 check-location) ERR_GRID_DATA_ERROR)
    (asserts! (validate-quality-metric quality-metric) ERR_GRID_DATA_ERROR)
    (asserts! (>= quality-metric (var-get minimum-power-quality-score)) ERR_POWER_QUALITY_FAILED)
    (asserts! (validate-node-identifier node-status-hash) ERR_GRID_DATA_ERROR)
    
    (map-set power-quality-checkpoints
      { node-id: node-id, checkpoint-id: checkpoint-id }
      {
        check-type: check-type,
        maintenance-technician: tx-sender,
        check-location: check-location,
        check-timestamp: stacks-block-height,
        quality-metric: quality-metric,
        is-passing: (>= quality-metric (var-get minimum-power-quality-score)),
        node-status-hash: node-status-hash
      }
    )
    
    (map-set grid-nodes
      { node-id: node-id }
      (merge node-data
             { 
               operational-status: check-type,
               last-quality-check: stacks-block-height,
               quality-checks-count: (+ (get quality-checks-count node-data) u1),
               power-quality-score: quality-metric
             })
    )
    
    (map-set certified-technicians
      { technician: tx-sender }
      (merge (unwrap-panic (map-get? certified-technicians { technician: tx-sender }))
             { maintenance-checks-completed: (+ (get maintenance-checks-completed (unwrap-panic (map-get? certified-technicians { technician: tx-sender }))) u1) })
    )
    
    (ok checkpoint-id)
  )
)

(define-public (take-node-offline (node-id uint) (offline-reason (string-ascii 140)))
  (let ((node-data (unwrap! (map-get? grid-nodes { node-id: node-id }) ERR_NODE_NOT_REGISTERED)))
    (asserts! (validate-grid-status) ERR_GRID_UNAUTHORIZED)
    (asserts! (or (is-eq tx-sender GRID_OPERATOR) 
                  (is-eq tx-sender (get grid-location node-data))) ERR_GRID_UNAUTHORIZED)
    (asserts! (validate-node-id node-id) ERR_GRID_DATA_ERROR)
    (asserts! (validate-text-140 offline-reason) ERR_GRID_DATA_ERROR)
    
    (map-set node-maintenance-log
      { node-id: node-id }
      (merge (default-to 
               { last-maintenance-location: "Unknown", last-check-date: u0, next-maintenance-location: "Unknown", next-check-deadline: u0, is-offline: false }
               (map-get? node-maintenance-log { node-id: node-id }))
             { is-offline: true })
    )
    
    (map-set grid-nodes
      { node-id: node-id }
      (merge node-data { operational-status: "offline" })
    )
    
    (ok true)
  )
)

(define-read-only (get-grid-node (node-id uint))
  (map-get? grid-nodes { node-id: node-id })
)

(define-read-only (get-quality-checkpoint (node-id uint) (checkpoint-id uint))
  (map-get? power-quality-checkpoints { node-id: node-id, checkpoint-id: checkpoint-id })
)

(define-read-only (get-maintenance-log (node-id uint))
  (map-get? node-maintenance-log { node-id: node-id })
)

(define-read-only (is-certified-technician (technician principal))
  (match (map-get? certified-technicians { technician: technician })
    tech-data (and (get is-authorized tech-data) 
                       (< (- stacks-block-height (get certification-date tech-data)) (var-get technician-maintenance-validity-blocks)))
    false
  )
)

(define-read-only (get-technician-profile (technician principal))
  (map-get? certified-technicians { technician: technician })
)

(define-read-only (get-checkpoint-tally (node-id uint))
  (match (map-get? grid-nodes { node-id: node-id })
    node-data (get quality-checks-count node-data)
    u0
  )
)

(define-read-only (get-grid-configuration)
  {
    is-active: (var-get grid-monitoring-active),
    next-node-id: (var-get next-node-id),
    minimum-power-quality-score: (var-get minimum-power-quality-score),
    technician-maintenance-validity: (var-get technician-maintenance-validity-blocks)
  }
)

(define-read-only (verify-node-performance (node-id uint))
  (let ((node-data (map-get? grid-nodes { node-id: node-id }))
        (maintenance-data (map-get? node-maintenance-log { node-id: node-id })))
    (match node-data
      node (and (>= (get power-quality-score node) (var-get minimum-power-quality-score))
                (> (get quality-checks-count node) u0)
                (< (- stacks-block-height (get last-quality-check node)) (var-get technician-maintenance-validity-blocks))
                (match maintenance-data
                  maint (not (get is-offline maint))
                  true))
      false
    )
  )
)

(define-read-only (check-power-quality-degradation (node-id uint))
  (let ((node-data (map-get? grid-nodes { node-id: node-id })))
    (match node-data
      node (< (get power-quality-score node) (var-get minimum-power-quality-score))
      true
    )
  )
)

(define-read-only (get-node-offline-status (node-id uint))
  (match (map-get? node-maintenance-log { node-id: node-id })
    maint-data (get is-offline maint-data)
    false
  )
)
