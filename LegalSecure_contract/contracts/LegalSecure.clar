;; title: LegalSecure
;; version: 1.0.0
;; summary: Legal service escrow contract
;; description: A specialized escrow contract for legal service payments,
;;              securing tokenized funds until case resolution or service delivery confirmation.

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ESCROW-NOT-FOUND (err u101))
(define-constant ERR-ESCROW-ALREADY-EXISTS (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-ESCROW-NOT-FUNDED (err u104))
(define-constant ERR-ESCROW-ALREADY-RESOLVED (err u105))
(define-constant ERR-INVALID-STATUS (err u106))
(define-constant ERR-TRANSFER-FAILED (err u107))
(define-constant ERR-DISPUTE-EXISTS (err u108))
(define-constant ERR-NO-DISPUTE (err u109))
(define-constant ERR-SAME-PARTY (err u110))

;; Escrow status constants
(define-constant STATUS-CREATED u1)
(define-constant STATUS-FUNDED u2)
(define-constant STATUS-DELIVERED u3)
(define-constant STATUS-COMPLETED u4)
(define-constant STATUS-DISPUTED u5)
(define-constant STATUS-REFUNDED u6)
(define-constant STATUS-CANCELLED u7)

;; data vars
(define-data-var escrow-nonce uint u0)

;; data maps
(define-map escrows
    { escrow-id: uint }
    {
        client: principal,
        attorney: principal,
        amount: uint,
        status: uint,
        case-description: (string-utf8 256),
        created-at: uint,
        funded-at: uint,
        resolved-at: uint
    }
)

(define-map disputes
    { escrow-id: uint }
    {
        raised-by: principal,
        reason: (string-utf8 256),
        raised-at: uint
    }
)

;; public functions

;; Create a new escrow agreement between client and attorney
(define-public (create-escrow
    (attorney principal)
    (amount uint)
    (case-description (string-utf8 256)))
    (let
        (
            (escrow-id (var-get escrow-nonce))
        )
        ;; Validate inputs
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (not (is-eq tx-sender attorney)) ERR-SAME-PARTY)

        ;; Create the escrow
        (map-set escrows
            { escrow-id: escrow-id }
            {
                client: tx-sender,
                attorney: attorney,
                amount: amount,
                status: STATUS-CREATED,
                case-description: case-description,
                created-at: stacks-block-height,
                funded-at: u0,
                resolved-at: u0
            }
        )

        ;; Increment nonce
        (var-set escrow-nonce (+ escrow-id u1))

        (ok escrow-id)
    )
)

;; Fund the escrow with STX tokens
(define-public (fund-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (amount (get amount escrow))
            (client (get client escrow))
            (status (get status escrow))
        )
        ;; Validate
        (asserts! (is-eq tx-sender client) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq status STATUS-CREATED) ERR-INVALID-STATUS)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update escrow status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-FUNDED,
                funded-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Attorney marks service as delivered
(define-public (mark-delivered (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (attorney (get attorney escrow))
            (status (get status escrow))
        )
        ;; Validate
        (asserts! (is-eq tx-sender attorney) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq status STATUS-FUNDED) ERR-INVALID-STATUS)

        ;; Update status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-DELIVERED
            })
        )

        (ok true)
    )
)

;; Client confirms service completion and releases funds to attorney
(define-public (confirm-completion (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (attorney (get attorney escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Validate
        (asserts! (is-eq tx-sender client) ERR-NOT-AUTHORIZED)
        (asserts! (is-eq status STATUS-DELIVERED) ERR-INVALID-STATUS)

        ;; Transfer funds to attorney
        (try! (as-contract (stx-transfer? amount tx-sender attorney)))

        ;; Update status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-COMPLETED,
                resolved-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Raise a dispute on an escrow
(define-public (raise-dispute (escrow-id uint) (reason (string-utf8 256)))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (attorney (get attorney escrow))
            (status (get status escrow))
        )
        ;; Validate - only client or attorney can raise dispute
        (asserts! (or (is-eq tx-sender client) (is-eq tx-sender attorney)) ERR-NOT-AUTHORIZED)
        ;; Must be in funded or delivered status
        (asserts! (or (is-eq status STATUS-FUNDED) (is-eq status STATUS-DELIVERED)) ERR-INVALID-STATUS)
        ;; Check no existing dispute
        (asserts! (is-none (map-get? disputes { escrow-id: escrow-id })) ERR-DISPUTE-EXISTS)

        ;; Create dispute record
        (map-set disputes
            { escrow-id: escrow-id }
            {
                raised-by: tx-sender,
                reason: reason,
                raised-at: stacks-block-height
            }
        )

        ;; Update escrow status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-DISPUTED
            })
        )

        (ok true)
    )
)

