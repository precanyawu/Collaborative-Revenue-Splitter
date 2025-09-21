(define-constant ERR-NOT-AUTHORIZED u100)
(define-constant ERR-INVALID-PROJECT-ID u101)
(define-constant ERR-INVALID-MEMBER u102)
(define-constant ERR-INVALID-PERCENTAGE u103)
(define-constant ERR-PERCENTAGES-NOT-SUM-100 u104)
(define-constant ERR-NO-REVENUE u105)
(define-constant ERR-ALREADY-CLAIMED u106)
(define-constant ERR-PROJECT-NOT-FOUND u107)
(define-constant ERR-INVALID-AMOUNT u108)
(define-constant ERR-INVALID-THRESHOLD u109)
(define-constant ERR-INVALID-TOKEN u110)
(define-constant ERR-TRANSFER-FAILED u111)
(define-constant ERR-INVALID-UPDATE u112)
(define-constant ERR-UPDATE-NOT-ALLOWED u113)
(define-constant ERR-MAX-MEMBERS-EXCEEDED u114)
(define-constant ERR-INVALID-VESTING-PERIOD u115)
(define-constant ERR-INVALID-LOCK-PERIOD u116)
(define-constant ERR-INVALID-MIN-AMOUNT u117)
(define-constant ERR-INVALID-MAX-AMOUNT u118)
(define-constant ERR-INVALID-CURRENCY u119)
(define-constant ERR-INVALID-STATUS u120)
(define-constant ERR-INVALID-TIMESTAMP u121)
(define-constant ERR-INVALID-VOTE u122)
(define-constant ERR-VOTE-ALREADY-CAST u123)
(define-constant ERR-VOTING-CLOSED u124)
(define-constant ERR-INVALID-PROPOSAL u125)

(define-data-var next-project-id uint u0)
(define-data-var max-projects uint u1000)
(define-data-var distribution-fee uint u500)
(define-data-var admin-principal principal tx-sender)

(define-map projects
  uint
  {
    name: (string-utf8 100),
    creator: principal,
    total-revenue: uint,
    unclaimed-revenue: uint,
    timestamp: uint,
    status: bool,
    min-amount: uint,
    max-amount: uint,
    currency: (string-utf8 20),
    vesting-period: uint,
    lock-period: uint,
    threshold: uint
  }
)

(define-map project-members
  { project-id: uint, member: principal }
  {
    percentage: uint,
    claimed: uint,
    vested: uint,
    locked-until: uint
  }
)

(define-map project-proposals
  { project-id: uint, proposal-id: uint }
  {
    description: (string-utf8 200),
    votes-for: uint,
    votes-against: uint,
    deadline: uint,
    proposer: principal
  }
)

(define-map member-votes
  { project-id: uint, proposal-id: uint, member: principal }
  bool
)

(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

(define-read-only (get-member-share (project-id uint) (member principal))
  (map-get? project-members { project-id: project-id, member: member })
)

(define-read-only (get-proposal (project-id uint) (proposal-id uint))
  (map-get? project-proposals { project-id: project-id, proposal-id: proposal-id })
)

(define-read-only (has-voted (project-id uint) (proposal-id uint) (member principal))
  (is-some (map-get? member-votes { project-id: project-id, proposal-id: proposal-id, member: member }))
)

(define-private (validate-name (name (string-utf8 100)))
  (if (and (> (len name) u0) (<= (len name) u100))
      (ok true)
      (err ERR-INVALID-UPDATE))
)

(define-private (validate-percentage (perc uint))
  (if (and (> perc u0) (<= perc u10000))
      (ok true)
      (err ERR-INVALID-PERCENTAGE))
)

(define-private (validate-amount (amt uint))
  (if (> amt u0)
      (ok true)
      (err ERR-INVALID-AMOUNT))
)

(define-private (validate-threshold (thresh uint))
  (if (and (> thresh u0) (<= thresh u100))
      (ok true)
      (err ERR-INVALID-THRESHOLD))
)

(define-private (validate-vesting-period (period uint))
  (if (<= period u365)
      (ok true)
      (err ERR-INVALID-VESTING-PERIOD))
)

(define-private (validate-lock-period (period uint))
  (if (<= period u90)
      (ok true)
      (err ERR-INVALID-LOCK-PERIOD))
)

(define-private (validate-min-amount (min uint))
  (if (> min u0)
      (ok true)
      (err ERR-INVALID-MIN-AMOUNT))
)

(define-private (validate-max-amount (max uint))
  (if (> max u0)
      (ok true)
      (err ERR-INVALID-MAX-AMOUNT))
)

(define-private (validate-currency (cur (string-utf8 20)))
  (if (or (is-eq cur "STX") (is-eq cur "BTC") (is-eq cur "USD"))
      (ok true)
      (err ERR-INVALID-CURRENCY))
)

(define-private (validate-timestamp (ts uint))
  (if (>= ts block-height)
      (ok true)
      (err ERR-INVALID-TIMESTAMP))
)

(define-private (validate-principal (p principal))
  (if (not (is-eq p tx-sender))
      (ok true)
      (err ERR-NOT-AUTHORIZED))
)

(define-public (set-admin (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender (var-get admin-principal)) (err ERR-NOT-AUTHORIZED))
    (var-set admin-principal new-admin)
    (ok true)
  )
)

