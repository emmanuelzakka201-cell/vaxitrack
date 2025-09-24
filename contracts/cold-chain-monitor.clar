;; VaxiTrack Cold Chain Monitor Contract
;; This contract tracks temperature, humidity, and location data from IoT sensors for vaccine storage monitoring

;; Constants and Error Codes
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u401))
(define-constant ERR_NOT_FOUND (err u404))
(define-constant ERR_INVALID_READING (err u400))
(define-constant ERR_DEVICE_NOT_REGISTERED (err u403))
(define-constant ERR_TEMPERATURE_EXCURSION (err u405))
(define-constant ERR_HUMIDITY_EXCURSION (err u406))
(define-constant ERR_DEVICE_OFFLINE (err u407))
(define-constant ERR_SENSOR_MALFUNCTION (err u408))
(define-constant ERR_INVALID_LOCATION (err u409))

;; Temperature thresholds (in Celsius * 100 for precision)
(define-constant MIN_TEMP_THRESHOLD -1500) ;; -15.0C
(define-constant MAX_TEMP_THRESHOLD 800)   ;; 8.0C
(define-constant CRITICAL_TEMP_THRESHOLD 1000) ;; 10.0C

;; Humidity thresholds (percentage * 100)
(define-constant MIN_HUMIDITY_THRESHOLD u4500) ;; 45%
(define-constant MAX_HUMIDITY_THRESHOLD u7500) ;; 75%

;; Data Variables
(define-data-var next-reading-id uint u1)
(define-data-var next-device-id uint u1)
(define-data-var total-registered-devices uint u0)
(define-data-var total-readings-recorded uint u0)
(define-data-var total-alerts-generated uint u0)
(define-data-var system-status bool true)

;; IoT Device Registration
(define-map iot-devices
  { device-id: uint }
  {
    device-address: principal,
    device-name: (string-ascii 50),
    location: (string-ascii 100),
    registration-block: uint,
    is-active: bool,
    last-reading-block: uint,
    battery-level: uint,
    firmware-version: (string-ascii 20),
    calibration-date: uint,
    maintenance-due: uint
  }
)

;; Sensor Readings Storage
(define-map sensor-readings
  { reading-id: uint }
  {
    device-id: uint,
    temperature: int,
    humidity: uint,
    latitude: int,
    longitude: int,
    timestamp: uint,
    battery-level: uint,
    signal-strength: uint,
    data-hash: (string-ascii 64),
    is-compliant: bool
  }
)

;; Temperature Alerts
(define-map temperature-alerts
  { alert-id: uint }
  {
    device-id: uint,
    reading-id: uint,
    alert-type: (string-ascii 20),
    severity: uint,
    temperature: int,
    threshold-breached: int,
    duration: uint,
    timestamp: uint,
    acknowledged: bool,
    resolved: bool
  }
)

;; Device Status Tracking
(define-map device-status
  { device-id: uint }
  {
    online-status: bool,
    last-communication: uint,
    readings-count: uint,
    compliance-percentage: uint,
    alert-count: uint,
    maintenance-status: (string-ascii 20)
  }
)

;; Compliance History
(define-map compliance-log
  { log-id: uint }
  {
    device-id: uint,
    compliance-period-start: uint,
    compliance-period-end: uint,
    total-readings: uint,
    compliant-readings: uint,
    compliance-percentage: uint,
    violations-count: uint
  }
)

;; Read-only functions for data retrieval
(define-read-only (get-device-info (device-id uint))
  (map-get? iot-devices { device-id: device-id })
)

(define-read-only (get-sensor-reading (reading-id uint))
  (map-get? sensor-readings { reading-id: reading-id })
)

(define-read-only (get-temperature-alert (alert-id uint))
  (map-get? temperature-alerts { alert-id: alert-id })
)

(define-read-only (get-device-status (device-id uint))
  (map-get? device-status { device-id: device-id })
)

