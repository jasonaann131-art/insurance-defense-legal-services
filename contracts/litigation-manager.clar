;; Insurance Defense Litigation Manager
;; Case management and trial coordination for defense law firms

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-invalid-status (err u103))

(define-map cases
  { case-id: uint }
  {
    case-number: (string-ascii 50),
    claim-amount: uint,
    filing-date: uint,
    status: (string-ascii 30),
    assigned-attorney: principal,
    trial-date: uint
  }
)

(define-map discovery-items
  { discovery-id: uint }
  {
    case-id: uint,
    item-type: (string-ascii 50),
    description: (string-ascii 200),
    due-date: uint,
    completed: bool,
    coordinator: principal
  }
)

(define-map expert-witnesses
  { expert-id: uint }
  {
    case-id: uint,
    expert-name: (string-ascii 100),
    specialty: (string-ascii 100),
    retention-date: uint,
    fee-amount: uint,
    approved: bool
  }
)

(define-map trial-preparations
  { prep-id: uint }
  {
    case-id: uint,
    task-description: (string-ascii 200),
    assigned-to: principal,
    deadline: uint,
    completed: bool
  }
)

(define-map authorized-attorneys { attorney: principal } { active: bool })

(define-data-var case-nonce uint u0)
(define-data-var discovery-nonce uint u0)
(define-data-var expert-nonce uint u0)
(define-data-var prep-nonce uint u0)

(define-public (authorize-attorney (attorney principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set authorized-attorneys { attorney: attorney } { active: true }))
  )
)

(define-public (create-case (case-number (string-ascii 50)) (claim-amount uint) (assigned-attorney principal) (trial-date uint))
  (let ((case-id (var-get case-nonce)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set case-nonce (+ case-id u1))
    (ok (map-set cases
      { case-id: case-id }
      {
        case-number: case-number,
        claim-amount: claim-amount,
        filing-date: stacks-block-height,
        status: "active",
        assigned-attorney: assigned-attorney,
        trial-date: trial-date
      }
    ))
  )
)

(define-public (update-case-status (case-id uint) (new-status (string-ascii 30)))
  (let ((case-data (unwrap! (map-get? cases { case-id: case-id }) err-not-found)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (ok (map-set cases
      { case-id: case-id }
      (merge case-data { status: new-status })
    ))
  )
)

(define-public (add-discovery-item (case-id uint) (item-type (string-ascii 50)) (description (string-ascii 200)) (due-date uint))
  (let ((discovery-id (var-get discovery-nonce)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (var-set discovery-nonce (+ discovery-id u1))
    (ok (map-set discovery-items
      { discovery-id: discovery-id }
      {
        case-id: case-id,
        item-type: item-type,
        description: description,
        due-date: due-date,
        completed: false,
        coordinator: tx-sender
      }
    ))
  )
)

(define-public (complete-discovery (discovery-id uint))
  (let ((item (unwrap! (map-get? discovery-items { discovery-id: discovery-id }) err-not-found)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (ok (map-set discovery-items
      { discovery-id: discovery-id }
      (merge item { completed: true })
    ))
  )
)

(define-public (select-expert (case-id uint) (expert-name (string-ascii 100)) (specialty (string-ascii 100)) (fee-amount uint))
  (let ((expert-id (var-get expert-nonce)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (var-set expert-nonce (+ expert-id u1))
    (ok (map-set expert-witnesses
      { expert-id: expert-id }
      {
        case-id: case-id,
        expert-name: expert-name,
        specialty: specialty,
        retention-date: stacks-block-height,
        fee-amount: fee-amount,
        approved: false
      }
    ))
  )
)

(define-public (approve-expert (expert-id uint))
  (let ((expert (unwrap! (map-get? expert-witnesses { expert-id: expert-id }) err-not-found)))
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set expert-witnesses
      { expert-id: expert-id }
      (merge expert { approved: true })
    ))
  )
)

(define-public (add-trial-prep (case-id uint) (task-description (string-ascii 200)) (assigned-to principal) (deadline uint))
  (let ((prep-id (var-get prep-nonce)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (var-set prep-nonce (+ prep-id u1))
    (ok (map-set trial-preparations
      { prep-id: prep-id }
      {
        case-id: case-id,
        task-description: task-description,
        assigned-to: assigned-to,
        deadline: deadline,
        completed: false
      }
    ))
  )
)

(define-public (complete-prep-task (prep-id uint))
  (let ((task (unwrap! (map-get? trial-preparations { prep-id: prep-id }) err-not-found)))
    (asserts! (is-authorized tx-sender) err-unauthorized)
    (ok (map-set trial-preparations
      { prep-id: prep-id }
      (merge task { completed: true })
    ))
  )
)

(define-read-only (get-case (case-id uint))
  (map-get? cases { case-id: case-id })
)

(define-read-only (get-discovery-item (discovery-id uint))
  (map-get? discovery-items { discovery-id: discovery-id })
)

(define-read-only (get-expert (expert-id uint))
  (map-get? expert-witnesses { expert-id: expert-id })
)

(define-read-only (get-prep-task (prep-id uint))
  (map-get? trial-preparations { prep-id: prep-id })
)

(define-read-only (is-authorized (attorney principal))
  (default-to false (get active (map-get? authorized-attorneys { attorney: attorney })))
)

(define-read-only (get-case-count)
  (ok (var-get case-nonce))
)