(define-public (set-max-projects (new-max uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin-principal)) (err ERR-NOT-AUTHORIZED))
    (asserts! (> new-max u0) (err ERR-INVALID_UPDATE))
    (var-set max-projects new-max)
    (ok true)
  )
)

(define-public (set-distribution-fee (new-fee uint))
  (begin
    (asserts! (is-eq tx-sender (var-get admin-principal)) (err ERR-NOT-AUTHORIZED))
    (asserts! (>= new-fee u0) (err ERR-INVALID_UPDATE))
    (var-set distribution-fee new-fee)
    (ok true)
  )
)

(define-public (create-project
  (name (string-utf8 100))
  (min-amount uint)
  (max-amount uint)
  (currency (string-utf8 20))
  (vesting-period uint)
  (lock-period uint)
  (threshold uint)
)
  (let (
    (next-id (var-get next-project-id))
  )
    (asserts! (< next-id (var-get max-projects)) (err ERR-MAX-MEMBERS-EXCEEDED))
    (try! (validate-name name))
    (try! (validate-min-amount min-amount))
    (try! (validate-max-amount max-amount))
    (try! (validate-currency currency))
    (try! (validate-vesting-period vesting-period))
    (try! (validate-lock-period lock-period))
    (try! (validate-threshold threshold))
    (map-set projects next-id
      {
        name: name,
        creator: tx-sender,
        total-revenue: u0,
        unclaimed-revenue: u0,
        timestamp: block-height,
        status: true,
        min-amount: min-amount,
        max-amount: max-amount,
        currency: currency,
        vesting-period: vesting-period,
        lock-period: lock-period,
        threshold: threshold
      }
    )
    (var-set next-project-id (+ next-id u1))
    (print { event: "project-created", id: next-id })
    (ok next-id)
  )
)

(define-public (add-member (project-id uint) (member principal) (percentage uint))
  (let ((project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND))))
    (asserts! (is-eq tx-sender (get creator project)) (err ERR-NOT-AUTHORIZED))
    (try! (validate-percentage percentage))
    (map-set project-members { project-id: project-id, member: member }
      {
        percentage: percentage,
        claimed: u0,
        vested: u0,
        locked-until: (+ block-height (get lock-period project))
      }
    )
    (ok true)
  )
)

(define-public (deposit-revenue (project-id uint) (amount uint))
  (let ((project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND))))
    (asserts! (get status project) (err ERR-INVALID-STATUS))
    (try! (validate-amount amount))
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
    (map-set projects project-id
      (merge project
        {
          total-revenue: (+ (get total-revenue project) amount),
          unclaimed-revenue: (+ (get unclaimed-revenue project) amount)
        }
      )
    )
    (print { event: "revenue-deposited", project-id: project-id, amount: amount })
    (ok true)
  )
)

