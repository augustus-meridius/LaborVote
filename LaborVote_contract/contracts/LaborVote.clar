;; title: LaborVote
;; version: 1.0.0
;; summary: Transparent voting contract for union officer elections and collective bargaining approvals
;; description: A decentralized voting system with member-weighted voting and oracle-based tabulation

;; traits
;;

;; token definitions
;;

;; =============================================
;; CONSTANTS
;; =============================================

;; Contract owner (deployer)
(define-constant CONTRACT-OWNER tx-sender)

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-ELECTION-NOT-FOUND (err u103))
(define-constant ERR-ELECTION-NOT-ACTIVE (err u104))
(define-constant ERR-ALREADY-VOTED (err u105))
(define-constant ERR-INVALID-CANDIDATE (err u106))
(define-constant ERR-ELECTION-ENDED (err u107))
(define-constant ERR-ELECTION-NOT-ENDED (err u108))
(define-constant ERR-ALREADY-TABULATED (err u109))
(define-constant ERR-NOT-ORACLE (err u110))
(define-constant ERR-INVALID-WEIGHT (err u111))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u112))
(define-constant ERR-PROPOSAL-NOT-ACTIVE (err u113))
(define-constant ERR-INVALID-ELECTION-TYPE (err u114))
(define-constant ERR-QUORUM-NOT-MET (err u115))
(define-constant ERR-ZERO-WEIGHT (err u116))

;; Election types
(define-constant ELECTION-TYPE-OFFICER u1)
(define-constant ELECTION-TYPE-BARGAINING u2)

;; Election status
(define-constant STATUS-PENDING u0)
(define-constant STATUS-ACTIVE u1)
(define-constant STATUS-ENDED u2)
(define-constant STATUS-TABULATED u3)

;; =============================================
;; DATA VARIABLES
;; =============================================

;; Counter for election IDs
(define-data-var election-id-nonce uint u0)

;; Counter for proposal IDs
(define-data-var proposal-id-nonce uint u0)

;; Total union members
(define-data-var total-members uint u0)

;; Total voting weight across all members
(define-data-var total-voting-weight uint u0)

;; Minimum quorum percentage (in basis points, 5000 = 50%)
(define-data-var quorum-threshold uint u5000)

;; =============================================
;; DATA MAPS
;; =============================================

;; Union members registry with voting weight (based on seniority, role, etc.)
(define-map members
  principal
  {
    weight: uint,
    joined-at: uint,
    active: bool
  }
)

;; Authorized tabulation oracles
(define-map oracles principal bool)

;; Elections for officer positions
(define-map elections
  uint
  {
    title: (string-ascii 100),
    election-type: uint,
    position: (string-ascii 50),
    start-block: uint,
    end-block: uint,
    status: uint,
    total-votes: uint,
    total-weight-voted: uint,
    winner: (optional principal),
    candidate-count: uint,
    created-by: principal
  }
)

;; Candidates for each election
(define-map election-candidates
  { election-id: uint, candidate-index: uint }
  {
    candidate: principal,
    votes: uint,
    weight-received: uint
  }
)

;; Track if a member voted in an election
(define-map member-votes
  { election-id: uint, voter: principal }
  {
    voted: bool,
    candidate-index: uint,
    weight: uint
  }
)

;; Collective bargaining proposals
(define-map proposals
  uint
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    start-block: uint,
    end-block: uint,
    status: uint,
    votes-for: uint,
    votes-against: uint,
    weight-for: uint,
    weight-against: uint,
    approved: (optional bool),
    created-by: principal
  }
)

;; Track member votes on proposals
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    voted: bool,
    vote-for: bool,
    weight: uint
  }
)

;; Oracle vote submissions for decentralized tabulation
(define-map oracle-tabulations
  { election-id: uint, oracle: principal }
  {
    submitted: bool,
    winner-index: uint
  }
)

;; =============================================
;; AUTHORIZATION FUNCTIONS
;; =============================================

;; Check if caller is contract owner
(define-private (is-contract-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is authorized oracle
(define-private (is-oracle (caller principal))
  (default-to false (map-get? oracles caller))
)

;; Check if caller is active member
(define-private (is-active-member (caller principal))
  (match (map-get? members caller)
    member (get active member)
    false
  )
)

;; =============================================
;; ADMIN FUNCTIONS
;; =============================================

;; Add a new oracle for tabulation
(define-public (add-oracle (oracle-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set oracles oracle-address true))
  )
)

;; Remove an oracle
(define-public (remove-oracle (oracle-address principal))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (ok (map-set oracles oracle-address false))
  )
)

