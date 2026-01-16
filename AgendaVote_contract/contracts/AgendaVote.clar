;; title: AgendaVote
;; version: 1.0.0
;; summary: Collaborative conference agenda voting platform
;; description: Enables workshop prioritization and session scheduling through
;;              multi-round voting and escrow-based program commitment

;; =========================================
;; CONSTANTS
;; =========================================

;; Contract owner
(define-constant CONTRACT_OWNER tx-sender)

;; Error codes
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_CONFERENCE_NOT_FOUND (err u101))
(define-constant ERR_SESSION_NOT_FOUND (err u102))
(define-constant ERR_VOTING_NOT_ACTIVE (err u103))
(define-constant ERR_ALREADY_VOTED (err u104))
(define-constant ERR_INSUFFICIENT_ESCROW (err u105))
(define-constant ERR_INVALID_ROUND (err u106))
(define-constant ERR_CONFERENCE_EXISTS (err u107))
(define-constant ERR_SESSION_EXISTS (err u108))
(define-constant ERR_ESCROW_LOCKED (err u109))
(define-constant ERR_INVALID_AMOUNT (err u110))
(define-constant ERR_VOTING_CLOSED (err u111))
(define-constant ERR_ROUND_NOT_COMPLETE (err u112))
(define-constant ERR_MAX_SESSIONS_REACHED (err u113))
(define-constant ERR_ALREADY_COMMITTED (err u114))
(define-constant ERR_NOT_COMMITTED (err u115))
(define-constant ERR_TRANSFER_FAILED (err u116))

;; Conference status
(define-constant STATUS_DRAFT u0)
(define-constant STATUS_VOTING u1)
(define-constant STATUS_FINALIZED u2)
(define-constant STATUS_COMPLETED u3)

;; Maximum values
(define-constant MAX_SESSIONS_PER_CONFERENCE u50)
(define-constant MAX_VOTING_ROUNDS u5)

;; =========================================
;; DATA VARIABLES
;; =========================================

;; Global counters
(define-data-var conference-counter uint u0)
(define-data-var session-counter uint u0)

;; =========================================
;; DATA MAPS
;; =========================================

;; Conference data
(define-map conferences
    { conference-id: uint }
    {
        organizer: principal,
        name: (string-ascii 100),
        description: (string-ascii 500),
        status: uint,
        current-round: uint,
        max-rounds: uint,
        escrow-amount: uint,
        total-escrow: uint,
        session-count: uint,
        created-at: uint,
        voting-end-block: uint
    }
)

;; Session/Workshop data
(define-map sessions
    { session-id: uint }
    {
        conference-id: uint,
        proposer: principal,
        title: (string-ascii 100),
        description: (string-ascii 500),
        session-type: (string-ascii 20),
        duration-minutes: uint,
        votes: uint,
        is-scheduled: bool,
        time-slot: uint
    }
)

;; Track sessions by conference
(define-map conference-sessions
    { conference-id: uint, index: uint }
    { session-id: uint }
)

;; Voting records - tracks votes per round
(define-map votes
    { session-id: uint, voter: principal, round: uint }
    { vote-weight: uint, voted-at: uint }
)

;; Session votes per round
(define-map session-round-votes
    { session-id: uint, round: uint }
    { total-votes: uint }
)

;; Escrow deposits for program commitment
(define-map escrow-deposits
    { conference-id: uint, participant: principal }
    {
        amount: uint,
        deposited-at: uint,
        is-committed: bool,
        committed-sessions: (list 10 uint)
    }
)

;; Participant commitments to specific sessions
(define-map session-commitments
    { session-id: uint, participant: principal }
    { committed: bool, commitment-block: uint }
)

;; Track commitment count per session
(define-map session-commitment-counts
    { session-id: uint }
    { count: uint }
)

;; =========================================
;; PUBLIC FUNCTIONS - Conference Management
;; =========================================

