;; title: WorksVote
;; version: 1.0.0
;; summary: Municipal voting platform for construction and public works initiatives
;; description: Features transparent proposals, multi-phase approvals, and escrow-managed project funding

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_PROPOSAL_NOT_FOUND (err u101))
(define-constant ERR_INVALID_PHASE (err u102))
(define-constant ERR_ALREADY_VOTED (err u103))
(define-constant ERR_VOTING_CLOSED (err u104))
(define-constant ERR_INSUFFICIENT_FUNDS (err u105))
(define-constant ERR_INVALID_AMOUNT (err u106))
(define-constant ERR_PROPOSAL_NOT_APPROVED (err u107))
(define-constant ERR_PHASE_NOT_COMPLETE (err u108))
(define-constant ERR_INVALID_PROPOSAL (err u109))
(define-constant ERR_WITHDRAWAL_FAILED (err u110))

;; Proposal phases
(define-constant PHASE_DRAFT u0)
(define-constant PHASE_COMMUNITY_REVIEW u1)
(define-constant PHASE_COUNCIL_VOTE u2)
(define-constant PHASE_APPROVED u3)
(define-constant PHASE_IN_PROGRESS u4)
(define-constant PHASE_COMPLETED u5)
(define-constant PHASE_REJECTED u6)

;; Voting thresholds (in basis points, 10000 = 100%)
(define-constant COMMUNITY_APPROVAL_THRESHOLD u5000)  ;; 50% for community
(define-constant COUNCIL_APPROVAL_THRESHOLD u6000)    ;; 60% for council

;; data vars
(define-data-var proposal-counter uint u0)
(define-data-var total-escrow-balance uint u0)
(define-data-var council-member-count uint u0)

;; data maps

;; Proposal storage
(define-map proposals
    { proposal-id: uint }
    {
        title: (string-ascii 100),
        description: (string-ascii 500),
        proposer: principal,
        budget: uint,
        current-phase: uint,
        community-votes-for: uint,
        community-votes-against: uint,
        council-votes-for: uint,
        council-votes-against: uint,
        escrow-funded: uint,
        created-at: uint,
        voting-ends-at: uint,
        contractor: (optional principal)
    }
)

;; Track who has voted on which proposal
(define-map voter-records
    { proposal-id: uint, voter: principal }
    { voted: bool, vote-type: bool }
)

;; Council members
(define-map council-members
    { member: principal }
    { is-active: bool, added-at: uint }
)

;; Registered voters (community members)
(define-map registered-voters
    { voter: principal }
    { is-registered: bool, registered-at: uint }
)

;; Escrow balances per proposal
(define-map proposal-escrow
    { proposal-id: uint }
    { balance: uint, released: uint }
)

;; Phase milestone tracking
(define-map phase-milestones
    { proposal-id: uint, phase: uint }
    { completed: bool, completed-at: uint, approved-by: (optional principal) }
)

;; public functions

;; Register as a voter
(define-public (register-voter)
    (begin
        (map-set registered-voters
            { voter: tx-sender }
            { is-registered: true, registered-at: stacks-block-height }
        )
        (ok true)
    )
)

;; Add council member (owner only)
(define-public (add-council-member (member principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set council-members
            { member: member }
            { is-active: true, added-at: stacks-block-height }
        )
        (var-set council-member-count (+ (var-get council-member-count) u1))
        (ok true)
    )
)

;; Remove council member (owner only)
(define-public (remove-council-member (member principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (map-set council-members
            { member: member }
            { is-active: false, added-at: stacks-block-height }
        )
        (var-set council-member-count (- (var-get council-member-count) u1))
        (ok true)
    )
)

;; Create a new proposal
(define-public (create-proposal
    (title (string-ascii 100))
    (description (string-ascii 500))
    (budget uint)
    (voting-duration uint))
    (let
        (
            (proposal-id (+ (var-get proposal-counter) u1))
            (voting-end (+ stacks-block-height voting-duration))
        )
        (asserts! (> budget u0) ERR_INVALID_AMOUNT)
        (asserts! (> voting-duration u0) ERR_INVALID_PROPOSAL)

        (map-set proposals
            { proposal-id: proposal-id }
            {
                title: title,
                description: description,
                proposer: tx-sender,
                budget: budget,
                current-phase: PHASE_DRAFT,
                community-votes-for: u0,
                community-votes-against: u0,
                council-votes-for: u0,
                council-votes-against: u0,
                escrow-funded: u0,
                created-at: stacks-block-height,
                voting-ends-at: voting-end,
                contractor: none
            }
        )

        (map-set proposal-escrow
            { proposal-id: proposal-id }
            { balance: u0, released: u0 }
        )

        (var-set proposal-counter proposal-id)
        (ok proposal-id)
    )
)

;; Submit proposal for community review
(define-public (submit-for-review (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        )
        (asserts! (is-eq (get proposer proposal) tx-sender) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_DRAFT) ERR_INVALID_PHASE)

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { current-phase: PHASE_COMMUNITY_REVIEW })
        )
        (ok true)
    )
)

