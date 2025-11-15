;; Environmental Data Hub Smart Contract
;; Manages sensor networks, data collection, health alerts, and environmental advocacy

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-unauthorized (err u102))
(define-constant err-already-exists (err u103))
(define-constant err-invalid-status (err u104))
(define-constant err-invalid-input (err u105))
(define-constant err-threshold-exceeded (err u106))

;; Data Variables
(define-data-var next-sensor-id uint u1)
(define-data-var next-reading-id uint u1)
(define-data-var next-alert-id uint u1)
(define-data-var next-campaign-id uint u1)
(define-data-var next-validation-id uint u1)
(define-data-var total-sensors uint u0)
(define-data-var total-readings uint u0)
(define-data-var total-alerts-issued uint u0)
(define-data-var total-campaigns uint u0)

;; Environmental Sensors
(define-map sensors
  uint
  {
    owner: principal,
    sensor-type: (string-ascii 50),
    location-hash: (string-ascii 64),
    latitude: int,
    longitude: int,
    calibration-date: uint,
    status: (string-ascii 20),
    total-readings: uint,
    registered-at: uint,
    last-reading: uint
  }
)

;; Sensor owner mapping
(define-map sensor-owners principal (list 20 uint))

;; Environmental Readings
(define-map readings
  uint
  {
    sensor-id: uint,
    reading-type: (string-ascii 50),
    value: uint,
    unit: (string-ascii 20),
    timestamp: uint,
    validated: bool,
    validator: (optional principal),
    quality-score: uint,
    metadata: (string-ascii 200)
  }
)

;; Health Alert Thresholds
(define-map alert-thresholds
  (string-ascii 50)
  {
    warning-level: uint,
    danger-level: uint,
    critical-level: uint,
    measurement-unit: (string-ascii 20),
    active: bool
  }
)

;; Health Alerts
(define-map health-alerts
  uint
  {
    alert-type: (string-ascii 50),
    severity: (string-ascii 20),
    location-hash: (string-ascii 64),
    triggered-by-reading: uint,
    value: uint,
    threshold: uint,
    issued-at: uint,
    expires-at: uint,
    acknowledged: bool,
    affected-area: (string-ascii 100)
  }
)

;; Citizen Science Contributions
(define-map citizen-contributions
  uint
  {
    contributor: principal,
    contribution-type: (string-ascii 50),
    data-hash: (string-ascii 64),
    location-hash: (string-ascii 64),
    submitted-at: uint,
    validated: bool,
    validation-score: uint,
    validators: (list 5 principal)
  }
)

;; Data Validation Records
(define-map validation-records
  uint
  {
    data-id: uint,
    data-type: (string-ascii 20),
    validator: principal,
    validation-result: bool,
    confidence-score: uint,
    validated-at: uint,
    notes: (string-ascii 200)
  }
)

;; Environmental Advocacy Campaigns
(define-map advocacy-campaigns
  uint
  {
    campaign-name: (string-ascii 100),
    description: (string-ascii 300),
    organizer: principal,
    target-issue: (string-ascii 100),
    supporting-data: (list 10 uint),
    start-date: uint,
    end-date: uint,
    supporters: uint,
    status: (string-ascii 20),
    impact-score: uint
  }
)

;; Campaign Supporters
(define-map campaign-support
  { campaign-id: uint, supporter: principal }
  {
    supported-at: uint,
    contribution-level: uint,
    active: bool
  }
)

;; Community Action Tracking
(define-map community-actions
  uint
  {
    campaign-id: uint,
    action-type: (string-ascii 50),
    participants: uint,
    executed-at: uint,
    outcome: (string-ascii 200),
    verified: bool
  }
)

;; Read-only functions

(define-read-only (get-sensor (sensor-id uint))
  (map-get? sensors sensor-id)
)

(define-read-only (get-reading (reading-id uint))
  (map-get? readings reading-id)
)

(define-read-only (get-alert (alert-id uint))
  (map-get? health-alerts alert-id)
)