;; Create a new conference
(define-public (create-conference
    (name (string-ascii 100))
    (description (string-ascii 500))
    (escrow-amount uint)
    (max-rounds uint)
    (voting-duration uint))
    (let
        (
            (new-id (+ (var-get conference-counter) u1))
            (voting-end (+ burn-block-height voting-duration))
        )
        ;; Validate max rounds
        (asserts! (<= max-rounds MAX_VOTING_ROUNDS) ERR_INVALID_ROUND)

        ;; Create conference
        (map-set conferences
            { conference-id: new-id }
            {
                organizer: tx-sender,
                name: name,
                description: description,
                status: STATUS_DRAFT,
                current-round: u1,
                max-rounds: max-rounds,
                escrow-amount: escrow-amount,
                total-escrow: u0,
                session-count: u0,
                created-at: burn-block-height,
                voting-end-block: voting-end
            }
        )

        ;; Update counter
        (var-set conference-counter new-id)
        (ok new-id)
    )
)

;; Start voting for a conference
(define-public (start-voting (conference-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
        )
        ;; Only organizer can start voting
        (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
        ;; Must be in draft status
        (asserts! (is-eq (get status conference) STATUS_DRAFT) ERR_VOTING_NOT_ACTIVE)

        ;; Update status to voting
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { status: STATUS_VOTING })
        )
        (ok true)
    )
)

;; Advance to next voting round
(define-public (advance-voting-round (conference-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
            (current-round (get current-round conference))
            (max-rounds (get max-rounds conference))
        )
        ;; Only organizer can advance rounds
        (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
        ;; Must be in voting status
        (asserts! (is-eq (get status conference) STATUS_VOTING) ERR_VOTING_NOT_ACTIVE)
        ;; Check if more rounds available
        (asserts! (< current-round max-rounds) ERR_INVALID_ROUND)

        ;; Advance round
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { current-round: (+ current-round u1) })
        )
        (ok (+ current-round u1))
    )
)

;; Finalize conference agenda
(define-public (finalize-conference (conference-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
        )
        ;; Only organizer can finalize
        (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
        ;; Must be in voting status
        (asserts! (is-eq (get status conference) STATUS_VOTING) ERR_VOTING_NOT_ACTIVE)

        ;; Update status to finalized
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { status: STATUS_FINALIZED })
        )
        (ok true)
    )
)

;; =========================================
;; PUBLIC FUNCTIONS - Session Management
;; =========================================

;; Propose a new session/workshop
(define-public (propose-session
    (conference-id uint)
    (title (string-ascii 100))
    (description (string-ascii 500))
    (session-type (string-ascii 20))
    (duration-minutes uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
            (new-session-id (+ (var-get session-counter) u1))
            (current-session-count (get session-count conference))
        )
        ;; Check session limit
        (asserts! (< current-session-count MAX_SESSIONS_PER_CONFERENCE) ERR_MAX_SESSIONS_REACHED)
        ;; Conference must be in draft or voting status
        (asserts! (or (is-eq (get status conference) STATUS_DRAFT)
                      (is-eq (get status conference) STATUS_VOTING)) ERR_VOTING_CLOSED)

        ;; Create session
        (map-set sessions
            { session-id: new-session-id }
            {
                conference-id: conference-id,
                proposer: tx-sender,
                title: title,
                description: description,
                session-type: session-type,
                duration-minutes: duration-minutes,
                votes: u0,
                is-scheduled: false,
                time-slot: u0
            }
        )

        ;; Track session in conference
        (map-set conference-sessions
            { conference-id: conference-id, index: current-session-count }
            { session-id: new-session-id }
        )

        ;; Update counters
        (var-set session-counter new-session-id)
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { session-count: (+ current-session-count u1) })
        )

        (ok new-session-id)
    )
)