;; Community vote on proposal
(define-public (community-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (voter-record (map-get? voter-records { proposal-id: proposal-id, voter: tx-sender }))
            (is-registered (default-to { is-registered: false, registered-at: u0 }
                (map-get? registered-voters { voter: tx-sender })))
        )
        (asserts! (get is-registered is-registered) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_COMMUNITY_REVIEW) ERR_INVALID_PHASE)
        (asserts! (<= stacks-block-height (get voting-ends-at proposal)) ERR_VOTING_CLOSED)
        (asserts! (is-none voter-record) ERR_ALREADY_VOTED)

        (map-set voter-records
            { proposal-id: proposal-id, voter: tx-sender }
            { voted: true, vote-type: vote-for }
        )

        (if vote-for
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { community-votes-for: (+ (get community-votes-for proposal) u1) })
            )
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { community-votes-against: (+ (get community-votes-against proposal) u1) })
            )
        )
        (ok true)
    )
)

;; Advance to council vote after community approval
(define-public (advance-to-council-vote (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (total-votes (+ (get community-votes-for proposal) (get community-votes-against proposal)))
            (approval-rate (if (> total-votes u0)
                (/ (* (get community-votes-for proposal) u10000) total-votes)
                u0))
        )
        (asserts! (is-eq (get current-phase proposal) PHASE_COMMUNITY_REVIEW) ERR_INVALID_PHASE)
        (asserts! (> stacks-block-height (get voting-ends-at proposal)) ERR_VOTING_CLOSED)
        (asserts! (>= approval-rate COMMUNITY_APPROVAL_THRESHOLD) ERR_PHASE_NOT_COMPLETE)

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                current-phase: PHASE_COUNCIL_VOTE,
                voting-ends-at: (+ stacks-block-height u1440)  ;; ~10 days for council
            })
        )

        (map-set phase-milestones
            { proposal-id: proposal-id, phase: PHASE_COMMUNITY_REVIEW }
            { completed: true, completed-at: stacks-block-height, approved-by: (some tx-sender) }
        )
        (ok true)
    )
)

;; Council member vote
(define-public (council-vote (proposal-id uint) (vote-for bool))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (council-member (default-to { is-active: false, added-at: u0 }
                (map-get? council-members { member: tx-sender })))
            (voter-record (map-get? voter-records { proposal-id: proposal-id, voter: tx-sender }))
        )
        (asserts! (get is-active council-member) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_COUNCIL_VOTE) ERR_INVALID_PHASE)
        (asserts! (<= stacks-block-height (get voting-ends-at proposal)) ERR_VOTING_CLOSED)
        (asserts! (is-none voter-record) ERR_ALREADY_VOTED)

        (map-set voter-records
            { proposal-id: proposal-id, voter: tx-sender }
            { voted: true, vote-type: vote-for }
        )

        (if vote-for
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { council-votes-for: (+ (get council-votes-for proposal) u1) })
            )
            (map-set proposals
                { proposal-id: proposal-id }
                (merge proposal { council-votes-against: (+ (get council-votes-against proposal) u1) })
            )
        )
        (ok true)
    )
)

;; Finalize council vote and approve/reject proposal
(define-public (finalize-council-vote (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (total-votes (+ (get council-votes-for proposal) (get council-votes-against proposal)))
            (approval-rate (if (> total-votes u0)
                (/ (* (get council-votes-for proposal) u10000) total-votes)
                u0))
        )
        (asserts! (is-eq (get current-phase proposal) PHASE_COUNCIL_VOTE) ERR_INVALID_PHASE)
        (asserts! (> stacks-block-height (get voting-ends-at proposal)) ERR_VOTING_CLOSED)

        (if (>= approval-rate COUNCIL_APPROVAL_THRESHOLD)
            (begin
                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal { current-phase: PHASE_APPROVED })
                )
                (map-set phase-milestones
                    { proposal-id: proposal-id, phase: PHASE_COUNCIL_VOTE }
                    { completed: true, completed-at: stacks-block-height, approved-by: (some tx-sender) }
                )
                (ok true)
            )
            (begin
                (map-set proposals
                    { proposal-id: proposal-id }
                    (merge proposal { current-phase: PHASE_REJECTED })
                )
                (ok false)
            )
        )
    )
)