(define-read-only (get-alert-threshold (reading-type (string-ascii 50)))
  (map-get? alert-thresholds reading-type)
)

(define-read-only (get-campaign (campaign-id uint))
  (map-get? advocacy-campaigns campaign-id)
)

(define-read-only (get-citizen-contribution (contribution-id uint))
  (map-get? citizen-contributions contribution-id)
)

(define-read-only (get-validation-record (validation-id uint))
  (map-get? validation-records validation-id)
)

(define-read-only (get-campaign-support (campaign-id uint) (supporter principal))
  (map-get? campaign-support { campaign-id: campaign-id, supporter: supporter })
)

(define-read-only (get-statistics)
  {
    total-sensors: (var-get total-sensors),
    total-readings: (var-get total-readings),
    total-alerts-issued: (var-get total-alerts-issued),
    total-campaigns: (var-get total-campaigns)
  }
)

;; Public functions

;; Sensor Management
(define-public (register-sensor
  (sensor-type (string-ascii 50))
  (location-hash (string-ascii 64))
  (latitude int)
  (longitude int)
)
  (let
    (
      (sensor-id (var-get next-sensor-id))
    )
    (map-set sensors sensor-id
      {
        owner: tx-sender,
        sensor-type: sensor-type,
        location-hash: location-hash,
        latitude: latitude,
        longitude: longitude,
        calibration-date: burn-block-height,
        status: "active",
        total-readings: u0,
        registered-at: burn-block-height,
        last-reading: u0
      }
    )
    
    (var-set next-sensor-id (+ sensor-id u1))
    (var-set total-sensors (+ (var-get total-sensors) u1))
    
    (ok sensor-id)
  )
)

(define-public (update-sensor-calibration (sensor-id uint))
  (let
    (
      (sensor (unwrap! (map-get? sensors sensor-id) err-not-found))
    )
    (asserts! (is-eq tx-sender (get owner sensor)) err-unauthorized)
    
    (map-set sensors sensor-id
      (merge sensor { calibration-date: burn-block-height })
    )
    
    (ok true)
  )
)

;; Data Collection
(define-public (submit-reading
  (sensor-id uint)
  (reading-type (string-ascii 50))
  (value uint)
  (unit (string-ascii 20))
  (metadata (string-ascii 200))
)
  (let
    (
      (reading-id (var-get next-reading-id))
      (sensor (unwrap! (map-get? sensors sensor-id) err-not-found))
      (threshold (map-get? alert-thresholds reading-type))
    )
    (asserts! (is-eq tx-sender (get owner sensor)) err-unauthorized)
    (asserts! (is-eq (get status sensor) "active") err-invalid-status)
    
    (map-set readings reading-id
      {
        sensor-id: sensor-id,
        reading-type: reading-type,
        value: value,
        unit: unit,
        timestamp: burn-block-height,
        validated: false,
        validator: none,
        quality-score: u0,
        metadata: metadata
      }
    )
    
    (map-set sensors sensor-id
      (merge sensor {
        total-readings: (+ (get total-readings sensor) u1),
        last-reading: burn-block-height
      })
    )
    
    (var-set next-reading-id (+ reading-id u1))
    (var-set total-readings (+ (var-get total-readings) u1))
    
    ;; Check if alert threshold exceeded
    (match threshold
      threshold-data
        (begin
          (if (>= value (get danger-level threshold-data))
            (unwrap-panic (issue-health-alert reading-type reading-id value (get danger-level threshold-data)))
            u0
          )
          true
        )
      true
    )
    
    (ok reading-id)
  )
)

;; Health Alert Management
(define-public (set-alert-threshold
  (reading-type (string-ascii 50))
  (warning uint)
  (danger uint)
  (critical uint)
  (unit (string-ascii 20))
)
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set alert-thresholds reading-type
      {
        warning-level: warning,
        danger-level: danger,
        critical-level: critical,
        measurement-unit: unit,
        active: true
      }
    )
    
    (ok true)
  )
)