;; Schedule a session (organizer only)
(define-public (schedule-session (session-id uint) (time-slot uint))
    (let
        (
            (session (unwrap! (map-get? sessions { session-id: session-id }) ERR_SESSION_NOT_FOUND))
            (conference (unwrap! (map-get? conferences { conference-id: (get conference-id session) }) ERR_CONFERENCE_NOT_FOUND))
        )
        ;; Only organizer can schedule
        (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
        ;; Conference must be finalized
        (asserts! (is-eq (get status conference) STATUS_FINALIZED) ERR_VOTING_NOT_ACTIVE)

        ;; Update session
        (map-set sessions
            { session-id: session-id }
            (merge session {
                is-scheduled: true,
                time-slot: time-slot
            })
        )
        (ok true)
    )
)

;; =========================================
;; PUBLIC FUNCTIONS - Voting
;; =========================================

;; Cast vote for a session
(define-public (vote-for-session (session-id uint) (vote-weight uint))
    (let
        (
            (session (unwrap! (map-get? sessions { session-id: session-id }) ERR_SESSION_NOT_FOUND))
            (conference (unwrap! (map-get? conferences { conference-id: (get conference-id session) }) ERR_CONFERENCE_NOT_FOUND))
            (current-round (get current-round conference))
            (existing-vote (map-get? votes { session-id: session-id, voter: tx-sender, round: current-round }))
            (current-round-votes (default-to { total-votes: u0 }
                (map-get? session-round-votes { session-id: session-id, round: current-round })))
        )
        ;; Voting must be active
        (asserts! (is-eq (get status conference) STATUS_VOTING) ERR_VOTING_NOT_ACTIVE)
        ;; Check voting deadline
        (asserts! (< burn-block-height (get voting-end-block conference)) ERR_VOTING_CLOSED)
        ;; Can't vote twice in same round
        (asserts! (is-none existing-vote) ERR_ALREADY_VOTED)
        ;; Vote weight must be positive
        (asserts! (> vote-weight u0) ERR_INVALID_AMOUNT)

        ;; Record vote
        (map-set votes
            { session-id: session-id, voter: tx-sender, round: current-round }
            { vote-weight: vote-weight, voted-at: burn-block-height }
        )

        ;; Update session round votes
        (map-set session-round-votes
            { session-id: session-id, round: current-round }
            { total-votes: (+ (get total-votes current-round-votes) vote-weight) }
        )

        ;; Update total session votes
        (map-set sessions
            { session-id: session-id }
            (merge session { votes: (+ (get votes session) vote-weight) })
        )

        (ok true)
    )
)

;; =========================================
;; PUBLIC FUNCTIONS - Escrow & Commitment
;; =========================================

;; Deposit escrow for conference commitment
(define-public (deposit-escrow (conference-id uint) (amount uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
            (existing-deposit (default-to
                { amount: u0, deposited-at: u0, is-committed: false, committed-sessions: (list) }
                (map-get? escrow-deposits { conference-id: conference-id, participant: tx-sender })))
            (min-escrow (get escrow-amount conference))
        )
        ;; Validate amount
        (asserts! (>= amount min-escrow) ERR_INSUFFICIENT_ESCROW)

        ;; Transfer STX to contract
        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

        ;; Update escrow record
        (map-set escrow-deposits
            { conference-id: conference-id, participant: tx-sender }
            {
                amount: (+ (get amount existing-deposit) amount),
                deposited-at: burn-block-height,
                is-committed: (get is-committed existing-deposit),
                committed-sessions: (get committed-sessions existing-deposit)
            }
        )

        ;; Update conference total escrow
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { total-escrow: (+ (get total-escrow conference) amount) })
        )

        (ok true)
    )
)

;; Commit to attending a session
(define-public (commit-to-session (conference-id uint) (session-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
            (session (unwrap! (map-get? sessions { session-id: session-id }) ERR_SESSION_NOT_FOUND))
            (deposit (unwrap! (map-get? escrow-deposits { conference-id: conference-id, participant: tx-sender }) ERR_INSUFFICIENT_ESCROW))
            (existing-commitment (map-get? session-commitments { session-id: session-id, participant: tx-sender }))
            (commitment-count (default-to { count: u0 } (map-get? session-commitment-counts { session-id: session-id })))
        )
        ;; Session must belong to conference
        (asserts! (is-eq (get conference-id session) conference-id) ERR_SESSION_NOT_FOUND)
        ;; Must have escrow deposit
        (asserts! (> (get amount deposit) u0) ERR_INSUFFICIENT_ESCROW)
        ;; Can't already be committed
        (asserts! (is-none existing-commitment) ERR_ALREADY_COMMITTED)
        ;; Conference must be finalized
        (asserts! (is-eq (get status conference) STATUS_FINALIZED) ERR_VOTING_NOT_ACTIVE)

        ;; Record commitment
        (map-set session-commitments
            { session-id: session-id, participant: tx-sender }
            { committed: true, commitment-block: burn-block-height }
        )

        ;; Update commitment count
        (map-set session-commitment-counts
            { session-id: session-id }
            { count: (+ (get count commitment-count) u1) }
        )

        ;; Mark deposit as committed
        (map-set escrow-deposits
            { conference-id: conference-id, participant: tx-sender }
            (merge deposit { is-committed: true })
        )

        (ok true)
    )
)