(define-read-only (get-system-stats)
  {
    total-devices: (var-get total-registered-devices),
    total-readings: (var-get total-readings-recorded),
    total-alerts: (var-get total-alerts-generated),
    system-status: (var-get system-status),
    next-reading-id: (var-get next-reading-id),
    next-device-id: (var-get next-device-id)
  }
)

(define-read-only (is-temperature-compliant (temperature int))
  (and (>= temperature MIN_TEMP_THRESHOLD)
       (<= temperature MAX_TEMP_THRESHOLD))
)

(define-read-only (is-humidity-compliant (humidity uint))
  (and (>= humidity MIN_HUMIDITY_THRESHOLD)
       (<= humidity MAX_HUMIDITY_THRESHOLD))
)

(define-read-only (calculate-compliance-percentage (compliant-readings uint) (total-readings uint))
  (if (> total-readings u0)
    (/ (* compliant-readings u100) total-readings)
    u0)
)

;; Administrative functions
(define-public (toggle-system-status)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_UNAUTHORIZED)
    (ok (var-set system-status (not (var-get system-status))))
  )
)

;; Register a new IoT device
(define-public (register-device
    (device-name (string-ascii 50))
    (location (string-ascii 100))
    (firmware-version (string-ascii 20)))
  (let (
    (device-id (var-get next-device-id))
  )
    (asserts! (var-get system-status) ERR_UNAUTHORIZED)
    (asserts! (> (len device-name) u0) ERR_INVALID_READING)
    (asserts! (> (len location) u0) ERR_INVALID_LOCATION)
    
    ;; Register the device
    (map-set iot-devices
      { device-id: device-id }
      {
        device-address: tx-sender,
        device-name: device-name,
        location: location,
        registration-block: stacks-block-height,
        is-active: true,
        last-reading-block: u0,
        battery-level: u100,
        firmware-version: firmware-version,
        calibration-date: stacks-block-height,
        maintenance-due: (+ stacks-block-height u52560) ;; 1 year from now
      })
    
    ;; Initialize device status
    (map-set device-status
      { device-id: device-id }
      {
        online-status: true,
        last-communication: stacks-block-height,
        readings-count: u0,
        compliance-percentage: u100,
        alert-count: u0,
        maintenance-status: "operational"
      })
    
    ;; Update contract state
    (var-set next-device-id (+ device-id u1))
    (var-set total-registered-devices (+ (var-get total-registered-devices) u1))
    
    (ok device-id)
  )
)

;; Record sensor reading from IoT device
(define-public (record-sensor-reading
    (device-id uint)
    (temperature int)
    (humidity uint)
    (latitude int)
    (longitude int)
    (battery-level uint)
    (signal-strength uint)
    (data-hash (string-ascii 64)))
  (let (
    (reading-id (var-get next-reading-id))
    (device-info (unwrap! (map-get? iot-devices { device-id: device-id }) ERR_DEVICE_NOT_REGISTERED))
    (device-status-info (unwrap! (map-get? device-status { device-id: device-id }) ERR_DEVICE_NOT_REGISTERED))
    (temp-compliant (is-temperature-compliant temperature))
    (humidity-compliant (is-humidity-compliant humidity))
    (overall-compliant (and temp-compliant humidity-compliant))
  )
    (asserts! (var-get system-status) ERR_UNAUTHORIZED)
    (asserts! (is-eq tx-sender (get device-address device-info)) ERR_UNAUTHORIZED)
    (asserts! (get is-active device-info) ERR_DEVICE_OFFLINE)
    (asserts! (and (>= battery-level u0) (<= battery-level u100)) ERR_INVALID_READING)
    (asserts! (and (>= signal-strength u0) (<= signal-strength u100)) ERR_INVALID_READING)
    
    ;; Record the sensor reading
    (map-set sensor-readings
      { reading-id: reading-id }
      {
        device-id: device-id,
        temperature: temperature,
        humidity: humidity,
        latitude: latitude,
        longitude: longitude,
        timestamp: stacks-block-height,
        battery-level: battery-level,
        signal-strength: signal-strength,
        data-hash: data-hash,
        is-compliant: overall-compliant
      })
    
    ;; Update device information
    (map-set iot-devices
      { device-id: device-id }
      (merge device-info {
        last-reading-block: stacks-block-height,
        battery-level: battery-level
      }))
    
    ;; Update device status
    (map-set device-status
      { device-id: device-id }
      (merge device-status-info {
        online-status: true,
        last-communication: stacks-block-height,
        readings-count: (+ (get readings-count device-status-info) u1)
      }))
    
    ;; Generate alert if temperature is out of range
    (if (not temp-compliant)
      (unwrap-panic (generate-temperature-alert device-id reading-id temperature))
      u0)
    
    ;; Update contract state
    (var-set next-reading-id (+ reading-id u1))
    (var-set total-readings-recorded (+ (var-get total-readings-recorded) u1))
    
    (ok reading-id)
  )
)

