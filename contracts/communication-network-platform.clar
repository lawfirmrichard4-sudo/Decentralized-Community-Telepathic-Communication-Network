;; ===========================================
;; Decentralized Community Telepathic Communication Network
;; Core Contract - Telepathic Network Management
;; ===========================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u1001))
(define-constant ERR-USER-NOT-FOUND (err u1002))
(define-constant ERR-INVALID-FREQUENCY (err u1003))
(define-constant ERR-TRANSMISSION-FAILED (err u1004))
(define-constant ERR-INSUFFICIENT-BALANCE (err u1005))
(define-constant ERR-NETWORK-COOLDOWN (err u1006))
(define-constant ERR-INVALID-TRAINING-LEVEL (err u1007))
(define-constant ERR-COLLECTIVE-SESSION-ACTIVE (err u1008))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-FREQUENCY u1000)
(define-constant MAX-FREQUENCY u9999)
(define-constant TRANSMISSION-COST u100)
(define-constant TRAINING-COST u50)
(define-constant COLLECTIVE-SESSION-DURATION u144) ;; ~24 hours in blocks

;; Helper functions
(define-private (min (a uint) (b uint))
    (if (<= a b) a b)
)

(define-private (max (a uint) (b uint))
    (if (>= a b) a b)
)

;; Data structures
(define-map users
    { user: principal }
    {
        psychic-level: uint,
        frequency-range: { min: uint, max: uint },
        total-transmissions: uint,
        successful-connections: uint,
        training-hours: uint,
        network-reputation: uint,
        last-active: uint,
        mind-link-capacity: uint
    }
)

(define-map telepathic-transmissions
    { transmission-id: uint }
    {
        sender: principal,
        target-frequency: uint,
        message-hash: (buff 32),
        timestamp: uint,
        confirmation-count: uint,
        network-strength: uint,
        collective-boost: bool
    }
)

(define-map frequency-networks
    { frequency: uint }
    {
        active-users: uint,
        total-transmissions: uint,
        network-stability: uint,
        resonance-level: uint,
        last-calibration: uint
    }
)

(define-map collective-sessions
    { session-id: uint }
    {
        initiator: principal,
        participants: (list 50 principal),
        target-consciousness: (string-ascii 256),
        start-block: uint,
        end-block: uint,
        collective-strength: uint,
        achieved-consensus: bool
    }
)

(define-map training-modules
    { user: principal, module-id: uint }
    {
        completion-level: uint,
        practice-hours: uint,
        skill-assessment: uint,
        next-milestone: uint
    }
)

;; Data variables
(define-data-var next-transmission-id uint u1)
(define-data-var next-session-id uint u1)
(define-data-var global-consciousness-level uint u0)
(define-data-var network-calibration-block uint u0)
(define-data-var total-active-users uint u0)

;; Token for network participation
(define-fungible-token telepathic-energy)

;; Initialize new user in the telepathic network
(define-public (register-user (initial-frequency uint))
    (let (
        (caller tx-sender)
        (current-block stacks-block-height)
    )
        (asserts! (and (>= initial-frequency MIN-FREQUENCY) (<= initial-frequency MAX-FREQUENCY)) ERR-INVALID-FREQUENCY)
        (asserts! (is-none (map-get? users { user: caller })) ERR-NOT-AUTHORIZED)

        (map-set users { user: caller }
            {
                psychic-level: u1,
                frequency-range: { min: initial-frequency, max: initial-frequency },
                total-transmissions: u0,
                successful-connections: u0,
                training-hours: u0,
                network-reputation: u100,
                last-active: current-block,
                mind-link-capacity: u1
            }
        )

        ;; Mint initial telepathic energy tokens
        (try! (ft-mint? telepathic-energy u1000 caller))

        ;; Update global statistics
        (var-set total-active-users (+ (var-get total-active-users) u1))

        (ok true)
    )
)