;; Update quorum threshold
(define-public (set-quorum-threshold (new-threshold uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= new-threshold u10000) ERR-INVALID-WEIGHT)
    (ok (var-set quorum-threshold new-threshold))
  )
)

;; =============================================
;; MEMBER MANAGEMENT FUNCTIONS
;; =============================================

;; Register a new union member (admin only)
(define-public (register-member (member-address principal) (weight uint))
  (begin
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (is-none (map-get? members member-address)) ERR-ALREADY-MEMBER)
    (asserts! (> weight u0) ERR-ZERO-WEIGHT)
    (map-set members member-address {
      weight: weight,
      joined-at: stacks-block-height,
      active: true
    })
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-voting-weight (+ (var-get total-voting-weight) weight))
    (ok true)
  )
)

;; Update member voting weight (admin only)
(define-public (update-member-weight (member-address principal) (new-weight uint))
  (let (
    (member (unwrap! (map-get? members member-address) ERR-NOT-MEMBER))
    (old-weight (get weight member))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> new-weight u0) ERR-ZERO-WEIGHT)
    (map-set members member-address (merge member { weight: new-weight }))
    (var-set total-voting-weight (+ (- (var-get total-voting-weight) old-weight) new-weight))
    (ok true)
  )
)

;; Deactivate a member (admin only)
(define-public (deactivate-member (member-address principal))
  (let (
    (member (unwrap! (map-get? members member-address) ERR-NOT-MEMBER))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (get active member) ERR-NOT-MEMBER)
    (map-set members member-address (merge member { active: false }))
    (var-set total-members (- (var-get total-members) u1))
    (var-set total-voting-weight (- (var-get total-voting-weight) (get weight member)))
    (ok true)
  )
)

;; Reactivate a member (admin only)
(define-public (reactivate-member (member-address principal))
  (let (
    (member (unwrap! (map-get? members member-address) ERR-NOT-MEMBER))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (not (get active member)) ERR-ALREADY-MEMBER)
    (map-set members member-address (merge member { active: true }))
    (var-set total-members (+ (var-get total-members) u1))
    (var-set total-voting-weight (+ (var-get total-voting-weight) (get weight member)))
    (ok true)
  )
)

;; =============================================
;; ELECTION MANAGEMENT FUNCTIONS
;; =============================================

;; Private helper to register a single candidate using fold
(define-private (register-candidate-fold
  (candidate principal)
  (state { election-id: uint, index: uint })
)
  (begin
    (map-set election-candidates
      { election-id: (get election-id state), candidate-index: (get index state) }
      { candidate: candidate, votes: u0, weight-received: u0 }
    )
    { election-id: (get election-id state), index: (+ (get index state) u1) }
  )
)

;; Create a new officer election
(define-public (create-election
  (title (string-ascii 100))
  (position (string-ascii 50))
  (duration-blocks uint)
  (candidates (list 10 principal))
)
  (let (
    (election-id (+ (var-get election-id-nonce) u1))
    (start-block stacks-block-height)
    (end-block (+ stacks-block-height duration-blocks))
    (candidate-count (len candidates))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)
    (asserts! (> candidate-count u0) ERR-INVALID-CANDIDATE)

    ;; Create the election
    (map-set elections election-id {
      title: title,
      election-type: ELECTION-TYPE-OFFICER,
      position: position,
      start-block: start-block,
      end-block: end-block,
      status: STATUS-ACTIVE,
      total-votes: u0,
      total-weight-voted: u0,
      winner: none,
      candidate-count: candidate-count,
      created-by: tx-sender
    })

    ;; Register candidates using fold
    (fold register-candidate-fold candidates { election-id: election-id, index: u0 })

    (var-set election-id-nonce election-id)
    (ok election-id)
  )
)