;; Generate temperature alert
(define-public (generate-temperature-alert (device-id uint) (reading-id uint) (temperature int))
  (let (
    (alert-id (var-get total-alerts-generated))
    (severity (if (or (< temperature MIN_TEMP_THRESHOLD) (> temperature CRITICAL_TEMP_THRESHOLD)) u3 u2))
    (threshold-breached (if (< temperature MIN_TEMP_THRESHOLD) MIN_TEMP_THRESHOLD MAX_TEMP_THRESHOLD))
    (alert-type (if (< temperature MIN_TEMP_THRESHOLD) "too-cold" "too-hot"))
  )
    (asserts! (var-get system-status) ERR_UNAUTHORIZED)
    
    ;; Create temperature alert
    (map-set temperature-alerts
      { alert-id: alert-id }
      {
        device-id: device-id,
        reading-id: reading-id,
        alert-type: alert-type,
        severity: severity,
        temperature: temperature,
        threshold-breached: threshold-breached,
        duration: u0,
        timestamp: stacks-block-height,
        acknowledged: false,
        resolved: false
      })
    
    ;; Update alert count
    (var-set total-alerts-generated (+ (var-get total-alerts-generated) u1))
    
    (ok alert-id)
  )
)

;; Update device maintenance status
(define-public (update-device-maintenance (device-id uint) (maintenance-status (string-ascii 20)))
  (let (
    (device-info (unwrap! (map-get? iot-devices { device-id: device-id }) ERR_DEVICE_NOT_REGISTERED))
    (device-status-info (unwrap! (map-get? device-status { device-id: device-id }) ERR_DEVICE_NOT_REGISTERED))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (get device-address device-info))) ERR_UNAUTHORIZED)
    (asserts! (var-get system-status) ERR_UNAUTHORIZED)
    
    ;; Update maintenance status
    (map-set device-status
      { device-id: device-id }
      (merge device-status-info { maintenance-status: maintenance-status }))
    
    (ok true)
  )
)

;; Acknowledge temperature alert
(define-public (acknowledge-alert (alert-id uint))
  (let (
    (alert-info (unwrap! (map-get? temperature-alerts { alert-id: alert-id }) ERR_NOT_FOUND))
    (device-info (unwrap! (map-get? iot-devices { device-id: (get device-id alert-info) }) ERR_DEVICE_NOT_REGISTERED))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (get device-address device-info))) ERR_UNAUTHORIZED)
    (asserts! (not (get acknowledged alert-info)) ERR_INVALID_READING)
    
    ;; Mark alert as acknowledged
    (map-set temperature-alerts
      { alert-id: alert-id }
      (merge alert-info { acknowledged: true }))
    
    (ok true)
  )
)

;; Deactivate device
(define-public (deactivate-device (device-id uint))
  (let (
    (device-info (unwrap! (map-get? iot-devices { device-id: device-id }) ERR_DEVICE_NOT_REGISTERED))
  )
    (asserts! (or (is-eq tx-sender CONTRACT_OWNER) (is-eq tx-sender (get device-address device-info))) ERR_UNAUTHORIZED)
    
    ;; Deactivate the device
    (map-set iot-devices
      { device-id: device-id }
      (merge device-info { is-active: false }))
    
    (ok true)
  )
)

