;; title: LockTrust
;; version: 1.0.0
;; summary: A decentralized reputation protocol for timelock managers
;; description: Mints trustworthiness scores based on timelock execution history

;; traits
;;

;; token definitions
;;

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_MANAGER_NOT_FOUND (err u101))
(define-constant ERR_MANAGER_ALREADY_EXISTS (err u102))
(define-constant ERR_TIMELOCK_NOT_FOUND (err u103))
(define-constant ERR_TIMELOCK_ALREADY_EXISTS (err u104))
(define-constant ERR_TIMELOCK_NOT_READY (err u105))
(define-constant ERR_TIMELOCK_ALREADY_EXECUTED (err u106))
(define-constant ERR_TIMELOCK_EXPIRED (err u107))
(define-constant ERR_INVALID_DELAY (err u108))
(define-constant ERR_INVALID_SCORE (err u109))

;; Minimum and maximum timelock delays (in blocks)
(define-constant MIN_DELAY u144)        ;; ~1 day at 10 min blocks
(define-constant MAX_DELAY u52560)      ;; ~1 year at 10 min blocks
(define-constant EXECUTION_WINDOW u1440) ;; ~10 days to execute after unlock

;; Score calculation constants
(define-constant BASE_SCORE u500)           ;; Starting score for new managers
(define-constant MAX_SCORE u1000)           ;; Maximum possible score
(define-constant POINTS_PER_SUCCESS u10)    ;; Points gained per successful execution
(define-constant POINTS_PER_FAILURE u25)    ;; Points lost per missed/failed execution
(define-constant POINTS_PER_CANCELLATION u5) ;; Points lost per cancellation

;; data vars
(define-data-var total-managers uint u0)
(define-data-var total-timelocks uint u0)
(define-data-var next-timelock-id uint u1)

;; data maps

;; Manager reputation data
(define-map managers
    { manager: principal }
    {
        trust-score: uint,
        total-timelocks: uint,
        successful-executions: uint,
        failed-executions: uint,
        cancelled-timelocks: uint,
        registered-at: uint,
        last-activity: uint
    }
)

;; Timelock records
(define-map timelocks
    { timelock-id: uint }
    {
        manager: principal,
        description: (string-ascii 256),
        created-at: uint,
        unlock-at: uint,
        expires-at: uint,
        executed: bool,
        cancelled: bool
    }
)

;; Manager's timelock list (for enumeration)
(define-map manager-timelock-count
    { manager: principal }
    { count: uint }
)

;; public functions

;; Register a new timelock manager
(define-public (register-manager)
    (let
        (
            (caller tx-sender)
        )
        ;; Check if manager already exists
        (asserts! (is-none (map-get? managers { manager: caller })) ERR_MANAGER_ALREADY_EXISTS)

        ;; Create new manager record
        (map-set managers
            { manager: caller }
            {
                trust-score: BASE_SCORE,
                total-timelocks: u0,
                successful-executions: u0,
                failed-executions: u0,
                cancelled-timelocks: u0,
                registered-at: stacks-block-height,
                last-activity: stacks-block-height
            }
        )

        ;; Initialize timelock count
        (map-set manager-timelock-count
            { manager: caller }
            { count: u0 }
        )

        ;; Increment total managers
        (var-set total-managers (+ (var-get total-managers) u1))

        (ok true)
    )
)

;; Create a new timelock
(define-public (create-timelock (description (string-ascii 256)) (delay uint))
    (let
        (
            (caller tx-sender)
            (timelock-id (var-get next-timelock-id))
            (manager-data (unwrap! (map-get? managers { manager: caller }) ERR_MANAGER_NOT_FOUND))
            (current-count (default-to { count: u0 } (map-get? manager-timelock-count { manager: caller })))
        )
        ;; Validate delay
        (asserts! (>= delay MIN_DELAY) ERR_INVALID_DELAY)
        (asserts! (<= delay MAX_DELAY) ERR_INVALID_DELAY)

        ;; Create timelock record
        (map-set timelocks
            { timelock-id: timelock-id }
            {
                manager: caller,
                description: description,
                created-at: stacks-block-height,
                unlock-at: (+ stacks-block-height delay),
                expires-at: (+ stacks-block-height delay EXECUTION_WINDOW),
                executed: false,
                cancelled: false
            }
        )

        ;; Update manager stats
        (map-set managers
            { manager: caller }
            (merge manager-data {
                total-timelocks: (+ (get total-timelocks manager-data) u1),
                last-activity: stacks-block-height
            })
        )

        ;; Update manager timelock count
        (map-set manager-timelock-count
            { manager: caller }
            { count: (+ (get count current-count) u1) }
        )

        ;; Increment counters
        (var-set next-timelock-id (+ timelock-id u1))
        (var-set total-timelocks (+ (var-get total-timelocks) u1))

        (ok timelock-id)
    )
)