(define-public (distribute-shares (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND)))
    (unclaimed (get unclaimed-revenue project))
    (creator (get creator project))
  )
    (asserts! (is-eq tx-sender creator) (err ERR-NOT-AUTHORIZED))
    (asserts! (> unclaimed u0) (err ERR-NO-REVENUE))
    (begin
      (map-set project-members { project-id: project-id, member: creator }
        (merge (unwrap! (map-get? project-members { project-id: project-id, member: creator }) { percentage: u10000, claimed: u0, vested: u0, locked-until: u0 })
          { vested: (+ (get vested (unwrap! (map-get? project-members { project-id: project-id, member: creator }) { percentage: u10000, claimed: u0, vested: u0, locked-until: u0 })) unclaimed) }
        )
      )
      (map-set projects project-id (merge project { unclaimed-revenue: u0 }))
      (ok true)
    )
  )
)

(define-public (claim-share (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND)))
    (share-info (unwrap! (map-get? project-members { project-id: project-id, member: tx-sender }) (err ERR-INVALID-MEMBER)))
    (vested (get vested share-info))
    (locked-until (get locked-until share-info))
  )
    (asserts! (>= block-height locked-until) (err ERR-INVALID-TIMESTAMP))
    (asserts! (> vested u0) (err ERR-ALREADY-CLAIMED))
    (try! (as-contract (stx-transfer? vested (as-contract tx-sender) tx-sender)))
    (map-set project-members { project-id: project-id, member: tx-sender }
      (merge share-info { 
        vested: u0, 
        claimed: (+ (get claimed share-info) vested) 
      })
    )
    (print { event: "share-claimed", project-id: project-id, amount: vested })
    (ok vested)
  )
)

(define-public (create-proposal (project-id uint) (description (string-utf8 200)) (deadline uint))
  (let ((project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND))))
    (asserts! (is-some (map-get? project-members { project-id: project-id, member: tx-sender })) (err ERR-NOT-AUTHORIZED))
    (try! (validate-timestamp deadline))
    (let (
      (proposal-count (fold count-proposals u0 (map keys { project-id: project-id })))
      (proposal-id (+ proposal-count u1))
    )
      (map-set project-proposals { project-id: project-id, proposal-id: proposal-id }
        {
          description: description,
          votes-for: u0,
          votes-against: u0,
          deadline: deadline,
          proposer: tx-sender
        }
      )
      (ok proposal-id)
    )
  )
)

(define-private (count-proposals (count uint) (key uint))
  (+ count u1)
)

(define-public (vote-on-proposal (project-id uint) (proposal-id uint) (vote bool))
  (let (
    (project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND)))
    (proposal (unwrap! (map-get? project-proposals { project-id: project-id, proposal-id: proposal-id }) (err ERR-INVALID-PROPOSAL)))
  )
    (asserts! (is-some (map-get? project-members { project-id: project-id, member: tx-sender })) (err ERR-NOT-AUTHORIZED))
    (asserts! (< block-height (get deadline proposal)) (err ERR-VOTING-CLOSED))
    (asserts! (not (has-voted project-id proposal-id tx-sender)) (err ERR-VOTE-ALREADY-CAST))
    (map-set member-votes { project-id: project-id, proposal-id: proposal-id, member: tx-sender } vote)
    (if vote
        (map-set project-proposals { project-id: project-id, proposal-id: proposal-id }
          (merge proposal { votes-for: (+ (get votes-for proposal) u1) })
        )
        (map-set project-proposals { project-id: project-id, proposal-id: proposal-id }
          (merge proposal { votes-against: (+ (get votes-against proposal) u1) })
        )
    )
    (ok true)
  )
)

(define-public (update-project (project-id uint) (new-name (string-utf8 100)) (new-threshold uint))
  (let ((project (unwrap! (map-get? projects project-id) (err ERR-PROJECT-NOT-FOUND))))
    (asserts! (is-eq tx-sender (get creator project)) (err ERR-NOT-AUTHORIZED))
    (try! (validate-name new-name))
    (try! (validate-threshold new-threshold))
    (map-set projects project-id
      (merge project
        {
          name: new-name,
          threshold: new-threshold,
          timestamp: block-height
        }
      )
    )
    (print { event: "project-updated", id: project-id })
    (ok true)
  )
)

(define-public (get-project-count)
  (ok (var-get next-project-id))
)