;; Withdraw escrow (only if not committed or conference completed)
(define-public (withdraw-escrow (conference-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
            (deposit (unwrap! (map-get? escrow-deposits { conference-id: conference-id, participant: tx-sender }) ERR_INSUFFICIENT_ESCROW))
            (amount (get amount deposit))
        )
        ;; Must have balance
        (asserts! (> amount u0) ERR_INSUFFICIENT_ESCROW)
        ;; Can only withdraw if not committed OR conference is completed
        (asserts! (or (not (get is-committed deposit))
                      (is-eq (get status conference) STATUS_COMPLETED)) ERR_ESCROW_LOCKED)

        ;; Transfer STX back to participant
        (try! (as-contract (stx-transfer? amount tx-sender tx-sender)))

        ;; Clear deposit record
        (map-set escrow-deposits
            { conference-id: conference-id, participant: tx-sender }
            {
                amount: u0,
                deposited-at: u0,
                is-committed: false,
                committed-sessions: (list)
            }
        )

        ;; Update conference total escrow
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { total-escrow: (- (get total-escrow conference) amount) })
        )

        (ok amount)
    )
)

;; Mark conference as completed (organizer only)
(define-public (complete-conference (conference-id uint))
    (let
        (
            (conference (unwrap! (map-get? conferences { conference-id: conference-id }) ERR_CONFERENCE_NOT_FOUND))
        )
        ;; Only organizer can complete
        (asserts! (is-eq tx-sender (get organizer conference)) ERR_NOT_AUTHORIZED)
        ;; Must be finalized
        (asserts! (is-eq (get status conference) STATUS_FINALIZED) ERR_VOTING_NOT_ACTIVE)

        ;; Update status
        (map-set conferences
            { conference-id: conference-id }
            (merge conference { status: STATUS_COMPLETED })
        )
        (ok true)
    )
)

;; =========================================
;; READ-ONLY FUNCTIONS
;; =========================================

;; Get conference details
(define-read-only (get-conference (conference-id uint))
    (map-get? conferences { conference-id: conference-id })
)

;; Get session details
(define-read-only (get-session (session-id uint))
    (map-get? sessions { session-id: session-id })
)

;; Get vote for a session by voter in a specific round
(define-read-only (get-vote (session-id uint) (voter principal) (round uint))
    (map-get? votes { session-id: session-id, voter: voter, round: round })
)

;; Get total votes for a session in a specific round
(define-read-only (get-session-round-votes (session-id uint) (round uint))
    (default-to { total-votes: u0 }
        (map-get? session-round-votes { session-id: session-id, round: round }))
)

;; Get escrow deposit for a participant
(define-read-only (get-escrow-deposit (conference-id uint) (participant principal))
    (map-get? escrow-deposits { conference-id: conference-id, participant: participant })
)

;; Get session commitment status
(define-read-only (get-session-commitment (session-id uint) (participant principal))
    (map-get? session-commitments { session-id: session-id, participant: participant })
)

;; Get session commitment count
(define-read-only (get-session-commitment-count (session-id uint))
    (default-to { count: u0 }
        (map-get? session-commitment-counts { session-id: session-id }))
)

;; Get session by conference index
(define-read-only (get-conference-session (conference-id uint) (index uint))
    (map-get? conference-sessions { conference-id: conference-id, index: index })
)

;; Get total conferences count
(define-read-only (get-conference-count)
    (var-get conference-counter)
)

;; Get total sessions count
(define-read-only (get-session-count)
    (var-get session-counter)
)

;; Check if voting is active for a conference
(define-read-only (is-voting-active (conference-id uint))
    (match (map-get? conferences { conference-id: conference-id })
        conference (and
            (is-eq (get status conference) STATUS_VOTING)
            (< burn-block-height (get voting-end-block conference)))
        false
    )
)

;; Get conference status
(define-read-only (get-conference-status (conference-id uint))
    (match (map-get? conferences { conference-id: conference-id })
        conference (some (get status conference))
        none
    )
)
