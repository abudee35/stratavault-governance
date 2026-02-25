;; ============================================================
;; Contract: stratavault-governance.clar
;; Purpose : Multi-layer governance engine
;; ============================================================

;; -------------------------
;; ERRORS
;; -------------------------
(define-constant ERR-NOT-OWNER          (err u50001))
(define-constant ERR-NOT-FOUND          (err u50002))
(define-constant ERR-INVALID-STATE      (err u50003))
(define-constant ERR-ALREADY-VOTED      (err u50004))
(define-constant ERR-NOT-ELIGIBLE       (err u50005))
(define-constant ERR-TOO-EARLY          (err u50006))

;; -------------------------
;; CONSTANTS
;; -------------------------
(define-constant CONTRACT-OWNER tx-sender)

(define-constant STATE-DRAFT u0)
(define-constant STATE-SCREENING u1)
(define-constant STATE-VOTING u2)
(define-constant STATE-TIMELOCK u3)
(define-constant STATE-EXECUTED u4)
(define-constant STATE-CANCELLED u5)

(define-constant VOTING-DURATION u144)      ;; ~1 day
(define-constant TIMELOCK-DELAY u72)        ;; delay before execution

;; -------------------------
;; STORAGE
;; -------------------------

(define-map proposals
  uint
  {
    proposer: principal,
    state: uint,
    for-votes: uint,
    against-votes: uint,
    start-block: uint,
    timelock-start: uint
  }
)

(define-map votes
  { proposal-id: uint, voter: principal }
  bool
)

(define-data-var proposal-nonce uint u0)

;; -------------------------
;; READ HELPERS
;; -------------------------

(define-read-only (is-owner?)
  (is-eq tx-sender CONTRACT-OWNER)
)

(define-read-only (get-proposal (id uint))
  (map-get? proposals id)
)

;; -------------------------
;; CREATE PROPOSAL
;; -------------------------

(define-public (create-proposal)
  (let ((id (+ (var-get proposal-nonce) u1)))
    (begin
      (var-set proposal-nonce id)
      (map-set proposals id {
        proposer: tx-sender,
        state: STATE-SCREENING,
        for-votes: u0,
        against-votes: u0,
        start-block: stacks-block-height,
        timelock-start: u0
      })
      (ok id)
    )
  )
)

;; -------------------------
;; SCREENING APPROVAL
;; Owner moves to voting stage
;; -------------------------

(define-public (approve-screening (id uint))
  (let ((prop (map-get? proposals id)))
    (begin
      (asserts! (is-owner?) ERR-NOT-OWNER)
      (asserts! (is-some prop) ERR-NOT-FOUND)
      (asserts!
        (is-eq (get state (unwrap! prop ERR-NOT-FOUND)) STATE-SCREENING)
        ERR-INVALID-STATE
      )

      (map-set proposals id
        (merge (unwrap! prop ERR-NOT-FOUND)
               { state: STATE-VOTING,
                 start-block: stacks-block-height })
      )

      (ok true)
    )
  )
)

;; -------------------------
;; VOTING
;; -------------------------

(define-public (vote (id uint) (support bool))
  (let ((prop (map-get? proposals id)))
    (begin
      (asserts! (is-some prop) ERR-NOT-FOUND)
      (asserts!
        (is-eq (get state (unwrap! prop ERR-NOT-FOUND)) STATE-VOTING)
        ERR-INVALID-STATE
      )

      (asserts!
        (< stacks-block-height
           (+ (get start-block (unwrap! prop ERR-NOT-FOUND))
              VOTING-DURATION))
        ERR-TOO-EARLY
      )

      (asserts!
        (is-none (map-get? votes { proposal-id: id, voter: tx-sender }))
        ERR-ALREADY-VOTED
      )

      (map-set votes { proposal-id: id, voter: tx-sender } true)

      (if support
          (map-set proposals id
            (merge (unwrap! prop ERR-NOT-FOUND)
                   { for-votes:
                     (+ (get for-votes (unwrap! prop ERR-NOT-FOUND)) u1) }))
          (map-set proposals id
            (merge (unwrap! prop ERR-NOT-FOUND)
                   { against-votes:
                     (+ (get against-votes (unwrap! prop ERR-NOT-FOUND)) u1) }))
      )

      (ok true)
    )
  )
)

;; -------------------------
;; FINALIZE VOTE
;; -------------------------

(define-public (finalize (id uint))
  (let ((prop (map-get? proposals id)))
    (begin
      (asserts! (is-some prop) ERR-NOT-FOUND)

      (asserts!
        (>= stacks-block-height
            (+ (get start-block (unwrap! prop ERR-NOT-FOUND))
               VOTING-DURATION))
        ERR-TOO-EARLY
      )

      (asserts!
        (is-eq (get state (unwrap! prop ERR-NOT-FOUND)) STATE-VOTING)
        ERR-INVALID-STATE
      )

      (if (> (get for-votes (unwrap! prop ERR-NOT-FOUND))
             (get against-votes (unwrap! prop ERR-NOT-FOUND)))
          (map-set proposals id
            (merge (unwrap! prop ERR-NOT-FOUND)
                   { state: STATE-TIMELOCK,
                     timelock-start: stacks-block-height }))
          (map-set proposals id
            (merge (unwrap! prop ERR-NOT-FOUND)
                   { state: STATE-CANCELLED }))
      )

      (ok true)
    )
  )
)

;; -------------------------
;; EXECUTE AFTER TIMELOCK
;; -------------------------

(define-public (execute (id uint))
  (let ((prop (map-get? proposals id)))
    (begin
      (asserts! (is-some prop) ERR-NOT-FOUND)

      (asserts!
        (is-eq (get state (unwrap! prop ERR-NOT-FOUND)) STATE-TIMELOCK)
        ERR-INVALID-STATE
      )

      (asserts!
        (>= stacks-block-height
            (+ (get timelock-start (unwrap! prop ERR-NOT-FOUND))
               TIMELOCK-DELAY))
        ERR-TOO-EARLY
      )

      (map-set proposals id
        (merge (unwrap! prop ERR-NOT-FOUND)
               { state: STATE-EXECUTED }))

      (ok true)
    )
  )
)
