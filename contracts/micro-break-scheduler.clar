;; micro-break-scheduler.clar
;; Focus-Time-Governor: micro-break scheduling based on focus degradation

;; This contract manages simple focus sessions and a micro-break lifecycle.
;; It intentionally stays self-contained and does not call other contracts.

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; constants
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-constant ERR_UNAUTHORIZED (err u200))
(define-constant ERR_NO_SESSION (err u201))
(define-constant ERR_NO_SCHEDULED_BREAK (err u202))
(define-constant ERR_NO_ACTIVE_BREAK (err u203))

(define-constant STATUS_NONE u0)
(define-constant STATUS_SCHEDULED u1)
(define-constant STATUS_ACTIVE u2)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; data vars
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-data-var owner principal tx-sender)

;; Optional session start block. `none` means no active session.
(define-data-var session-start (optional uint) none)

;; Desired session length in blocks.
(define-data-var session-length uint u0)

;; Last recorded focus score.
(define-data-var last-focus int 0)

;; How many times in a row the focus has worsened.
(define-data-var degrading-streak uint u0)

;; Encoded break status (STATUS_NONE, STATUS_SCHEDULED, STATUS_ACTIVE).
(define-data-var break-status uint STATUS_NONE)

;; Length of the scheduled or active break.
(define-data-var break-length uint u0)

;; Block height when the last break finished.
(define-data-var last-break-finished (optional uint) none)

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; private helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-private (is-owner (who principal))
  (is-eq who (var-get owner)))

(define-private (ensure-owner)
  (is-owner tx-sender))

(define-private (session-active?)
  (is-some (var-get session-start)))

(define-private (ensure-session)
  (session-active?))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public admin / session functions
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Start a new focus session for the caller with a desired length.
(define-public (start-session (length uint))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (var-set session-start (some u0))
    (var-set session-length length)
    (var-set degrading-streak u0)
    (var-set break-status STATUS_NONE)
    (var-set break-length u0)
    (ok true)))

;; End the current focus session without necessarily taking a break.
(define-public (end-session)
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (var-set session-start none)
    (var-set session-length u0)
    (var-set degrading-streak u0)
    (var-set break-status STATUS_NONE)
    (ok true)))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public focus sampling
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Record a focus sample. If the score degrades several times in a row,
;; the contract will schedule a micro-break automatically by changing
;; `break-status` to STATUS_SCHEDULED.
(define-public (record-focus (score int))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (asserts! (ensure-session) ERR_NO_SESSION)
    (let (
          (previous (var-get last-focus))
          (current-streak (var-get degrading-streak))
         )
      (var-set last-focus score)
      (if (< score previous)
          (let (
                (next-streak (+ current-streak u1))
               )
            (var-set degrading-streak next-streak)
            ;; If the focus has degraded three times in a row and there is
            ;; no pending or active break, schedule a short micro-break.
            (if (and (>= next-streak u3)
                     (is-eq (var-get break-status) STATUS_NONE))
                (begin
                  (var-set break-status STATUS_SCHEDULED)
                  (var-set break-length u10)
                  (ok true))
                (ok true)))
          (begin
            ;; Focus improved or stayed the same; reset streak.
            (var-set degrading-streak u0)
            (ok true))))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; public break lifecycle
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

;; Explicitly schedule a micro-break with a chosen length.
(define-public (schedule-break (length uint))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (asserts! (ensure-session) ERR_NO_SESSION)
    (var-set break-status STATUS_SCHEDULED)
    (var-set break-length length)
    (ok true)))

;; Mark the start of a scheduled break.
(define-public (start-break)
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (if (not (is-eq (var-get break-status) STATUS_SCHEDULED))
        ERR_NO_SCHEDULED_BREAK
        (begin
          (var-set break-status STATUS_ACTIVE)
          (ok true)))))

;; Complete an active break and optionally reset the session.
(define-public (complete-break (reset-session bool))
  (begin
    (asserts! (ensure-owner) ERR_UNAUTHORIZED)
    (if (not (is-eq (var-get break-status) STATUS_ACTIVE))
        ERR_NO_ACTIVE_BREAK
        (begin
          (var-set break-status STATUS_NONE)
          (var-set break-length u0)
          (var-set degrading-streak u0)
          (var-set last-break-finished (some u0))
          (if reset-session
              (begin
                (var-set session-start (some u0))
                (ok true))
              (ok true))))))

;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;
;; read-only helpers
;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;;

(define-read-only (get-owner)
  (ok (var-get owner)))

(define-read-only (get-session)
  (ok {
    session-start: (var-get session-start),
    session-length: (var-get session-length)
  }))

(define-read-only (get-break-state)
  (ok {
    break-status: (var-get break-status),
    break-length: (var-get break-length),
    last-break-finished: (var-get last-break-finished)
  }))

(define-read-only (get-focus-trend)
  (ok {
    last-focus: (var-get last-focus),
    degrading-streak: (var-get degrading-streak)
  }))