;; Vote in an election
(define-public (vote-election (election-id uint) (candidate-index uint))
  (let (
    (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
    (member (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
    (candidate-data (unwrap! (map-get? election-candidates { election-id: election-id, candidate-index: candidate-index }) ERR-INVALID-CANDIDATE))
    (voter-weight (get weight member))
  )
    ;; Validations
    (asserts! (get active member) ERR-NOT-MEMBER)
    (asserts! (is-eq (get status election) STATUS-ACTIVE) ERR-ELECTION-NOT-ACTIVE)
    (asserts! (<= stacks-block-height (get end-block election)) ERR-ELECTION-ENDED)
    (asserts! (is-none (map-get? member-votes { election-id: election-id, voter: tx-sender })) ERR-ALREADY-VOTED)

    ;; Record the vote
    (map-set member-votes
      { election-id: election-id, voter: tx-sender }
      { voted: true, candidate-index: candidate-index, weight: voter-weight }
    )

    ;; Update candidate vote count
    (map-set election-candidates
      { election-id: election-id, candidate-index: candidate-index }
      (merge candidate-data {
        votes: (+ (get votes candidate-data) u1),
        weight-received: (+ (get weight-received candidate-data) voter-weight)
      })
    )

    ;; Update election totals
    (map-set elections election-id
      (merge election {
        total-votes: (+ (get total-votes election) u1),
        total-weight-voted: (+ (get total-weight-voted election) voter-weight)
      })
    )

    (ok true)
  )
)

;; End an election (anyone can call after end-block)
(define-public (end-election (election-id uint))
  (let (
    (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
  )
    (asserts! (is-eq (get status election) STATUS-ACTIVE) ERR-ELECTION-NOT-ACTIVE)
    (asserts! (> stacks-block-height (get end-block election)) ERR-ELECTION-NOT-ENDED)

    (map-set elections election-id (merge election { status: STATUS-ENDED }))
    (ok true)
  )
)

;; Oracle tabulation - submit winner determination
(define-public (submit-tabulation (election-id uint) (winner-index uint))
  (let (
    (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
    (candidate-data (unwrap! (map-get? election-candidates { election-id: election-id, candidate-index: winner-index }) ERR-INVALID-CANDIDATE))
  )
    (asserts! (is-oracle tx-sender) ERR-NOT-ORACLE)
    (asserts! (is-eq (get status election) STATUS-ENDED) ERR-ELECTION-NOT-ENDED)
    (asserts! (is-none (map-get? oracle-tabulations { election-id: election-id, oracle: tx-sender })) ERR-ALREADY-TABULATED)

    ;; Record oracle's tabulation
    (map-set oracle-tabulations
      { election-id: election-id, oracle: tx-sender }
      { submitted: true, winner-index: winner-index }
    )

    (ok true)
  )
)

;; Finalize election with oracle consensus (simplified - first oracle wins for demo)
(define-public (finalize-election (election-id uint) (winner-index uint))
  (let (
    (election (unwrap! (map-get? elections election-id) ERR-ELECTION-NOT-FOUND))
    (candidate-data (unwrap! (map-get? election-candidates { election-id: election-id, candidate-index: winner-index }) ERR-INVALID-CANDIDATE))
    (required-weight (* (var-get total-voting-weight) (var-get quorum-threshold)))
    (actual-weight (* (get total-weight-voted election) u10000))
  )
    (asserts! (is-oracle tx-sender) ERR-NOT-ORACLE)
    (asserts! (is-eq (get status election) STATUS-ENDED) ERR-ELECTION-NOT-ENDED)
    (asserts! (>= actual-weight required-weight) ERR-QUORUM-NOT-MET)

    ;; Set winner and finalize
    (map-set elections election-id (merge election {
      status: STATUS-TABULATED,
      winner: (some (get candidate candidate-data))
    }))

    (ok (get candidate candidate-data))
  )
)

;; =============================================
;; COLLECTIVE BARGAINING PROPOSAL FUNCTIONS
;; =============================================

;; Create a new collective bargaining proposal
(define-public (create-proposal
  (title (string-ascii 100))
  (description (string-ascii 500))
  (duration-blocks uint)
)
  (let (
    (proposal-id (+ (var-get proposal-id-nonce) u1))
    (start-block stacks-block-height)
    (end-block (+ stacks-block-height duration-blocks))
  )
    (asserts! (is-contract-owner) ERR-NOT-AUTHORIZED)

    (map-set proposals proposal-id {
      title: title,
      description: description,
      start-block: start-block,
      end-block: end-block,
      status: STATUS-ACTIVE,
      votes-for: u0,
      votes-against: u0,
      weight-for: u0,
      weight-against: u0,
      approved: none,
      created-by: tx-sender
    })

    (var-set proposal-id-nonce proposal-id)
    (ok proposal-id)
  )
)

;; Vote on a collective bargaining proposal
(define-public (vote-proposal (proposal-id uint) (vote-for bool))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (member (unwrap! (map-get? members tx-sender) ERR-NOT-MEMBER))
    (voter-weight (get weight member))
  )
    ;; Validations
    (asserts! (get active member) ERR-NOT-MEMBER)
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
    (asserts! (<= stacks-block-height (get end-block proposal)) ERR-ELECTION-ENDED)
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)

    ;; Record the vote
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: tx-sender }
      { voted: true, vote-for: vote-for, weight: voter-weight }
    )

    ;; Update proposal vote counts
    (if vote-for
      (map-set proposals proposal-id (merge proposal {
        votes-for: (+ (get votes-for proposal) u1),
        weight-for: (+ (get weight-for proposal) voter-weight)
      }))
      (map-set proposals proposal-id (merge proposal {
        votes-against: (+ (get votes-against proposal) u1),
        weight-against: (+ (get weight-against proposal) voter-weight)
      }))
    )

    (ok true)
  )
)