(define-private (issue-health-alert
  (alert-type (string-ascii 50))
  (reading-id uint)
  (value uint)
  (threshold uint)
)
  (let
    (
      (alert-id (var-get next-alert-id))
      (reading (unwrap! (map-get? readings reading-id) err-not-found))
      (sensor (unwrap! (map-get? sensors (get sensor-id reading)) err-not-found))
      (severity (if (>= value (* threshold u2)) "critical" "danger"))
    )
    (map-set health-alerts alert-id
      {
        alert-type: alert-type,
        severity: severity,
        location-hash: (get location-hash sensor),
        triggered-by-reading: reading-id,
        value: value,
        threshold: threshold,
        issued-at: burn-block-height,
        expires-at: (+ burn-block-height u144),
        acknowledged: false,
        affected-area: ""
      }
    )
    
    (var-set next-alert-id (+ alert-id u1))
    (var-set total-alerts-issued (+ (var-get total-alerts-issued) u1))
    
    (ok alert-id)
  )
)

(define-public (acknowledge-alert (alert-id uint))
  (let
    (
      (alert (unwrap! (map-get? health-alerts alert-id) err-not-found))
    )
    (map-set health-alerts alert-id
      (merge alert { acknowledged: true })
    )
    
    (ok true)
  )
)

;; Citizen Science & Data Validation
(define-public (submit-citizen-data
  (contribution-type (string-ascii 50))
  (data-hash (string-ascii 64))
  (location-hash (string-ascii 64))
)
  (let
    (
      (contribution-id (var-get next-reading-id))
    )
    (map-set citizen-contributions contribution-id
      {
        contributor: tx-sender,
        contribution-type: contribution-type,
        data-hash: data-hash,
        location-hash: location-hash,
        submitted-at: burn-block-height,
        validated: false,
        validation-score: u0,
        validators: (list)
      }
    )
    
    (var-set next-reading-id (+ contribution-id u1))
    
    (ok contribution-id)
  )
)

(define-public (validate-data
  (data-id uint)
  (data-type (string-ascii 20))
  (result bool)
  (confidence uint)
  (notes (string-ascii 200))
)
  (let
    (
      (validation-id (var-get next-validation-id))
    )
    (map-set validation-records validation-id
      {
        data-id: data-id,
        data-type: data-type,
        validator: tx-sender,
        validation-result: result,
        confidence-score: confidence,
        validated-at: burn-block-height,
        notes: notes
      }
    )
    
    (var-set next-validation-id (+ validation-id u1))
    
    (ok validation-id)
  )
)

;; Environmental Advocacy
(define-public (create-campaign
  (name (string-ascii 100))
  (description (string-ascii 300))
  (target-issue (string-ascii 100))
  (supporting-data (list 10 uint))
  (duration uint)
)
  (let
    (
      (campaign-id (var-get next-campaign-id))
    )
    (map-set advocacy-campaigns campaign-id
      {
        campaign-name: name,
        description: description,
        organizer: tx-sender,
        target-issue: target-issue,
        supporting-data: supporting-data,
        start-date: burn-block-height,
        end-date: (+ burn-block-height duration),
        supporters: u0,
        status: "active",
        impact-score: u0
      }
    )
    
    (var-set next-campaign-id (+ campaign-id u1))
    (var-set total-campaigns (+ (var-get total-campaigns) u1))
    
    (ok campaign-id)
  )
)

(define-public (support-campaign (campaign-id uint) (contribution-level uint))
  (let
    (
      (campaign (unwrap! (map-get? advocacy-campaigns campaign-id) err-not-found))
    )
    (asserts! (is-eq (get status campaign) "active") err-invalid-status)
    
    (map-set campaign-support
      { campaign-id: campaign-id, supporter: tx-sender }
      {
        supported-at: burn-block-height,
        contribution-level: contribution-level,
        active: true
      }
    )
    
    (map-set advocacy-campaigns campaign-id
      (merge campaign {
        supporters: (+ (get supporters campaign) u1)
      })
    )
    
    (ok true)
  )
)