;; Transmit telepathic message to specific frequency
(define-public (transmit-thought (target-frequency uint) (message-hash (buff 32)))
    (let (
        (caller tx-sender)
        (current-block stacks-block-height)
        (transmission-id (var-get next-transmission-id))
        (user-data (unwrap! (map-get? users { user: caller }) ERR-USER-NOT-FOUND))
        (frequency-data (default-to
            { active-users: u0, total-transmissions: u0, network-stability: u50, resonance-level: u0, last-calibration: u0 }
            (map-get? frequency-networks { frequency: target-frequency })
        ))
    )
        (asserts! (and (>= target-frequency MIN-FREQUENCY) (<= target-frequency MAX-FREQUENCY)) ERR-INVALID-FREQUENCY)
        (asserts! (>= (ft-get-balance telepathic-energy caller) TRANSMISSION-COST) ERR-INSUFFICIENT-BALANCE)

        ;; Check if user's frequency range can reach target
        (asserts! (and
            (>= target-frequency (get min (get frequency-range user-data)))
            (<= target-frequency (get max (get frequency-range user-data)))
        ) ERR-INVALID-FREQUENCY)

        ;; Burn energy tokens for transmission
        (try! (ft-burn? telepathic-energy TRANSMISSION-COST caller))

        ;; Calculate network strength based on frequency stability and user level
        (let (
            (network-strength (+
                (get network-stability frequency-data)
                (* (get psychic-level user-data) u10)
                (if (> (get active-users frequency-data) u5) u20 u0)
            ))
        )
            ;; Record transmission
            (map-set telepathic-transmissions { transmission-id: transmission-id }
                {
                    sender: caller,
                    target-frequency: target-frequency,
                    message-hash: message-hash,
                    timestamp: current-block,
                    confirmation-count: u0,
                    network-strength: network-strength,
                    collective-boost: false
                }
            )

            ;; Update frequency network data
            (map-set frequency-networks { frequency: target-frequency }
                (merge frequency-data {
                    total-transmissions: (+ (get total-transmissions frequency-data) u1),
                    network-stability: (if (>= (+ (get network-stability frequency-data) u1) u100)
                        u100
                        (+ (get network-stability frequency-data) u1)
                    ),
                    resonance-level: (+ (get resonance-level frequency-data) network-strength)
                })
            )

            ;; Update user statistics
            (map-set users { user: caller }
                (merge user-data {
                    total-transmissions: (+ (get total-transmissions user-data) u1),
                    last-active: current-block,
                    network-reputation: (min u1000 (+ (get network-reputation user-data) u2))
                })
            )

            (var-set next-transmission-id (+ transmission-id u1))
            (ok transmission-id)
        )
    )
)

;; Confirm reception of telepathic transmission (for network validation)
(define-public (confirm-transmission (transmission-id uint))
    (let (
        (caller tx-sender)
        (transmission-data (unwrap! (map-get? telepathic-transmissions { transmission-id: transmission-id }) ERR-NOT-AUTHORIZED))
        (user-data (unwrap! (map-get? users { user: caller }) ERR-USER-NOT-FOUND))
    )
        ;; Prevent self-confirmation
        (asserts! (not (is-eq caller (get sender transmission-data))) ERR-NOT-AUTHORIZED)

        ;; Update transmission confirmation count
        (map-set telepathic-transmissions { transmission-id: transmission-id }
            (merge transmission-data {
                confirmation-count: (+ (get confirmation-count transmission-data) u1)
            })
        )

        ;; Reward both sender and confirmer
        (try! (ft-mint? telepathic-energy u25 caller))
        (try! (ft-mint? telepathic-energy u25 (get sender transmission-data)))

        ;; Update successful connections for sender
        (match (map-get? users { user: (get sender transmission-data) })
            sender-data (map-set users { user: (get sender transmission-data) }
                (merge sender-data {
                    successful-connections: (+ (get successful-connections sender-data) u1),
                    network-reputation: (min u1000 (+ (get network-reputation sender-data) u5))
                })
            )
            false
        )

        (ok true)
    )
)

;; Participate in training module to enhance psychic abilities
(define-public (complete-training (module-id uint) (practice-duration uint))
    (let (
        (caller tx-sender)
        (current-block stacks-block-height)
        (user-data (unwrap! (map-get? users { user: caller }) ERR-USER-NOT-FOUND))
        (existing-training (default-to
            { completion-level: u0, practice-hours: u0, skill-assessment: u0, next-milestone: u10 }
            (map-get? training-modules { user: caller, module-id: module-id })
        ))
    )
        (asserts! (>= (ft-get-balance telepathic-energy caller) TRAINING-COST) ERR-INSUFFICIENT-BALANCE)
        (asserts! (and (>= module-id u1) (<= module-id u10)) ERR-INVALID-TRAINING-LEVEL)

        ;; Burn training cost
        (try! (ft-burn? telepathic-energy TRAINING-COST caller))

        (let (
            (new-practice-hours (+ (get practice-hours existing-training) practice-duration))
            (new-skill-level (/ new-practice-hours u10))
        )
            ;; Update training progress
            (map-set training-modules { user: caller, module-id: module-id }
                {
                    completion-level: (min u100 new-skill-level),
                    practice-hours: new-practice-hours,
                    skill-assessment: new-skill-level,
                    next-milestone: (* (+ (/ new-skill-level u10) u1) u10)
                }
            )

            ;; Level up user if sufficient training completed
            (let (
                (total-training-hours (+ (get training-hours user-data) practice-duration))
                (new-psychic-level (min u10 (+ u1 (/ total-training-hours u100))))
            )
                (map-set users { user: caller }
                    (merge user-data {
                        psychic-level: new-psychic-level,
                        training-hours: total-training-hours,
                        frequency-range: {
                            min: (max MIN-FREQUENCY
                                (if (>= (get min (get frequency-range user-data)) (* new-psychic-level u50))
                                    (- (get min (get frequency-range user-data)) (* new-psychic-level u50))
                                    MIN-FREQUENCY
                                )),
                            max: (min MAX-FREQUENCY (+ (get max (get frequency-range user-data)) (* new-psychic-level u50)))
                        },
                        mind-link-capacity: (min u10 new-psychic-level),
                        last-active: current-block
                    })
                )

                ;; Reward training completion
                (try! (ft-mint? telepathic-energy (* practice-duration u5) caller))
                (ok new-psychic-level)
            )
        )
    )
)