;; Fund proposal escrow
(define-public (fund-escrow (proposal-id uint) (amount uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (escrow (default-to { balance: u0, released: u0 }
                (map-get? proposal-escrow { proposal-id: proposal-id })))
        )
        (asserts! (>= (get current-phase proposal) PHASE_APPROVED) ERR_PROPOSAL_NOT_APPROVED)
        (asserts! (> amount u0) ERR_INVALID_AMOUNT)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        (map-set proposal-escrow
            { proposal-id: proposal-id }
            { balance: (+ (get balance escrow) amount), released: (get released escrow) }
        )

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { escrow-funded: (+ (get escrow-funded proposal) amount) })
        )

        (var-set total-escrow-balance (+ (var-get total-escrow-balance) amount))
        (ok true)
    )
)

;; Assign contractor to approved proposal
(define-public (assign-contractor (proposal-id uint) (contractor principal))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_APPROVED) ERR_INVALID_PHASE)

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal {
                contractor: (some contractor),
                current-phase: PHASE_IN_PROGRESS
            })
        )
        (ok true)
    )
)

;; Release escrow funds (owner only, for approved milestones)
(define-public (release-funds (proposal-id uint) (amount uint) (recipient principal))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
            (escrow (unwrap! (map-get? proposal-escrow { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_IN_PROGRESS) ERR_INVALID_PHASE)
        (asserts! (<= amount (get balance escrow)) ERR_INSUFFICIENT_FUNDS)

        ;; Transfer from contract to recipient
        (try! (as-contract (stx-transfer? amount tx-sender recipient)))

        (map-set proposal-escrow
            { proposal-id: proposal-id }
            {
                balance: (- (get balance escrow) amount),
                released: (+ (get released escrow) amount)
            }
        )

        (var-set total-escrow-balance (- (var-get total-escrow-balance) amount))
        (ok true)
    )
)

;; Mark proposal as completed
(define-public (complete-proposal (proposal-id uint))
    (let
        (
            (proposal (unwrap! (map-get? proposals { proposal-id: proposal-id }) ERR_PROPOSAL_NOT_FOUND))
        )
        (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
        (asserts! (is-eq (get current-phase proposal) PHASE_IN_PROGRESS) ERR_INVALID_PHASE)

        (map-set proposals
            { proposal-id: proposal-id }
            (merge proposal { current-phase: PHASE_COMPLETED })
        )

        (map-set phase-milestones
            { proposal-id: proposal-id, phase: PHASE_IN_PROGRESS }
            { completed: true, completed-at: stacks-block-height, approved-by: (some tx-sender) }
        )
        (ok true)
    )
)

;; read only functions

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
    (map-get? proposals { proposal-id: proposal-id })
)

;; Get proposal count
(define-read-only (get-proposal-count)
    (var-get proposal-counter)
)

;; Get escrow balance for a proposal
(define-read-only (get-escrow-balance (proposal-id uint))
    (map-get? proposal-escrow { proposal-id: proposal-id })
)

;; Check if address is council member
(define-read-only (is-council-member (address principal))
    (default-to false
        (get is-active (map-get? council-members { member: address }))
    )
)

;; Check if address is registered voter
(define-read-only (is-registered-voter (address principal))
    (default-to false
        (get is-registered (map-get? registered-voters { voter: address }))
    )
)

;; Get voter record for a proposal
(define-read-only (get-voter-record (proposal-id uint) (voter principal))
    (map-get? voter-records { proposal-id: proposal-id, voter: voter })
)

;; Get total escrow balance
(define-read-only (get-total-escrow-balance)
    (var-get total-escrow-balance)
)

;; Get council member count
(define-read-only (get-council-member-count)
    (var-get council-member-count)
)

;; Get phase milestone
(define-read-only (get-phase-milestone (proposal-id uint) (phase uint))
    (map-get? phase-milestones { proposal-id: proposal-id, phase: phase })
)

;; Calculate community approval rate (in basis points)
(define-read-only (get-community-approval-rate (proposal-id uint))
    (let
        (
            (proposal (map-get? proposals { proposal-id: proposal-id }))
        )
        (match proposal
            prop
            (let
                (
                    (total-votes (+ (get community-votes-for prop) (get community-votes-against prop)))
                )
                (if (> total-votes u0)
                    (some (/ (* (get community-votes-for prop) u10000) total-votes))
                    (some u0)
                )
            )
            none
        )
    )
)

;; Calculate council approval rate (in basis points)
(define-read-only (get-council-approval-rate (proposal-id uint))
    (let
        (
            (proposal (map-get? proposals { proposal-id: proposal-id }))
        )
        (match proposal
            prop
            (let
                (
                    (total-votes (+ (get council-votes-for prop) (get council-votes-against prop)))
                )
                (if (> total-votes u0)
                    (some (/ (* (get council-votes-for prop) u10000) total-votes))
                    (some u0)
                )
            )
            none
        )
    )
)

;; private functions
;;