;; Finalize a proposal after voting ends
(define-public (finalize-proposal (proposal-id uint))
  (let (
    (proposal (unwrap! (map-get? proposals proposal-id) ERR-PROPOSAL-NOT-FOUND))
    (total-weight-voted (+ (get weight-for proposal) (get weight-against proposal)))
    (required-weight (* (var-get total-voting-weight) (var-get quorum-threshold)))
    (actual-weight (* total-weight-voted u10000))
    (is-approved (> (get weight-for proposal) (get weight-against proposal)))
  )
    (asserts! (is-eq (get status proposal) STATUS-ACTIVE) ERR-PROPOSAL-NOT-ACTIVE)
    (asserts! (> stacks-block-height (get end-block proposal)) ERR-ELECTION-NOT-ENDED)
    (asserts! (>= actual-weight required-weight) ERR-QUORUM-NOT-MET)

    (map-set proposals proposal-id (merge proposal {
      status: STATUS-TABULATED,
      approved: (some is-approved)
    }))

    (ok is-approved)
  )
)

;; =============================================
;; READ-ONLY FUNCTIONS
;; =============================================

;; Get member information
(define-read-only (get-member (member-address principal))
  (map-get? members member-address)
)

;; Get election details
(define-read-only (get-election (election-id uint))
  (map-get? elections election-id)
)

;; Get candidate information
(define-read-only (get-candidate (election-id uint) (candidate-index uint))
  (map-get? election-candidates { election-id: election-id, candidate-index: candidate-index })
)

;; Check if member voted in election
(define-read-only (get-member-vote (election-id uint) (voter principal))
  (map-get? member-votes { election-id: election-id, voter: voter })
)

;; Get proposal details
(define-read-only (get-proposal (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Check if member voted on proposal
(define-read-only (get-proposal-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

;; Get total members count
(define-read-only (get-total-members)
  (var-get total-members)
)

;; Get total voting weight
(define-read-only (get-total-voting-weight)
  (var-get total-voting-weight)
)

;; Get current election nonce
(define-read-only (get-election-count)
  (var-get election-id-nonce)
)

;; Get current proposal nonce
(define-read-only (get-proposal-count)
  (var-get proposal-id-nonce)
)

;; Check if address is oracle
(define-read-only (is-authorized-oracle (address principal))
  (default-to false (map-get? oracles address))
)

;; Get quorum threshold
(define-read-only (get-quorum-threshold)
  (var-get quorum-threshold)
)

;; Check if election has reached quorum
(define-read-only (has-election-quorum (election-id uint))
  (match (map-get? elections election-id)
    election
      (let (
        (required-weight (* (var-get total-voting-weight) (var-get quorum-threshold)))
        (actual-weight (* (get total-weight-voted election) u10000))
      )
        (>= actual-weight required-weight)
      )
    false
  )
)

;; Check if proposal has reached quorum
(define-read-only (has-proposal-quorum (proposal-id uint))
  (match (map-get? proposals proposal-id)
    proposal
      (let (
        (total-weight-voted (+ (get weight-for proposal) (get weight-against proposal)))
        (required-weight (* (var-get total-voting-weight) (var-get quorum-threshold)))
        (actual-weight (* total-weight-voted u10000))
      )
        (>= actual-weight required-weight)
      )
    false
  )
)

;; Get oracle tabulation for an election
(define-read-only (get-oracle-tabulation (election-id uint) (oracle principal))
  (map-get? oracle-tabulations { election-id: election-id, oracle: oracle })
)