;; Initiate collective consciousness session
(define-public (start-collective-session (target-consciousness (string-ascii 256)))
    (let (
        (caller tx-sender)
        (current-block stacks-block-height)
        (session-id (var-get next-session-id))
        (user-data (unwrap! (map-get? users { user: caller }) ERR-USER-NOT-FOUND))
    )
        (asserts! (>= (get psychic-level user-data) u3) ERR-INVALID-TRAINING-LEVEL)
        (asserts! (>= (ft-get-balance telepathic-energy caller) u500) ERR-INSUFFICIENT-BALANCE)

        ;; Burn session initiation cost
        (try! (ft-burn? telepathic-energy u500 caller))

        (map-set collective-sessions { session-id: session-id }
            {
                initiator: caller,
                participants: (list caller),
                target-consciousness: target-consciousness,
                start-block: current-block,
                end-block: (+ current-block COLLECTIVE-SESSION-DURATION),
                collective-strength: (get psychic-level user-data),
                achieved-consensus: false
            }
        )

        (var-set next-session-id (+ session-id u1))
        (ok session-id)
    )
)

;; Join existing collective consciousness session
(define-public (join-collective-session (session-id uint))
    (let (
        (caller tx-sender)
        (current-block stacks-block-height)
        (session-data (unwrap! (map-get? collective-sessions { session-id: session-id }) ERR-NOT-AUTHORIZED))
        (user-data (unwrap! (map-get? users { user: caller }) ERR-USER-NOT-FOUND))
    )
        (asserts! (< current-block (get end-block session-data)) ERR-COLLECTIVE-SESSION-ACTIVE)
        (asserts! (>= (get psychic-level user-data) u2) ERR-INVALID-TRAINING-LEVEL)
        (asserts! (< (len (get participants session-data)) u50) ERR-COLLECTIVE-SESSION-ACTIVE)

        ;; Check if already participating
        (asserts! (is-none (index-of (get participants session-data) caller)) ERR-NOT-AUTHORIZED)

        (let (
            (new-participants (unwrap! (as-max-len? (append (get participants session-data) caller) u50) ERR-COLLECTIVE-SESSION-ACTIVE))
            (new-collective-strength (+ (get collective-strength session-data) (get psychic-level user-data)))
        )
            (map-set collective-sessions { session-id: session-id }
                (merge session-data {
                    participants: new-participants,
                    collective-strength: new-collective-strength
                })
            )

            ;; Reward participation
            (try! (ft-mint? telepathic-energy u100 caller))
            (ok true)
        )
    )
)

;; Calibrate frequency network (admin function)
(define-public (calibrate-network (frequency uint))
    (let (
        (current-block stacks-block-height)
        (frequency-data (default-to
            { active-users: u0, total-transmissions: u0, network-stability: u50, resonance-level: u0, last-calibration: u0 }
            (map-get? frequency-networks { frequency: frequency })
        ))
    )
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (asserts! (and (>= frequency MIN-FREQUENCY) (<= frequency MAX-FREQUENCY)) ERR-INVALID-FREQUENCY)

        (map-set frequency-networks { frequency: frequency }
            (merge frequency-data {
                network-stability: u100,
                last-calibration: current-block
            })
        )

        (var-set network-calibration-block current-block)
        (ok true)
    )
)

;; Read-only functions for network monitoring

(define-read-only (get-user-profile (user principal))
    (map-get? users { user: user })
)

(define-read-only (get-transmission-details (transmission-id uint))
    (map-get? telepathic-transmissions { transmission-id: transmission-id })
)

(define-read-only (get-frequency-network-status (frequency uint))
    (map-get? frequency-networks { frequency: frequency })
)

(define-read-only (get-collective-session (session-id uint))
    (map-get? collective-sessions { session-id: session-id })
)

(define-read-only (get-training-progress (user principal) (module-id uint))
    (map-get? training-modules { user: user, module-id: module-id })
)

(define-read-only (get-network-statistics)
    {
        total-users: (var-get total-active-users),
        global-consciousness: (var-get global-consciousness-level),
        next-transmission-id: (var-get next-transmission-id),
        next-session-id: (var-get next-session-id),
        last-calibration: (var-get network-calibration-block)
    }
)

(define-read-only (calculate-psychic-compatibility (user1 principal) (user2 principal))
    (match (map-get? users { user: user1 })
        user1-data (match (map-get? users { user: user2 })
            user2-data (let (
                (level-diff (if (> (get psychic-level user1-data) (get psychic-level user2-data))
                    (- (get psychic-level user1-data) (get psychic-level user2-data))
                    (- (get psychic-level user2-data) (get psychic-level user1-data))
                ))
                (freq-overlap (min
                    (get max (get frequency-range user1-data))
                    (get max (get frequency-range user2-data))
                ))
            )
                (some (max u0 (- u100 (* level-diff u10) (if (> freq-overlap u0) u0 u50))))
            )
            none
        )
        none
    )
)

;; Emergency functions
(define-public (emergency-shutdown)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
        (var-set total-active-users u0)
        (ok true)
    )
)