;; Contract owner resolves dispute - can release to attorney or refund to client
(define-public (resolve-dispute (escrow-id uint) (release-to-attorney bool))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (attorney (get attorney escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Only contract owner can resolve disputes
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        ;; Must be in disputed status
        (asserts! (is-eq status STATUS-DISPUTED) ERR-INVALID-STATUS)

        ;; Transfer funds based on resolution
        (if release-to-attorney
            (try! (as-contract (stx-transfer? amount tx-sender attorney)))
            (try! (as-contract (stx-transfer? amount tx-sender client)))
        )

        ;; Update escrow status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: (if release-to-attorney STATUS-COMPLETED STATUS-REFUNDED),
                resolved-at: stacks-block-height
            })
        )

        ;; Remove dispute record
        (map-delete disputes { escrow-id: escrow-id })

        (ok true)
    )
)

;; Cancel escrow (only before funding)
(define-public (cancel-escrow (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (status (get status escrow))
        )
        ;; Only client can cancel
        (asserts! (is-eq tx-sender client) ERR-NOT-AUTHORIZED)
        ;; Can only cancel if not yet funded
        (asserts! (is-eq status STATUS-CREATED) ERR-INVALID-STATUS)

        ;; Update status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-CANCELLED,
                resolved-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Request refund (mutual agreement - attorney initiates)
(define-public (initiate-refund (escrow-id uint))
    (let
        (
            (escrow (unwrap! (map-get? escrows { escrow-id: escrow-id }) ERR-ESCROW-NOT-FOUND))
            (client (get client escrow))
            (attorney (get attorney escrow))
            (amount (get amount escrow))
            (status (get status escrow))
        )
        ;; Only attorney can initiate refund
        (asserts! (is-eq tx-sender attorney) ERR-NOT-AUTHORIZED)
        ;; Must be funded but not completed/disputed
        (asserts! (or (is-eq status STATUS-FUNDED) (is-eq status STATUS-DELIVERED)) ERR-INVALID-STATUS)

        ;; Transfer funds back to client
        (try! (as-contract (stx-transfer? amount tx-sender client)))

        ;; Update status
        (map-set escrows
            { escrow-id: escrow-id }
            (merge escrow {
                status: STATUS-REFUNDED,
                resolved-at: stacks-block-height
            })
        )

        (ok true)
    )
)

;; read only functions

;; Get escrow details
(define-read-only (get-escrow (escrow-id uint))
    (map-get? escrows { escrow-id: escrow-id })
)

;; Get dispute details
(define-read-only (get-dispute (escrow-id uint))
    (map-get? disputes { escrow-id: escrow-id })
)

;; Get current escrow nonce (total escrows created)
(define-read-only (get-escrow-count)
    (var-get escrow-nonce)
)

;; Check if escrow is active (funded but not resolved)
(define-read-only (is-escrow-active (escrow-id uint))
    (match (map-get? escrows { escrow-id: escrow-id })
        escrow (let
            (
                (status (get status escrow))
            )
            (or
                (is-eq status STATUS-FUNDED)
                (is-eq status STATUS-DELIVERED)
                (is-eq status STATUS-DISPUTED)
            )
        )
        false
    )
)

;; Get escrow status as string
(define-read-only (get-status-name (status uint))
    (if (is-eq status STATUS-CREATED)
        "created"
        (if (is-eq status STATUS-FUNDED)
            "funded"
            (if (is-eq status STATUS-DELIVERED)
                "delivered"
                (if (is-eq status STATUS-COMPLETED)
                    "completed"
                    (if (is-eq status STATUS-DISPUTED)
                        "disputed"
                        (if (is-eq status STATUS-REFUNDED)
                            "refunded"
                            (if (is-eq status STATUS-CANCELLED)
                                "cancelled"
                                "unknown"
                            )
                        )
                    )
                )
            )
        )
    )
)

;; Check if caller is party to escrow
(define-read-only (is-party (escrow-id uint) (caller principal))
    (match (map-get? escrows { escrow-id: escrow-id })
        escrow (or
            (is-eq caller (get client escrow))
            (is-eq caller (get attorney escrow))
        )
        false
    )
)

;; private functions
;;