;; Execute a timelock (marks it as successfully completed)
(define-public (execute-timelock (timelock-id uint))
    (let
        (
            (caller tx-sender)
            (timelock-data (unwrap! (map-get? timelocks { timelock-id: timelock-id }) ERR_TIMELOCK_NOT_FOUND))
            (manager-data (unwrap! (map-get? managers { manager: (get manager timelock-data) }) ERR_MANAGER_NOT_FOUND))
        )
        ;; Verify caller is the manager
        (asserts! (is-eq caller (get manager timelock-data)) ERR_NOT_AUTHORIZED)

        ;; Check timelock hasn't been executed or cancelled
        (asserts! (not (get executed timelock-data)) ERR_TIMELOCK_ALREADY_EXECUTED)
        (asserts! (not (get cancelled timelock-data)) ERR_TIMELOCK_EXPIRED)

        ;; Check timelock is ready
        (asserts! (>= stacks-block-height (get unlock-at timelock-data)) ERR_TIMELOCK_NOT_READY)

        ;; Check timelock hasn't expired
        (asserts! (<= stacks-block-height (get expires-at timelock-data)) ERR_TIMELOCK_EXPIRED)

        ;; Mark timelock as executed
        (map-set timelocks
            { timelock-id: timelock-id }
            (merge timelock-data { executed: true })
        )

        ;; Update manager stats and increase trust score
        (map-set managers
            { manager: caller }
            (merge manager-data {
                trust-score: (min MAX_SCORE (+ (get trust-score manager-data) POINTS_PER_SUCCESS)),
                successful-executions: (+ (get successful-executions manager-data) u1),
                last-activity: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Cancel a timelock (before execution)
(define-public (cancel-timelock (timelock-id uint))
    (let
        (
            (caller tx-sender)
            (timelock-data (unwrap! (map-get? timelocks { timelock-id: timelock-id }) ERR_TIMELOCK_NOT_FOUND))
            (manager-data (unwrap! (map-get? managers { manager: (get manager timelock-data) }) ERR_MANAGER_NOT_FOUND))
            (current-score (get trust-score manager-data))
        )
        ;; Verify caller is the manager
        (asserts! (is-eq caller (get manager timelock-data)) ERR_NOT_AUTHORIZED)

        ;; Check timelock hasn't been executed or already cancelled
        (asserts! (not (get executed timelock-data)) ERR_TIMELOCK_ALREADY_EXECUTED)
        (asserts! (not (get cancelled timelock-data)) ERR_TIMELOCK_EXPIRED)

        ;; Mark timelock as cancelled
        (map-set timelocks
            { timelock-id: timelock-id }
            (merge timelock-data { cancelled: true })
        )

        ;; Update manager stats and decrease trust score
        (map-set managers
            { manager: caller }
            (merge manager-data {
                trust-score: (if (> current-score POINTS_PER_CANCELLATION)
                    (- current-score POINTS_PER_CANCELLATION)
                    u0),
                cancelled-timelocks: (+ (get cancelled-timelocks manager-data) u1),
                last-activity: stacks-block-height
            })
        )

        (ok true)
    )
)

;; Report an expired/failed timelock (can be called by anyone)
(define-public (report-expired-timelock (timelock-id uint))
    (let
        (
            (timelock-data (unwrap! (map-get? timelocks { timelock-id: timelock-id }) ERR_TIMELOCK_NOT_FOUND))
            (manager-data (unwrap! (map-get? managers { manager: (get manager timelock-data) }) ERR_MANAGER_NOT_FOUND))
            (current-score (get trust-score manager-data))
        )
        ;; Check timelock hasn't been executed or cancelled
        (asserts! (not (get executed timelock-data)) ERR_TIMELOCK_ALREADY_EXECUTED)
        (asserts! (not (get cancelled timelock-data)) ERR_TIMELOCK_EXPIRED)

        ;; Check timelock has expired
        (asserts! (> stacks-block-height (get expires-at timelock-data)) ERR_TIMELOCK_NOT_READY)

        ;; Mark timelock as failed (using cancelled flag to indicate processed)
        (map-set timelocks
            { timelock-id: timelock-id }
            (merge timelock-data { cancelled: true })
        )

        ;; Update manager stats and decrease trust score
        (map-set managers
            { manager: (get manager timelock-data) }
            (merge manager-data {
                trust-score: (if (> current-score POINTS_PER_FAILURE)
                    (- current-score POINTS_PER_FAILURE)
                    u0),
                failed-executions: (+ (get failed-executions manager-data) u1),
                last-activity: stacks-block-height
            })
        )

        (ok true)
    )
)

;; read only functions

;; Get manager reputation data
(define-read-only (get-manager (manager principal))
    (map-get? managers { manager: manager })
)

;; Get manager trust score
(define-read-only (get-trust-score (manager principal))
    (match (map-get? managers { manager: manager })
        manager-data (ok (get trust-score manager-data))
        ERR_MANAGER_NOT_FOUND
    )
)

;; Get timelock details
(define-read-only (get-timelock (timelock-id uint))
    (map-get? timelocks { timelock-id: timelock-id })
)

;; Check if a timelock is ready for execution
(define-read-only (is-timelock-ready (timelock-id uint))
    (match (map-get? timelocks { timelock-id: timelock-id })
        timelock-data
            (ok (and
                (>= stacks-block-height (get unlock-at timelock-data))
                (<= stacks-block-height (get expires-at timelock-data))
                (not (get executed timelock-data))
                (not (get cancelled timelock-data))
            ))
        ERR_TIMELOCK_NOT_FOUND
    )
)

;; Get blocks remaining until unlock
(define-read-only (get-blocks-until-unlock (timelock-id uint))
    (match (map-get? timelocks { timelock-id: timelock-id })
        timelock-data
            (ok (if (>= stacks-block-height (get unlock-at timelock-data))
                u0
                (- (get unlock-at timelock-data) stacks-block-height)))
        ERR_TIMELOCK_NOT_FOUND
    )
)

;; Calculate trust tier (0-4 based on score)
(define-read-only (get-trust-tier (manager principal))
    (match (map-get? managers { manager: manager })
        manager-data
            (let
                (
                    (score (get trust-score manager-data))
                )
                (ok (if (>= score u900)
                    u4  ;; Excellent
                    (if (>= score u700)
                        u3  ;; Good
                        (if (>= score u500)
                            u2  ;; Average
                            (if (>= score u300)
                                u1  ;; Below Average
                                u0  ;; Poor
                            )
                        )
                    )
                ))
            )
        ERR_MANAGER_NOT_FOUND
    )
)

;; Get manager execution success rate (percentage * 100)
(define-read-only (get-success-rate (manager principal))
    (match (map-get? managers { manager: manager })
        manager-data
            (let
                (
                    (successful (get successful-executions manager-data))
                    (total (get total-timelocks manager-data))
                )
                (ok (if (is-eq total u0)
                    u0
                    (/ (* successful u10000) total)))
            )
        ERR_MANAGER_NOT_FOUND
    )
)

;; Get total number of registered managers
(define-read-only (get-total-managers)
    (ok (var-get total-managers))
)

;; Get total number of timelocks created
(define-read-only (get-total-timelocks)
    (ok (var-get total-timelocks))
)

;; Get next timelock ID
(define-read-only (get-next-timelock-id)
    (ok (var-get next-timelock-id))
)

;; Check if an address is a registered manager
(define-read-only (is-registered-manager (manager principal))
    (is-some (map-get? managers { manager: manager }))
)

;; Get manager's timelock count
(define-read-only (get-manager-timelock-count (manager principal))
    (match (map-get? manager-timelock-count { manager: manager })
        count-data (ok (get count count-data))
        ERR_MANAGER_NOT_FOUND
    )
)

;; private functions

;; Helper to calculate minimum of two uints
(define-private (min (a uint) (b uint))
    (if (<= a b) a b)
)
